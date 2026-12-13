'use strict';

const assert = require('node:assert/strict');
const test = require('node:test');
const { jouerDuel } = require('./helpers/duel-marche-ia.cjs');

test('Monde : le vendeur refuse 310 000 € hors liste quand il demande 390 000 €', t => {
  const r = jouerDuel(t, [{ cash: 1200000, ambition: 25, demande: 5000 }], true);
  assert.equal(r.valeur, 260000);
  assert.deepEqual(r.mouvements, [], 'la demande brute hors liste doit bloquer cette vente');
  assert.equal(r.echecs, 1);
  assert.equal(r.accord, null);
  assert.deepEqual(r.soldes, [0, 0]);
});

test('Monde : un retour au club formateur accepté hors liste se paie au plafond', t => {
  // Offre brute de 400 000 € devant une demande de 390 000 €. La caisse couvre 260 000 €.
  const r = jouerDuel(t, [{ cash: 620000, ambition: 100, demande: 5000, formateur: true }], true);
  assert.equal(r.valeur, 260000);
  assert.deepEqual(r.mouvements, [[r.acheteurs[0], 260000]]);
  assert.equal(r.accord.montant, 260000);
  assert.deepEqual(r.soldes, [260000, -260000]);
});
