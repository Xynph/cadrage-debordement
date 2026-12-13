'use strict';
// Composition « comme FM » (03/12/2026), partie 9/12 : suites tests/feuille-fm*.cjs, aides dans helpers/feuille-fm-commun.cjs.
const { test } = require('node:test');
const { assert, createHash, M, skipMatchTalk, ventes, mutations, VIDE, run, lire, feuille, jeunes, creer, monde, JOUR_DU_MATCH, SANS_PILIER_GAUCHE, TEMOIN_MESSAGES } = require('./helpers/feuille-fm-commun.cjs');

test('Staff : la délégation permanente compose au départ et au coup d’envoi', () => monde({ hebdomadaire: true }, jeu => {
  let model = creer(jeu, 'staff');
  assert.equal(model.meta.feuilleMode, 'staff');
  assert.equal(model.decisions.delegation.lineup, true);
  assert.equal(model.selection.valid, true);
  model = jeu.call('set_delegation', { key: 'feuille', mode: 'manuel' });
  assert.equal(model.decisions.delegation.lineup, false);
  model = jeu.call('set_delegation', { key: 'feuille', mode: 'staff' });
  assert.equal(model.decisions.delegation.lineup, true);
  M.jusquAuMatch(jeu, model);
  run(jeu, 'S.lineup[0]=null;');
  model = jeu.call('begin_match', { delegated: true, composition: false });
  assert.ok(model.live, 'la délégation permanente s’applique au coup d’envoi');
  assert.ok(feuille(jeu).every(Boolean));
}));
