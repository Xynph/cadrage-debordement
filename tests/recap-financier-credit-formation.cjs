'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const { preparerFin } = require('./helpers/fin-de-saison-monde.cjs');

// Premiership : le crédit de formation (club-budget.cjs, CREDIT_ACADEMIE, #1498) relève le plafond salarial à la
// clôture. Le récap (solde « Fin », copie de la bascule) et la vraie bascule passent par la même clôture
// (budgetCalculCloture) : le crédit y est compté, aucune amende de dépassement, et le récap annonce le solde clos.
test('Monde : le récap annonce le solde clos d’un club de Premiership couvert par son crédit de formation', () => {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true, mandatoryPress: false, internationalCareer: false });
  const vm = jeu.bridge.vm;
  try {
    let model = creer(jeu, 30);
    model = jeu.call('academy_activate', { ...model.clubLife.academyPathways.context, confirmed: true });
    // Six jeunes du centre passés professionnels : crédit maximal (6 × 115 000 €).
    const jeunes = vm.run(`(() => {
      const c = club();
      const formes = S.development.academy.filter(p => p.age >= 18).slice(0, 6);
      for (const p of formes) {
        S.development.academy = S.development.academy.filter(q => q !== p);
        Object.assign(p, { academy: false, age: 21, salary: 1200, contractEnd: S.season + 2 });
        c.players.push(p);
      }
      return formes.length;
    })()`);
    assert.equal(jeunes, 6);
    preparerFin(jeu);
    // Masse au-dessus du plafond de base (7,5 M€) mais sous le plafond relevé par le crédit ; crédit capturé par la bascule.
    vm.run('{const k=S.clubBudget.clubs[S.club];k.masse=8000200;delete k.creditAcademie;}');
    assert.equal(vm.run('budgetLigue(S.club)'), 'prem');
    assert.equal(vm.run('nativeClubBudget.creditAcademie(budgetLigue(S.club),club().players,S.club)'), 690000);

    const graine = vm.seed();
    const bilan = jeu.call('snapshot').seasonRecap.finances;
    assert.equal(vm.seed(), graine, 'le récap ne consomme pas la graine');

    // Vraie bascule : solde du club géré juste après sa clôture.
    vm.run(`{
      const orig = budgetCloturer;
      globalThis.__soldeClos = null;
      budgetCloturer = function () {
        const avant = S.clubBudget.clubs[S.club].clos === true, r = orig.apply(this, arguments);
        if (!avant && S.clubBudget.clubs[S.club].clos === true && __soldeClos === null) __soldeClos = club().cash;
        return r;
      };
    }`);
    // Grand livre : les nouvelles écritures arrivent en tête (economy.js, ledgerEntry), 100 lignes au plus. Écritures de
    // la bascule = tête du livre avant que l'ancien livre ne reprenne.
    const avant = JSON.parse(vm.run('JSON.stringify(S.ledger)'));
    assert.equal(jeu.call('next_season', { confirmed: true }).meta.season, 2);
    const apres = JSON.parse(vm.run('JSON.stringify(S.ledger)'));
    let nouvelles = 0;
    const meme = k => JSON.stringify(apres.slice(k)) === JSON.stringify(avant.slice(0, apres.length - k));
    while (nouvelles < apres.length && !meme(nouvelles)) nouvelles++;
    assert.ok(nouvelles > 0, 'la bascule a écrit au grand livre');
    const ecritures = apres.slice(0, nouvelles).map(e => e.title);
    assert.equal(ecritures.some(t => t.startsWith('Amende de la ligue (dépassement du plafond salarial')), false,
      'le crédit de formation couvre le dépassement');
    assert.ok(ecritures.some(t => t.startsWith('Prime de classement')), 'clôture passée');
    assert.equal(bilan.cashEnd, vm.run('__soldeClos'), 'le récap annonce le solde réellement clos');
  } finally {
    jeu.fermer();
  }
});
