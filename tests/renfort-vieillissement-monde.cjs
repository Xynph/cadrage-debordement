'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

test('Un renfort sans expérience ne gagne ni niveau ni potentiel en vieillissant', () => {
  const jeu = ouvrir({ hebdomadaire: true, rapide: true, testVm: true });
  try {
    creer(jeu, 103);
    const bilan = JSON.parse(jeu.bridge.vm.run(`JSON.stringify((() => {
      const managed = S.clubs.find(c => c.id !== S.club && c.players.filter(p => p.id.startsWith('depth-')).length >= 2);
      const [renfort, veteran] = managed.players.filter(p => p.id.startsWith('depth-'));
      function vieillir(p, age, niveau, plafond) {
        Object.assign(p, { age, rating: niveau, skillBase: niveau });
        Object.assign(p.dev, { potential: plafond, seasonStart: niveau, xp: 0, minutes: 0, appearances: 0 });
        ageDevelopmentPlayer(p);
        return { age: p.age, niveau: p.rating, plafond: p.dev.potential };
      }
      return [vieillir(renfort, 25, 40, 42), vieillir(veteran, 36, 50, 58)];
    })())`));
    assert.deepEqual(bilan, [
      { age: 26, niveau: 40, plafond: 42 },
      { age: 37, niveau: 48, plafond: 56 }
    ]);
  } finally {
    jeu.fermer();
  }
});
