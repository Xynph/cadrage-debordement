'use strict';

const assert = require('node:assert/strict');
const { after, before, test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

// Le récap n'est sauté que pendant une vraie attente de la sélection : sa date dans l'intersaison du club
// (entre le jour du club et la prochaine ouverture, seul cas qu'une carrière chargée admet). Une date de la sélection
// restée avant le jour du club (état recomposé, comme les tests de récap de main) garde le récap de main.
let jeu;
before(() => {
  jeu = ouvrir({ testVm: true, simulation: true });
  creer(jeu, 13);
});
after(() => jeu.fermer());

test('Monde : récap calculé si la date de la sélection précède le jour du club, sauté pendant la vraie attente', () => {
  const vm = jeu.bridge.vm;
  vm.run(`S = { ...S, season: 5, phase: 'ended', national: JSON.parse(JSON.stringify(S.national)) };`);
  const dates = JSON.parse(vm.run('JSON.stringify({date:S.national.career.date,today:CDWorldCareer.calendarToday(S),open:CDWorldCareer.nextOpening(S)})'));
  assert.ok(dates.date < dates.today, 'date de la sélection restée avant le jour du club');

  let model = jeu.call('snapshot');
  assert.equal(model.meta.canAdvanceSeason, false, 'saison suivante grisée comme sur main');
  assert.ok(model.seasonRecap, 'récap calculé comme sur main');
  assert.equal(model.seasonRecap.season, 5);

  vm.run(`S = { ...S, national: { ...S.national, career: { ...S.national.career, date: ${JSON.stringify(dates.today)} } } };`);
  model = jeu.call('snapshot');
  assert.equal(model.meta.canAdvanceSeason, false);
  assert.equal(model.seasonRecap, null, 'vraie attente de la sélection : récap non calculé');

  vm.run(`S = { ...S, national: { ...S.national, career: { ...S.national.career, date: ${JSON.stringify(dates.open)} } } };`);
  model = jeu.call('snapshot');
  assert.equal(model.meta.canAdvanceSeason, true);
  assert.ok(model.seasonRecap && model.seasonRecap.season === 5, 'réouverture atteinte : récap');
});
