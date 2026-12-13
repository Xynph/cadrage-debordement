'use strict';
// Composition « comme FM » (03/12/2026), partie 8/12 : suites tests/feuille-fm*.cjs, aides dans helpers/feuille-fm-commun.cjs.
const { test } = require('node:test');
const { assert, createHash, M, skipMatchTalk, ventes, mutations, VIDE, run, lire, feuille, jeunes, creer, monde, JOUR_DU_MATCH, SANS_PILIER_GAUCHE, TEMOIN_MESSAGES } = require('./helpers/feuille-fm-commun.cjs');
const P = require('./helpers/carrieres-preparees.cjs');

test('Manuel : la saison suivante commence avec une feuille vide', () => monde({ hebdomadaire: true, simulation: true, dataDir: P.copie('fin-saison') }, jeu => {
  // Carrière « Je fais moi-même » créée puis jouée jusqu’à l’échéance de saison dans la VM (sans projection à chaque
  // semaine), une fois par lot (helpers/carrieres-preparees.cjs), puis rouverte.
  assert.equal(run(jeu, 'S.phase'), 'ended');
  const model = jeu.call('next_season', { confirmed: true });
  assert.equal(model.meta.season, 2);
  assert.equal(model.meta.feuilleMode, 'manuel');
  assert.deepEqual(feuille(jeu), VIDE);
}));
