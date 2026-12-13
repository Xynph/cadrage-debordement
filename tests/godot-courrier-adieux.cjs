'use strict';
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');

// Carrière jour par jour préparée par le vrai moteur (club 32, un cadre en fin de contrat) : la saison est close par des
// scores fixes (comme tests/godot-club-legendes.cjs) ; les commandes suivantes du moteur écrivent alors le courrier
// d'adieux. Le vrai Godot rouvre cette partie. CD_ADIEUX_CAPTURES=<dossier> : captures.
function preparer(dossier) {
  const M = require('./helpers/carriere-monde.cjs');
  const creerMoteur = require('../native/engine/world-career.cjs');
  const ouvrir = () => M.ouvrir({ dataDir: dossier, journal: true, deferredCommits: true, savePolicy: 'mois', testVm: true, internationalCareer: false });
  let jeu = ouvrir();
  try {
    jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 32, start: 'veille' }));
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
      S.worldMode.week=W.sizing(S).rounds;W.sync(S,new Map());S.worldMode.day=0;delete S.worldMode.resultConfirmed;delete S.worldMode.suspensionPurges;delete S.worldMode.weeklySuspensionCredits;S.ending='Fin de saison.';
      const ordre=new Map(S.worldMode.fixtures.map((f,i)=>[f.id,i]));S.history.sort((a,b)=>ordre.get(a.fixtureId)-ordre.get(b.fixtureId));})()`);
    jeu.regler(jeu.call('snapshot'));
    jeu.call('save');
    jeu.fermer();
    jeu = ouvrir();
    const model = jeu.regler(jeu.call('snapshot'));
    assert.ok(model.legendesClub.scenes.length >= 1, 'un cadre part : scène d’adieux disponible');
    assert.equal(model.clubLife.clubMail.mails.filter(m => m.type === 'adieux').length, model.legendesClub.scenes.length, 'courrier écrit par le moteur');
    jeu.call('save');
  } finally { jeu.fermer(); }
}

test('Courrier d’adieux : la scène en un clic depuis la Réception, puis le Panthéon, à 1280 et 1920', {
  skip: !process.env.CD_GODOT_EXECUTABLE && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent',
  timeout: 900000,
}, () => {
  const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-courrier-adieux-'));
  preparer(profile);
  const graphique = !!process.env.CD_ADIEUX_CAPTURES;
  const result = spawnSync(process.env.CD_GODOT_EXECUTABLE, [
    ...(graphique ? ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--headless']),
    '--audio-driver', 'Dummy', '--max-fps', '120', '--path', 'native/godot',
    '--script', path.resolve(__dirname, 'godot-courrier-adieux.gd'),
  ], {
    env: { ...process.env, CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_DATA_DIR: profile },
    encoding: 'utf8', windowsHide: true, timeout: 600000,
  });
  const output = (result.stdout || '') + (result.stderr || '');
  console.log(output.trim());
  if (result.error) throw result.error;
  assert.equal(result.status, 0, output);
  assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error|ERROR:/);
  assert.match(output, /COURRIER ADIEUX : [1-9][0-9]* contrôles, 0 échec/);
  fs.rmSync(profile, { recursive: true, force: true });
});
