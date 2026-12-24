'use strict';
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');

// Carrière préparée par le vrai moteur (club 29) : une vente et un achat en 2026-27 (écritures du grand livre, comme
// tests/devenus-club.cjs), saison close par des scores fixes, passage de saison (retraites et fins de contrat), puis une
// seconde vente. Le vrai Godot rouvre cette partie.
function preparer(dossier) {
  const M = require('./helpers/carriere-monde.cjs');
  const creerMoteur = require('../native/engine/world-career.cjs');
  const ouvrir = () => M.ouvrir({ dataDir: dossier, journal: true, deferredCommits: true, savePolicy: 'mois', hebdomadaire: true, testVm: true });
  // Écriture directe dans la carrière, puis enregistrement : sans lui, la copie d'annulation du moteur (texte de la dernière
  // sauvegarde) remettrait la carrière d'avant ces transferts à la commande suivante.
  const transferts = (jeu, vendu, vente, achat) => { jeu.bridge.vm.run(`(()=>{const c=S.clubs[S.club];
    const v=c.players[${vendu}];c.players.splice(${vendu},1);S.lineup=S.lineup.map(id=>id===v.id?null:id);S.reserves=S.reserves.map(id=>id===v.id?null:id);S.clubs[5].players.push(v);S.ledger.unshift({title:'Vente : '+v.name+' (départ le 3 septembre)',amount:${vente}});
    const a=S.clubs[7].players.pop();c.players.push(a);S.ledger.unshift({title:'Indemnité de transfert : '+a.name+' (arrivée le 3 septembre)',amount:-${achat}});})()`); jeu.call('save'); };
  let jeu = ouvrir();
  try {
    let model = M.jouer(jeu, M.creer(jeu, 29), 1);
    transferts(jeu, 3, 250000, 120000);
    transferts(jeu, 8, 40000, 180000);
    M.jouer(jeu, model, 1);
    jeu.bridge.vm.run(`(()=>{const ed=CDWorldCareer.edition(S);const W=(${creerMoteur})(ed,e=>CDWorldCareer.edition(e)===ed,CDWorldInitialContracts,CDWorldLnrCalendar,CDWorldSeniorCalibration,CDWorldPlayerCorrections);
      const joues=new Set(S.history.map(r=>r.fixtureId));
      while(S.worldMode.fixtures.some(f=>!joues.has(f.id))){
       for(const f of S.worldMode.fixtures.filter(f=>!joues.has(f.id))){
        const pair=[f.homeId,f.awayId],gagne=Math.min(...pair),tries=pair.map(id=>id===gagne?3:1);
        const r={pair,tries,score:tries.map(k=>7*k),duration:80,weather:'Sec',season:S.season,competitionId:f.competitionId,leagueId:f.competitionId,
         fixtureId:f.id,phase:f.phase,week:f.week,round:f.week,competitionRound:f.round,date:f.date,poolId:f.poolId??null,neutral:f.neutral,
         stats:tries.map(k=>({...makeStats(),conversions:k,conversionAttempts:k})),...(f.neutral?{}:{affluence:4000+f.week})};
        if(!['league','pool','promotion'].includes(f.phase)){r.winner=gagne;r.decision={method:'score',extraTime:false,redCards:[0,0]};}
        S.history.push(r);joues.add(f.id);
       }
       W.planStages(S);
      }
      S.worldMode.week=W.sizing(S).rounds;W.sync(S,new Map());S.ending='Fin de saison.';
      const ordre=new Map(S.worldMode.fixtures.map((f,i)=>[f.id,i]));S.history.sort((a,b)=>ordre.get(a.fixtureId)-ordre.get(b.fixtureId));})()`);
    jeu.regler(jeu.call('snapshot'));
    jeu.call('save');
    jeu.fermer();
    jeu = ouvrir();
    jeu.regler(jeu.call('snapshot'));
    model = jeu.regler(jeu.call('next_season', { confirmed: true }));
    transferts(jeu, 5, 90000, 60000);
    model = M.jouer(jeu, model, 1);
    const d = model.devenusClub;
    assert.ok(d.saisons.length >= 2 && d.compteurs.arrives >= 3 && d.compteurs.partis >= 3, 'arrivées et départs sur deux saisons');
    jeu.call('save');
  } finally { jeu.fermer(); }
}

test('Club › Histoire › Anciens et recrues : saisons, arrivés et partis, début de carrière, trois résolutions', {
  skip: !process.env.CD_GODOT_EXECUTABLE && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent',
  timeout: 900000,
}, () => {
  const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-devui-club-devenus-'));
  preparer(profile);
  const graphique = !!process.env.CD_DEVENUS_CAPTURES;
  const result = spawnSync(process.env.CD_GODOT_EXECUTABLE, [
    ...(graphique ? ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--headless']),
    '--audio-driver', 'Dummy', '--max-fps', '120', '--path', 'native/godot',
    '--script', path.resolve(__dirname, 'godot-club-devenus.gd'),
  ], {
    env: { ...process.env, CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_DATA_DIR: profile },
    encoding: 'utf8', windowsHide: true, timeout: 600000,
  });
  const output = (result.stdout || '') + (result.stderr || '');
  fs.writeFileSync(path.join(profile, 'godot.log'), output);
  console.log(output.trim());
  console.log('Preuves devenus : ' + profile);
  if (result.error) throw result.error;
  assert.equal(result.status, 0, output);
  assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error|ERROR:/);
  assert.match(output, /CLUB DEVENUS : [1-9][0-9]* contrôles, 0 échec/);
  fs.rmSync(profile, { recursive: true, force: true });
});
