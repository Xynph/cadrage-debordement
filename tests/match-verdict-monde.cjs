'use strict';
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer, jusquAuMatch, jouerLeMatch } = require('./helpers/carriere-monde.cjs');

// Le moteur départage un vrai quart d'URC en carrière Monde.
function projectionVerdict() {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true, matchHighlights: 'aucun' });
  try {
    jouerLeMatch(jeu, jusquAuMatch(jeu, creer(jeu, 40)), { delegue: false });
    const run = source => jeu.bridge.vm.run(source);
    run(`var rencontreTest = S.live;
      rencontreTest.worldContext = {...rencontreTest.worldContext, competitionId: 'urc', phase: 'quarter'};
      var finPeriodeTest = minute => {
        rencontreTest.minute = minute;
        endFlowPeriod(rencontreTest);
        if (rencontreTest.flow.atBreak) { resumeFlowHalf(rencontreTest); rencontreTest.paused = false; }
      };
      finPeriodeTest(42); finPeriodeTest(83); finPeriodeTest(94); finPeriodeTest(105);`);
    return jeu.call('snapshot');
  } finally { jeu.fermer(); }
}

if (require.main === module) {
  const fin = projectionVerdict();
  test('Le bilan désigne le qualifié aux tirs au but avec le score du terrain', () => {
    const { live } = fin;
    assert.equal(live.decision.kind, 'shootout');
    assert.deepEqual(live.score, [0, 0]);
    assert.equal(live.direct.pourquoi.issue, live.decision.winner === fin.club.id ? 'victoire' : 'defaite');
  });
}
module.exports = { projectionVerdict };
