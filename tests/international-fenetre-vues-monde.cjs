'use strict';

const assert = require('node:assert/strict');
const test = require('node:test');
const { ouvrir } = require('./helpers/carriere-monde.cjs');
const competitions = require('../native/engine/international-competitions.cjs');

function complete(id) {
  let edition = competitions.createEdition(id);
  const results = {};
  for (const fixture of edition.fixtures) {
    const result = competitions.simulateResult(edition, fixture.id, { seed: 'fenetre-nationale-monde' });
    edition = competitions.recordResult(edition, fixture.id, result);
    results[fixture.id] = result;
  }
  return results;
}

test('Le bilan et l’agenda français en S10 gardent leur fenêtre lorsque 2031 est archivée', () => {
  const jeu = ouvrir({ testVm: true, simulation: true });
  try {
    jeu.call('new_career', { mode: 'world-champ', club: 13, nationalRole: 'dual', nation: 'FRA' });
    jeu.bridge.vm.run(`
      S = { ...S, season: 10, national: JSON.parse(JSON.stringify(S.national)) };
      S.national.career.date = '2035-09-01';
      S.national.career.results[2034] = ${JSON.stringify(complete('six-nations-2034'))};
    `);
    const before = jeu.call('snapshot').international;
    assert.equal(before.nation, 'FRA');
    const agenda = data => data.editions.flatMap(edition => edition.fixtures
      .filter(fixture => fixture.homeId === 'FRA' || fixture.awayId === 'FRA'));
    const bilan = data => agenda(data).filter(fixture => fixture.result).map(fixture => fixture.id);
    assert.ok(agenda(before).some(fixture => fixture.date > '2035-09-01'));
    assert.ok(bilan(before).some(id => id.startsWith('six-nations-2034-')));
    jeu.bridge.vm.run(`
      S = { ...S, national: JSON.parse(JSON.stringify(S.national)) };
      S.national.career.results[2031] = ${JSON.stringify(complete('rugby-world-cup-2031'))};
    `);
    const after = jeu.call('snapshot').international;
    assert.deepEqual(bilan(after), bilan(before), 'La tuile Bilan conserve exactement ses résultats');
    assert.deepEqual(agenda(after), agenda(before), 'L’agenda conserve exactement ses rencontres');
    assert.deepEqual(after.editions, before.editions);
  } finally {
    jeu.fermer();
  }
});
