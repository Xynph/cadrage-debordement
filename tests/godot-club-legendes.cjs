'use strict';
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const assert = require('node:assert/strict');
const { lancer, deuxALaFois } = require('./helpers/deux-a-la-fois.cjs');
const { test } = require('node:test');

// Carrière préparée par le vrai moteur (club 32, qui compte un cadre en fin de contrat) : quelques matchs joués, puis la
// saison est close par des scores fixes (comme tests/legendes-club.cjs) : le dernier match à domicile est passé, la scène
// d'adieux existe. Le vrai Godot rouvre cette partie.
function debutDeSaison(dossier) {
  const M = require('./helpers/carriere-monde.cjs');
  const jeu = M.ouvrir({ dataDir: dossier, journal: true, deferredCommits: true, savePolicy: 'mois', hebdomadaire: true, testVm: true });
  try {
    const model = M.jouer(jeu, M.creer(jeu, 29), 3);
    assert.ok(model.legendesClub.adieux.length === 0 && model.legendesClub.cadres.length === 2, 'personne sur le départ, deux cadres');
    jeu.call('save');
  } finally { jeu.fermer(); }
}

function preparer(dossier) {
  const M = require('./helpers/carriere-monde.cjs');
  const creerMoteur = require('../native/engine/world-career.cjs');
  const ouvrir = () => M.ouvrir({ dataDir: dossier, journal: true, deferredCommits: true, savePolicy: 'mois', hebdomadaire: true, testVm: true });
  let jeu = ouvrir();
  try {
    M.jouer(jeu, M.creer(jeu, 32), 2);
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
    const model = jeu.regler(jeu.call('snapshot'));
    assert.ok(model.legendesClub.scenes.length >= 1, 'un cadre part : scène d’adieux disponible');
    jeu.call('save');
  } finally { jeu.fermer(); }
}

if (process.argv[2] === '--preparer') (process.argv[3] === 'fin' ? preparer : debutDeSaison)(process.argv[4]);
else test('Club › Histoire › Légendes : XV, Panthéon, adieux et scène d’un cadre qui part, trois résolutions', {
  skip: !process.env.CD_GODOT_EXECUTABLE && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent',
  timeout: 900000,
}, async () => {
  // Deux parties indépendantes, jouées en même temps (25/12/2026) ; chaque carrière se prépare dans son propre processus.
  await deuxALaFois([['fin', ''], ['debut', 'cadres']], ([preparation, partie]) => jouerGodot(preparation, partie));
});

async function jouerGodot(preparation, partie) {
  const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-legui-club-legendes-'));
  const p = await lancer(process.execPath, [__filename, '--preparer', preparation, profile], { env: process.env });
  assert.equal(p.status, 0, 'carrière « ' + preparation + ' » : ' + (p.error?.message || p.signal || '') + p.output.slice(-3000));
  const graphique = !!process.env.CD_LEGENDES_CAPTURES;
  const result = await lancer(process.env.CD_GODOT_EXECUTABLE, [
    ...(graphique ? ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--headless']),
    '--audio-driver', 'Dummy', '--max-fps', '120', '--path', 'native/godot',
    '--script', path.resolve(__dirname, 'godot-club-legendes.gd'),
  ], {
    env: { ...process.env, CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_DATA_DIR: profile, CD_LEGENDES_PARTIE: partie },
    timeout: 600000,
  });
  const output = result.output;
  fs.writeFileSync(path.join(profile, 'godot.log'), output);
  console.log(output.trim());
  console.log('Preuves légendes : ' + profile);
  if (result.error) throw result.error;
  assert.equal(result.status, 0, output);
  assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error|ERROR:/);
  assert.match(output, /CLUB LEGENDES : [1-9][0-9]* contrôles, 0 échec/);
  fs.rmSync(profile, { recursive: true, force: true });
}
