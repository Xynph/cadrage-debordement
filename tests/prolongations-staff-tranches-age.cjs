'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const { cloreSaison } = require('./helpers/clore-saison-monde.cjs');

test('Monde : le filet applique la tranche d’âge d’entrée et conserve la dernière saison à 35 ans', () => {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true, leanModel: true });
  try {
    creer(jeu, 0);
    const { run } = jeu.bridge.vm;
    const ids = JSON.parse(run(`JSON.stringify((() => {
      const c = club();
      const cadres = c.players.slice().sort((a, b) => roleNote(b) - roleNote(a)).slice(0, 3);
      for (const p of c.players) {
        p.age = 27; p.dev.retireAge = 38; p.contractEnd = S.season + 1; p.salary = 1000;
      }
      c.cash = 10000000;
      for (const [i, age] of [26, 30, 34].entries()) {
        const p = cadres[i];
        p.age = age; p.contractEnd = S.season;
      }
      cadres[2].dev.retireAge = 36;
      return cadres.map(p => p.id);
    })())`));
    cloreSaison(run);
    jeu.call('next_season', { confirmed: true });
    const contrats = JSON.parse(run(`JSON.stringify(${JSON.stringify(ids)}.map(id => {
      const p = club().players.find(p => p.id === id);
      return p && { age: p.age, saisons: p.contractEnd - S.season + 1 };
    }))`));
    assert.deepEqual(contrats, [
      { age: 27, saisons: 2 },
      { age: 31, saisons: 1 },
      { age: 35, saisons: 1 },
    ]);
  } finally {
    jeu.fermer();
  }
});
