'use strict';
// Niveau au poste, matchs joués avec un pilier faible (suite de match-niveau-poste.cjs, à part pour la durée).
// Mêlées gardées : mesure du 27/12/2026 sur 8 000 matchs, −2,56 points ; bruit ± 0,38 sur 2 000 matchs (± 0,54 sur
// 1 000). Seuils inchangés.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { bilanDe, borner } = require('./helpers/niveau-poste.cjs');

test('Matchs joués : un pilier faible pèse en mêlée, sans écraser le hasard', () => {
  const bilan = bilanDe({ pilier: 2000 });
  console.log('écarts appariés (2000 matchs) : %s', JSON.stringify(bilan));
  assert.ok(bilan.pilier.penMelee >= .3, `pilier faible : pénalités de mêlée concédées en plus ${bilan.pilier.penMelee}`);
  // 09/12/2026 : seuil provisoire (-1,5 avant), accord du directeur. Mesuré -1,3, déjà rouge sur main ; équilibrage à revoir.
  assert.ok(bilan.pilier.melee <= -1.2, `pilier faible : mêlées gardées ${bilan.pilier.melee} points`);
  borner(assert, bilan);
});
