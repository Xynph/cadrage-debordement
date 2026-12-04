'use strict';

const assert = require('node:assert/strict');
const test = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const competitions = require('../native/engine/international-competitions.cjs');

test('La liste des éditions courantes reste un tableau de calendriers, le détail archivé se lit par son index', t => {
  const jeu = ouvrir({ testVm: true, simulation: true });
  t.after(() => jeu.fermer());
  creer(jeu, 13);

  const id = 'six-nations-2032';
  let edition = competitions.createEdition(id);
  const scores = {};
  for (const match of edition.fixtures) {
    const result = competitions.simulateResult(edition, match.id, { seed: 'index-detail-monde' });
    edition = competitions.recordResult(edition, match.id, result);
    scores[match.id] = result;
  }
  jeu.bridge.vm.run(`
    S = { ...S, season: 10, national: JSON.parse(JSON.stringify(S.national)) };
    S.national.career.date = '2035-09-01';
    S.national.career.results[2032] = ${JSON.stringify(scores)};
  `);

  const { international } = jeu.call('snapshot');
  const index = international.archivedEditions.find(item => item.id === id);
  assert.ok(index);
  assert.equal(Object.hasOwn(index, 'fixtures'), false);
  const fixtureId = edition.fixtures[0].id;
  assert.equal(international.editions.find(item => item.fixtures.some(match => match.id === fixtureId)), undefined,
    'Une recherche dans les calendriers courants ne doit jamais recevoir une ligne d’index archivée');
  assert.equal(international.editions.find(item => item.id === id), undefined);
  const { nationalEdition } = jeu.call('national_edition', { editionId: index.id });
  assert.equal(nationalEdition.id, id);
  assert.deepEqual(nationalEdition.fixtures, edition.fixtures);
});
