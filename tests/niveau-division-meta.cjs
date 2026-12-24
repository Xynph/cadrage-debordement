'use strict';
// Repère de division de l'affichage Niveau / Potentiel (20/12/2026) : `meta.niveauDivision` est une simple lecture du
// modèle rendu (moyenne des 15 meilleurs de chaque club de la division), jamais écrite dans la partie.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

test('Le modèle donne le repère de division, plausible et stable', () => {
  const jeu = ouvrir({ testVm: true, hebdomadaire: true, rapide: true });
  const modele = creer(jeu, 102);
  const repere = modele.meta.niveauDivision;
  assert.equal(typeof repere, 'number');
  const notes = modele.squad.map(p => p.rating).filter(Number.isFinite).sort((a, b) => b - a).slice(0, 15);
  const nous = notes.reduce((a, b) => a + b, 0) / notes.length;
  assert.ok(repere > 30 && repere < 99 && Math.abs(repere - nous) < 25, `repère ${repere} loin de notre XV ${nous}`);
});
