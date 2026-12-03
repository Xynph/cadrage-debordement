'use strict';
const assert = require('node:assert/strict');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const dialogue = require('../native/engine/scene-dialogues-bank.json');

const jeu = M.ouvrir({ hebdomadaire: true, rapide: true, testVm: true, seed: 6731 });
let events, recorded;
try {
  M.creer(jeu);
  const run = source => jeu.bridge.vm.run(source);
  assert.equal(run('CDWorldCareer.edition(S).mode'), 'world-champ');
  run(`
    const d1 = S.worldMode.leagues['jlo-d1'].members;
    const d2 = S.worldMode.leagues['jlo-d2'].members;
    const manches = CDWorldJapan.promotion({
      d1:d1.map((id,i)=>({id,rank:i+1,played:18,sportingTie:false})),
      d2:d2.map((id,i)=>({id,rank:i+1,played:14,sportingTie:false})),
      year:2026,anchor:'2026-08-31',
    }).fixtures.slice(0,2);
    function ajouterEcho(id, competitionId, phase, week, pair, score) {
      S.worldMode.week = S.round = week;
      const r = {fixtureId:id, competitionId, phase, season:S.season, pair, score, round:week, week};
      S.history.push(r);
      worldRecordResult(r);
    }
    for (const f of manches) ajouterEcho(f.id, f.competitionId, f.phase, f.week, [f.homeId,f.awayId], [14,14]);
    ajouterEcho('jlo:2026-27:d1:third-place:m01', 'jlo-d1', 'third-place', manches[1].week + 1, [d1[2],d1[3]], [21,14]);
  `);
  recorded = JSON.parse(run('JSON.stringify(S.interclubWorld.events)'));
  run(`
    for (const echo of S.interclubWorld.events) {
      if (echo.phase === 'promotion') echo.reaction = 'La victoire ne doit pas masquer nos lacunes.';
    }
  `);
  events = JSON.parse(run("JSON.stringify(nativeSystems.domain('clubWorld').project().events)"));
} finally {
  jeu.fermer();
}

test('les échos du Japon affichent la phase de la rencontre', () => {
  assert.deepEqual(events.map(e => e.phaseLabel), ['Petite finale','Manche 2','Manche 1']);
});

test('un nul de barrage japonais reprend une réaction de nul existante', () => {
  const attendu = dialogue.entries.find(ligne => ligne.id === 'post_026').text;
  for (const echo of [...recorded, ...events].filter(e => e.phase === 'promotion')) {
    assert.equal(echo.winner, null);
    assert.equal(echo.type, 'nul');
    assert.equal(echo.reaction, attendu);
  }
});
