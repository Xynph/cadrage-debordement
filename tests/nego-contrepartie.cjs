'use strict';
// Négociation : pas de baisse de salaire sans contrepartie (native/engine/nego-donnant.cjs, décision de Léo du 30/12/2026,
// marque de journal « contrepartieSalaire »). Mode Monde : club 9 (gros budget) ; petit club et ancienne ligne de journal :
// tests/nego-contrepartie-rejeu.cjs (séparé : deux carrières de plus).
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const N = require('../native/engine/nego-donnant.cjs');
const { verifier } = require('./helpers/nego-contrepartie.cjs');
const options = { timeout: 900000 };

test('Grand club : sans contrepartie presque rien, avec contrepartie comme avant', options, () => {
  const jeu = ouvrir({ testVm: true, hebdomadaire: true });
  try { creer(jeu, 9); verifier(jeu, 'grand club'); } finally { jeu.fermer?.(); }
});

test('Répliques : assez de tournures, sans doublon', () => {
  const L = N.REGLAGES.contrepartie.repliques, toutes = Object.values(L).flat();
  for (const [k, l] of Object.entries(L)) assert.ok(l.length >= 4, k);
  for (const s of ['role', 'saisons', 'prime', 'clause', 'logement', 'primeMatch', 'primeSelection', 'hausse', 'departDescente']) assert.ok(L['piste:' + s], s);
  assert.equal(new Set(toutes).size, toutes.length);
});
