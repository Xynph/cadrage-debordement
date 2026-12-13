'use strict';

const assert = require('node:assert/strict');
const test = require('node:test');
const { jouerDuel } = require('./helpers/duel-marche-ia.cjs');

test('Monde : le duel classe les mises brutes et débite le prix plafonné', t => {
  // 360 000 € + 5 400 €/sem. devant 290 000 € + 7 100 €/sem.
  // La caisse du premier couvre le prix plafonné de 260 000 €, pas les 300 000 € de la surenchère brute.
  const r = jouerDuel(t, [
    { cash: 620000, ambition: 90, demande: 5000 },
    { cash: 1200000, ambition: 0, demande: 7000 },
  ]);
  assert.equal(r.valeur, 260000);
  assert.equal(r.concurrence, 1);
  assert.deepEqual(r.mouvements, [[r.acheteurs[0], 260000]], 'la mise brute départage les deux acheteurs');
  assert.equal(r.accord.acheteurId, r.acheteurs[0]);
  assert.equal(r.accord.salaire, 5400);
  assert.deepEqual(r.soldes, [260000, -260000, 0]);
});
