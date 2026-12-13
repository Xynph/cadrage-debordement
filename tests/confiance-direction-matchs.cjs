'use strict';
const assert = require('node:assert/strict');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const jeu = ouvrir({ hebdomadaire: true, rapide: true, testVm: true });
try {
  creer(jeu, 88);
  const run = jeu.bridge.vm.run;
  assert.equal(run('CDWorldCareer.active(S)'), true);

  // Trois rencontres réelles du calendrier de Nationale, avec des scores contrôlés.
  // Isole leur enregistrement, puis deux semaines blanches, des simulations de l'IA.
  run(`
    S.trust = 66;
    S.worldMode.fixtures = S.worldMode.fixtures.filter(f =>
      f.week >= 5 || (f.week < 3 && [f.homeId, f.awayId].includes(S.club)));
  `);
  const semaines = [];
  for (let semaine = 0; semaine < 5; semaine++) {
    assert.equal(run('CDWorldCareer.userFixture(S)?.phase ?? null'), semaine < 3 ? 'league' : null);
    semaines.push(JSON.parse(run(`
      (() => {
        const f = CDWorldCareer.userFixture(S);
        if (f) {
          const pair = [f.homeId, f.awayId];
          const score = pair[0] === S.club ? [0, 3] : [3, 0];
          S.live = { pair, score, tries: [0, 0], stats: [{}, {}], minute: 80, weather: 'Sec', finished: true };
        }
        CDWorldCareer.finishWeek();
        return JSON.stringify([club().lost, S.careerManagement.boardHistory.length, S.trust]);
      })()
    `)));
  }
  assert.deepEqual(semaines, [
    [1, 0, 64], [2, 0, 62], [3, 1, 45], [3, 1, 45], [3, 1, 45]
  ], 'le troisième résultat déclenche un seul bilan, sans nouvelle baisse pendant les semaines blanches');
  assert.equal(run('S.careerManagement.boardHistory[0].previous'), 60);
  assert.equal(run('S.news.filter(n => n.includes("Bilan de direction")).length'), 1);
  console.log('Confiance du conseil PASS : 3 défaites, 1 bilan de 60 à 45, 2 semaines stables');
} finally {
  jeu.fermer();
}
