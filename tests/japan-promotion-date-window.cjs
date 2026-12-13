'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

test('Les deux manches de chaque barrage japonais sont dans la fenêtre de leur saison Monde', () => {
  const jeu = ouvrir({ hebdomadaire: true, rapide: true, testVm: true });
  try {
    creer(jeu, 68);
    for (const { year, anchor, dates, window } of [
      { year: 2026, anchor: '2026-08-31', dates: ['2027-05-22', '2027-05-29'], window: ['2027-05-21', '2027-05-30'] },
      { year: 2031, anchor: '2031-08-25', dates: ['2032-05-15', '2032-05-22'], window: ['2032-05-14', '2032-05-23'] },
    ]) {
      const { pairs, fixtures } = JSON.parse(jeu.bridge.vm.run(`JSON.stringify((() => {
        const table = (id, played) => S.worldMode.leagues[id].members.map((club, i) => ({
          id: club, rank: i + 1, played, sportingTie: false,
        }));
        return CDWorldJapan.promotion({
          d1: table('jlo-d1', 18), d2: table('jlo-d2', 14), year: ${year}, anchor: '${anchor}',
        });
      })())`));
      assert.equal(pairs.length, 2);
      assert.equal(fixtures.length, 4);
      for (const pair of pairs) {
        const legs = fixtures.filter(fixture => fixture.id.startsWith(`${pair.id}:`));
        assert.deepEqual(legs.map(leg => leg.date), dates);
        for (const leg of legs) {
          assert.ok(
            pair.dateWindow[0] <= leg.date && leg.date <= pair.dateWindow[1],
            `${pair.id} : manche du ${leg.date} hors de la fenêtre ${pair.dateWindow.join(' au ')}`,
          );
          assert.deepEqual(leg.dateWindow, pair.dateWindow);
        }
        assert.deepEqual(pair.dateWindow, window);
      }
    }
  } finally {
    jeu.fermer();
  }
});
