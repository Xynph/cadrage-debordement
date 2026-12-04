'use strict';
const assert = require('node:assert/strict');
const M = require('./helpers/carriere-monde.cjs');

const jeu = M.ouvrir({ hebdomadaire: true, rapide: true, testVm: true });
const run = source => jeu.bridge.vm.run(source);
const read = source => JSON.parse(run('JSON.stringify(' + source + ')'));
try {
  M.creer(jeu);
  assert.equal(run('CDWorldCareer.edition(S).mode'), 'world-champ');

  // Une sauvegarde antérieure à la première confrontation ne contient pas encore cette mémoire.
  assert.equal(run('S.interclubWorld'), undefined);
  assert.equal(run('pendingSave=parseSaveDocument(JSON.stringify(createSaveDocument()));confirmSaveImport()'), true);
  assert.equal(run('S.interclubWorld'), undefined);

  // Injecter les résultats à la frontière entre l’historique et ses observateurs,
  // comme le fait la clôture hebdomadaire. Seule la mémoire interclubs est rejouée ici.
  run(`
    S.season = 6;
    const srpClubs = S.worldMode.leagues.srp.members;
    const japanD1 = S.worldMode.leagues['jlo-d1'].members;
    const japanD2 = S.worldMode.leagues['jlo-d2'].members;
    function phaseResult(fixtureId, competitionId, phase, week, pair, score, winningSide) {
      return {fixtureId, competitionId, phase, week, round:week, season:6, pair, score,
        ...(winningSide === undefined ? {} : {winner:pair[winningSide]})};
    }
    const phaseResults = [
      phaseResult('jlo:2031-32:d1-d2:p01:m01', 'jlo-d1-d2', 'promotion', 38, [japanD2[1],japanD1[10]], [14,14]),
      phaseResult('jlo:2031-32:d1-d2:p02:m01', 'jlo-d1-d2', 'promotion', 38, [japanD2[0],japanD1[11]], [20,12]),
      phaseResult('jlo:2031-32:d1-d2:p01:m02', 'jlo-d1-d2', 'promotion', 39, [japanD1[10],japanD2[1]], [24,20]),
      phaseResult('jlo:2031-32:d1-d2:p02:m02', 'jlo-d1-d2', 'promotion', 39, [japanD1[11],japanD2[0]], [16,13]),
      phaseResult('jlo:2031-32:d1:third-place:m01', 'jlo-d1', 'third-place', 40, [japanD1[2],japanD1[3]], [12,19], 1),
      phaseResult('srp:2032:elimination:m1', 'srp', 'elimination', 40, [srpClubs[2],srpClubs[5]], [21,21], 0),
      phaseResult('srp:2032:elimination:m2', 'srp', 'elimination', 40, [srpClubs[3],srpClubs[4]], [32,7], 0),
    ];
    for (const result of phaseResults) {
      S.worldMode.week = S.round = result.week;
      S.history.push(result);
      worldRecordResult(result);
    }
  `);
  assert.equal(run('S.history.length'), 7, 'les sept résultats sont dans l’historique');
  const results = read('phaseResults');
  const memory = read('CDInterclubWorld.state(S)');
  assert.equal(memory.seasonMatches, 7, 'deux barrages, la petite finale et quatre manches entrent dans la mémoire');
  assert.deepEqual(memory.seen, results.map(result => '6:' + result.fixtureId));
  assert.deepEqual(memory.events.map(event => [event.fixtureId, event.phase, event.winner]),
    results.map(result => [result.fixtureId, result.phase, result.winner
      ?? (result.score[0] === result.score[1] ? null : result.pair[result.score[0] > result.score[1] ? 0 : 1])]));
  assert.deepEqual(Object.values(memory.pairs).map(pair => [pair.games, pair.draws, pair.tension]),
    [[2, 1, 0], [2, 0, 0], [1, 0, 0], [1, 0, 0], [1, 0, 0]]);
  assert.equal(run("phaseResults.every(r=>!CDInterclubWorld.validMatch({...S,round:r.week},{...r,competitionId:'elite'}))"), true);
  assert.equal(run("nativeSystems.domain('clubWorld').validate(S)"), true);

  const savedMemory = run('JSON.stringify(S.interclubWorld)');
  run(`
    S.interclubWorld = JSON.parse(JSON.stringify(S.interclubWorld));
    for (const result of phaseResults) {
      S.worldMode.week = S.round = result.week;
      worldRecordResult(result);
    }
  `);
  assert.equal(run('JSON.stringify(S.interclubWorld)'), savedMemory, 'aucun doublon après reprise');
  assert.equal(run('S.season=7;CDInterclubWorld.season(S,6)'), true);
  assert.equal(run('S.interclubWorld.years[0].matches'), 7);
  console.log('Mémoire des clubs Monde S6 : 7 résultats, 5 face-à-face, 0 doublon après reprise, bilan annuel de 7.');
} finally {
  jeu.fermer();
}
