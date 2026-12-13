'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

test('Un vétéran compact ne passe pas sous 45 et un niveau plus bas n’est pas relevé, même rejoué', () => {
  const jeu = ouvrir({ hebdomadaire: true, rapide: true, testVm: true });
  try {
    creer(jeu, 103);
    const bilan = JSON.parse(jeu.bridge.vm.run(`JSON.stringify((() => {
      const source = S.clubs.flatMap(c => c.players).find(p => p.id.startsWith('depth-'));
      if (!source || source.attributesV2) throw Error('Renfort compact introuvable');
      return [46, 40, 16, 15].map(rating => {
        const p = JSON.parse(JSON.stringify(source));
        Object.assign(p, { age: 36, rating, skillBase: rating });
        Object.assign(p.dev, { potential: rating + 2, seasonStart: rating });
        ageDevelopmentPlayer(p);
        const premierPassage = JSON.stringify(p);
        ageDevelopmentPlayer(p);
        return { age: p.age, rating: p.rating, decline: p.dev.decline, stable: premierPassage === JSON.stringify(p) };
      });
    })())`));
    assert.deepEqual(bilan, [
      { age: 37, rating: 45, decline: 1, stable: true },
      { age: 37, rating: 40, decline: 0, stable: true },
      { age: 37, rating: 16, decline: 0, stable: true },
      { age: 37, rating: 15, decline: 0, stable: true },
    ]);
  } finally {
    jeu.fermer();
  }
});
