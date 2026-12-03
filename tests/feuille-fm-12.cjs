'use strict';
// Composition « comme FM » (03/12/2026), partie 12/12 : suites tests/feuille-fm*.cjs, aides dans helpers/feuille-fm-commun.cjs.
const { test } = require('node:test');
const { assert, createHash, M, skipMatchTalk, ventes, mutations, VIDE, run, lire, feuille, jeunes, creer, monde, JOUR_DU_MATCH, SANS_PILIER_GAUCHE, TEMOIN_MESSAGES } = require('./helpers/feuille-fm-commun.cjs');

test('Historique : même feuille octet par octet pour le même rejeu', () => monde({ hebdomadaire: true }, jeu => {
  const model = creer(jeu);
  assert.equal(run(jeu, 'S.manager.delegation.feuille'), undefined);
  assert.equal(model.meta.feuilleMode, 'historique');
  assert.equal(model.meta.feuille, undefined);
  const etapes = [feuille(jeu)];
  run(jeu, 'S.lineup[0]=null;');
  jeu.call('train', { mode: 'repos' });
  etapes.push(feuille(jeu));
  jeu.call('finish_round');
  etapes.push(feuille(jeu));
  M.jusquAuMatch(jeu, jeu.call('snapshot'));
  jeu.call('begin_match', { delegated: true, composition: true });
  etapes.push(feuille(jeu));
  const empreinte = createHash('sha256').update(JSON.stringify(etapes)).digest('hex');
  assert.equal(empreinte, '7e5726325f7381ee2f7c31f6cf38c83b927ac04c50dbaf35d4b11e0adc7f1b0c');
}));
