'use strict';
// Composition « comme FM » (03/12/2026), partie 8/12 : suites tests/feuille-fm*.cjs, aides dans helpers/feuille-fm-commun.cjs.
const { test } = require('node:test');
const { assert, createHash, M, skipMatchTalk, ventes, mutations, VIDE, run, lire, feuille, jeunes, creer, monde, JOUR_DU_MATCH, SANS_PILIER_GAUCHE, TEMOIN_MESSAGES } = require('./helpers/feuille-fm-commun.cjs');

test('Manuel : la saison suivante commence avec une feuille vide', () => monde({ hebdomadaire: true, simulation: true }, jeu => {
  creer(jeu, 'manuel');
  // Joue l’échéance de saison dans la VM sans produire de projection à chaque semaine.
  for (let semaine = 0; semaine < 48 && run(jeu, 'S.phase!=="ended"'); semaine++) run(jeu, 'finishRound()');
  assert.equal(run(jeu, 'S.phase'), 'ended');
  const model = jeu.call('next_season', { confirmed: true });
  assert.equal(model.meta.season, 2);
  assert.equal(model.meta.feuilleMode, 'manuel');
  assert.deepEqual(feuille(jeu), VIDE);
}));
