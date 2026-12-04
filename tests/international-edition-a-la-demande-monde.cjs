'use strict';

const assert = require('node:assert/strict');
const test = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const competitions = require('../native/engine/international-competitions.cjs');
const { createEncoder } = require('../native/engine/model-delta.cjs');

function complete(id) {
  let edition = competitions.createEdition(id);
  const results = {};
  for (const fixture of edition.fixtures) {
    const result = competitions.simulateResult(edition, fixture.id, { seed: 'edition-a-la-demande-monde' });
    edition = competitions.recordResult(edition, fixture.id, result);
    results[fixture.id] = result;
  }
  return { edition, results };
}

test('En S10, le sélecteur n’obtient les scores et classements que de l’édition archivée choisie', () => {
  const jeu = ouvrir({ testVm: true, simulation: true });
  const cupId = 'rugby-world-cup-2031', sixId = 'six-nations-2032', partialId = 'six-nations-2033';
  const cup = complete(cupId), six = complete(sixId);
  const partial = Object.fromEntries(Object.entries(complete(partialId).results).slice(0, -1));
  const restored = [];
  const restore = competitions.restoreEdition;
  try {
    creer(jeu, 13);
    jeu.bridge.vm.run(`
      S = { ...S, season: 10, national: JSON.parse(JSON.stringify(S.national)) };
      S.national.career.date = '2035-09-01';
      Object.assign(S.national.career.results, ${JSON.stringify({ 2031: cup.results, 2032: six.results, 2033: partial })});
    `);
    competitions.restoreEdition = function (id, ...args) {
      if ([cupId, sixId, partialId].includes(id)) restored.push(id);
      return restore(id, ...args);
    };
    const snapshot = jeu.call('snapshot');
    assert.deepEqual(restored, [], 'L’ouverture habituelle ne doit restaurer aucune édition archivée');
    const archives = snapshot.international.archivedEditions;
    for (const id of [cupId, sixId]) {
      const item = archives.find(edition => edition.id === id);
      assert.ok(item?.name && item.year);
      for (const field of ['fixtures', 'tables', 'standings', 'teams']) assert.ok(!Object.hasOwn(item, field), field);
    }
    assert.ok(!archives.some(edition => edition.id === partialId), 'Édition incomplète exclue');

    const before = jeu.bridge.vm.run('JSON.stringify(S.national)');
    const model = jeu.call('national_edition', { editionId: cupId });
    assert.deepEqual(restored, [cupId]);
    assert.equal(model.nationalEdition.id, cupId);
    assert.equal(model.nationalEdition.year, 2031);
    assert.deepEqual(model.nationalEdition.fixtures, cup.edition.fixtures);
    assert.deepEqual(model.nationalEdition.tables, competitions.standings(cup.edition));
    assert.deepEqual(model.nationalEdition.outcome, competitions.editionOutcome(cup.edition));
    assert.ok(model.nationalEdition.host, 'Le dossier du pays hôte reste consultable');
    const encoder = createEncoder();
    encoder.encode({ model: snapshot });
    const { patch } = JSON.parse(encoder.encode({ model }, encoder.revision()));
    assert.equal(patch.full, false);
    assert.equal(patch.set.nationalEdition.id, cupId, 'Le pont reçoit le détail de l’édition sélectionnée');
    assert.equal(jeu.brut('national_edition', { editionId: partialId }).ok, false);
    assert.equal(jeu.bridge.vm.run('JSON.stringify(S.national)'), before, 'Consultation en lecture seule');

    assert.equal(jeu.call('national_edition', { editionId: sixId }).nationalEdition.id, sixId);
    assert.deepEqual(restored, [cupId, sixId], 'Seules les deux éditions effectivement choisies sont restaurées');
  } finally {
    competitions.restoreEdition = restore;
    jeu.fermer();
  }
});

test('La restauration du Tournoi ne recopie pas le calendrier à chaque score', () => {
  const id = 'six-nations-2032';
  const { edition, results } = complete(id);
  const originalMap = Array.prototype.map;
  let maps = 0;
  let emptyMaps;
  let restored;
  try {
    Array.prototype.map = function (callback, thisArg) {
      if (this.length === edition.fixtures.length && this[0]?.competitionId === id) maps++;
      return originalMap.call(this, callback, thisArg);
    };
    competitions.restoreEdition(id);
    emptyMaps = maps;
    restored = competitions.restoreEdition(id, results);
  } finally {
    Array.prototype.map = originalMap;
  }
  assert.deepEqual(restored.fixtures, edition.fixtures);
  assert.equal(maps - emptyMaps, emptyMaps, 'Les scores ne nécessitent aucune copie en plus du contrôle des identifiants');
});
