'use strict';

const assert = require('node:assert/strict');
const { after, afterEach, before, test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const competitions = require('../native/engine/international-competitions.cjs');

let jeu;
before(() => {
  jeu = ouvrir({ testVm: true, simulation: true });
  creer(jeu, 13);
  jeu.bridge.vm.run('const etatInitialRecap = S;');
});
afterEach(() => jeu.bridge.vm.run('S = etatInitialRecap;'));
after(() => jeu.fermer());

test('Le Challenge gagné en S5 figure dans le récap sans titre national', () => {
  jeu.bridge.vm.run(`
    const europeRecap = JSON.parse(JSON.stringify(S.worldMode.europe));
    S = { ...S, season: 5, phase: 'ended', worldMode: { ...S.worldMode, europe: europeRecap } };
    S.worldMode.europe.challenge.champion = S.club;
    S.worldMode.europe.challenge.phase = 'ended';
  `);
  const recap = jeu.call('snapshot').seasonRecap;
  assert.equal(recap.season, 5);
  assert.notEqual(recap.verdict.code, 'champion');
  assert.deepEqual(recap.trophies, ['Coupe continentale Accession']);
});

test('La Coupe du monde 2031 achevée reste consultable en janvier 2033', () => {
  const id = 'rugby-world-cup-2031';
  let edition = competitions.createEdition(id);
  const results = {};
  for (const fixture of edition.fixtures) {
    const result = competitions.simulateResult(edition, fixture.id, { seed: 'archives-2031' });
    edition = competitions.recordResult(edition, fixture.id, result);
    results[fixture.id] = result;
  }
  const expected = competitions.editionOutcome(edition);
  assert.equal(expected.complete, true);
  assert.equal(expected.winnerIds.length, 1);
  jeu.bridge.vm.run(`
    S = { ...S, national: JSON.parse(JSON.stringify(S.national)) };
    S.national.career.date = '2032-12-31';
    S.national.career.results[2031] = ${JSON.stringify(results)};
  `);
  assert.deepEqual(jeu.call('snapshot').international.editions.find(e => e.id === id).outcome, expected);
  jeu.bridge.vm.run(`
    S.national.career.date = '2033-01-01';
    S = { ...S, national: JSON.parse(JSON.stringify(S.national)) };
  `);
  const index = jeu.call('snapshot').international.archivedEditions.find(e => e.id === id);
  assert.ok(index, 'La Coupe du monde 2031 doit rester proposée dans le sélecteur');
  const archive = jeu.call('national_edition', { editionId: index.id }).nationalEdition;
  assert.deepEqual(archive.outcome, expected);
  const finale = edition.fixtures.find(f => f.phase === 'final');
  assert.deepEqual(archive.fixtures.find(f => f.id === finale.id).result, finale.result);
});
