'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir } = require('./helpers/carriere-monde.cjs');
const { terminerCalendrier } = require('./helpers/calendrier-monde-synthetique.cjs');
const competitions = require('../native/engine/international-competitions.cjs');
const convocations = require('../native/engine/international-callups.cjs');
const { createInternationalCareer } = require('../native/engine/international-career.cjs');
const { createManagerRole } = require('../native/engine/international-manager.cjs');

// Intersaison d'un manager qui dirige aussi une sélection : tant que la sélection attend la prochaine ouverture,
// « saison suivante » est grisée (canAdvanceSeason) et le récap inaccessible ; il n'est pas calculé, et le solde clos
// (copie de la bascule, worker.cjs nativeArreteClub, ≈ 3 s) n'est pas lancé. Dès que le récap peut s'afficher, il
// redevient complet et égal à un recalcul à froid. Compteur : chaque copie clôture une fois le club géré.
test('Monde : pas de récap ni de solde clos les jours d’attente de la sélection, récap complet dès qu’il peut s’afficher', () => {
  const jeu = ouvrir({ testVm: true, internationalCareer: false, mandatoryPress: false });
  const vm = jeu.bridge.vm;
  try {
    jeu.call('new_career', { mode: 'world-champ', club: 30, start: 'premiers-clubs' });
    terminerCalendrier(vm);
    const carriere = createInternationalCareer(competitions, convocations);
    vm.run(`S.national=${JSON.stringify({ career: carriere.initial('2027-07-06', 4242), role: createManagerRole({ date: '2027-07-06' }, []), mail: [] })}`);
    const budget = vm.ctx.nativeClubBudget;
    let copies = 0;
    vm.ctx.nativeClubBudget = { ...budget, cloture(params) { if (params.joue) copies++; return budget.cloture(params); } };

    let model = jeu.call('snapshot');
    for (let jour = 0; jour < 3; jour++) {
      assert.equal(model.meta.phase, 'ended');
      assert.equal(model.meta.canAdvanceSeason, false, 'sélection en attente : saison suivante grisée');
      assert.equal(model.seasonRecap, null, 'récap inaccessible, non calculé');
      assert.equal(copies, 0, 'aucune copie de la bascule les jours d’attente');
      model = jeu.call('advance_day', { fromDate: vm.run('S.national.career.date') });
    }
    assert.equal(copies, 0);

    // Réouverture atteinte : le récap peut s'afficher, complet, avec le solde réellement clos.
    vm.run('S.national.career.date = CDWorldCareer.nextOpening(S)');
    model = jeu.call('snapshot');
    assert.equal(model.meta.canAdvanceSeason, true);
    const recap = model.seasonRecap;
    assert.ok(recap && recap.finances && Number.isFinite(recap.finances.cashEnd), 'récap complet dès qu’il peut s’afficher');
    assert.equal(copies, 1, 'une copie pour le solde clos');
    const graine = vm.seed();
    assert.deepEqual(jeu.call('snapshot').seasonRecap, recap);
    assert.equal(copies, 1, 'même état, même graine : bilan mémorisé');

    // Recalcul à froid (la mémoire ne garde qu'un bilan : un calcul sous une autre graine l'en chasse).
    vm.setSeed(graine + 1); vm.run('nativeArreteClub(S)'); vm.setSeed(graine);
    const n = copies;
    assert.deepEqual(jeu.call('snapshot').seasonRecap, recap, 'récap = recalcul à froid');
    assert.equal(copies, n + 1);
    assert.equal(recap.finances.cashEnd, vm.run('JSON.stringify(nativeArreteClub(S).cash)') * 1, 'solde affiché = solde clos de la bascule');
  } finally { jeu.fermer(); }
});
