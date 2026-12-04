'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const competitions = require('../native/engine/international-competitions.cjs');

test('Une recherche explicite retrouve une édition sortie de la fenêtre, sans ouvrir les autres', t => {
  const jeu = ouvrir({ testVm: true, simulation: true });
  t.after(() => jeu.fermer());
  creer(jeu, 13);
  const mondial = 'rugby-world-cup-2031', tournoi = 'six-nations-2032';
  const resultats = {};
  for (const id of [mondial, tournoi]) {
    let edition = competitions.createEdition(id);
    const scores = {};
    for (const match of edition.fixtures) {
      const score = competitions.simulateResult(edition, match.id, { seed: 'archives-consultation' });
      edition = competitions.recordResult(edition, match.id, score);
      scores[match.id] = score;
    }
    Object.assign(resultats[edition.year] ??= {}, scores);
  }
  jeu.bridge.vm.run(`
    S = { ...S, national: JSON.parse(JSON.stringify(S.national)) };
    S.national.career.date = '2035-09-01';
    Object.assign(S.national.career.results, ${JSON.stringify(resultats)});
  `);
  const avant = jeu.bridge.vm.run('JSON.stringify(S.national)');
  const restore = competitions.restoreEdition, restaurations = [];
  competitions.restoreEdition = function (id, ...args) {
    if ([mondial, tournoi].includes(id)) restaurations.push(id);
    return restore(id, ...args);
  };
  t.after(() => { competitions.restoreEdition = restore; });

  const { international } = jeu.call('snapshot');
  assert.ok(international.archivedEditions.some(edition => edition.id === mondial));
  assert.ok(international.archivedEditions.some(edition => edition.id === tournoi));
  assert.ok(!JSON.parse(JSON.stringify(international.editions)).some(edition => edition.id === mondial));
  assert.deepEqual(restaurations, []);
  assert.equal(international.editions.find(edition => edition.id === 'inconnue'), undefined);
  assert.deepEqual(restaurations, [], 'Une recherche sans résultat ne restaure rien');

  const index = international.archivedEditions.find(edition => edition.id === mondial);
  assert.ok(index, 'La recherche par identifiant doit retrouver le Mondial archivé dans l’index');
  assert.equal(index.hasHost, true);
  assert.deepEqual(restaurations, []);
  const archive = jeu.call('national_edition', { editionId: index.id }).nationalEdition;
  assert.deepEqual(restaurations, [mondial]);
  assert.equal(archive.id, index.id);
  assert.equal(archive.outcome.complete, true);
  assert.ok(archive.host);
  const finale = archive.fixtures.find(match => match.phase === 'final');
  assert.deepEqual(finale.result, resultats[2031][finale.id]);
  assert.equal(jeu.bridge.vm.run('JSON.stringify(S.national)'), avant);
});
