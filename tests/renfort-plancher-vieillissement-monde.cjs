'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

test('À 37 ans, le niveau compact descend jusqu’à 45 et un niveau inférieur reste acquis', () => {
  const jeu = ouvrir({ hebdomadaire: true, rapide: true, testVm: true });
  try {
    creer(jeu, 103);
    const bilan = JSON.parse(jeu.bridge.vm.run(`JSON.stringify((() => {
      const source = S.clubs.flatMap(c => c.players).find(p => p.id.startsWith('depth-') && !p.attributesV2);
      if (!source) throw Error('Renfort compact introuvable');
      return [50, 46, 45, 36, 15].map(rating => {
        const p = JSON.parse(JSON.stringify(source));
        Object.assign(p, { age: 36, rating, skillBase: rating });
        Object.assign(p.dev, { potential: rating + 2, seasonStart: rating });
        ageDevelopmentPlayer(p);
        return [p.age, p.rating, p.dev.decline, p.dev.history.at(-1).end];
      });
    })())`));
    assert.deepEqual(bilan, [
      [37, 48, 2, 50],
      [37, 45, 1, 46],
      [37, 45, 0, 45],
      [37, 36, 0, 36],
      [37, 15, 0, 15],
    ]);
  } finally {
    jeu.fermer();
  }
});
