'use strict';
// Salaire du staff affiché comme celui des joueurs (décision du directeur, option A, 03/12/2026) :
// dû sur 52 semaines, payé sur les semaines de paie de la saison. Seul l'affichage change :
// le devis renvoyé au moteur et la paie restent le montant exact de chaque paie.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { context } = require('./monde-harness.cjs');

const TOULOUSE = 0, GRAINE = 4242, MEMBRES = 26, HEBDO = 107078, PAIES = 46, SAISON = HEBDO * PAIES; // 4 925 588 €
const lire = (run, expression) => JSON.parse(run('JSON.stringify(' + expression + ')'));
const emploi = 'nativeSystems.domain("staffEmployment")';

test('Monde, Toulouse : total affiché × 52 = paie de la saison, devis inchangé', () => {
  const h = context(GRAINE, { club: TOULOUSE, console: false, bridge: { leanModel: true } });
  try {
    const { run } = h;
    let vue = lire(run, `${emploi}.project()`);
    assert.equal(vue.own.length, MEMBRES);
    assert.equal(vue.weeksPerSeason, PAIES);
    assert.equal(vue.currentWeeklyTotal, HEBDO, 'montant réel de chaque paie, inchangé');
    for (const p of vue.own) assert.equal(p.displaySalary, Math.round(p.salary * PAIES / 52));
    assert.ok(Math.abs(vue.displayWeeklyTotal * 52 - SAISON) <= 26, `affiché ${vue.displayWeeklyTotal} €/sem. × 52 ≈ ${SAISON} €`);

    const confirmation = { context: vue.context, confirmed: true };
    h.command('staff_employment_enable', confirmation);
    vue = lire(run, `${emploi}.project()`);
    const premier = vue.own[0];
    // Le montant affiché n'est pas un devis : le moteur refuse tout autre salaire que celui de la paie.
    assert.notEqual(premier.displaySalary, premier.salary);
    assert.throws(() => h.command('staff_employment_adopt', { ...confirmation, context: vue.context, staffId: premier.id, salary: premier.displaySalary }));
    for (const p of lire(run, `${emploi}.project()`).own)
      h.command('staff_employment_adopt', { ...confirmation, context: lire(run, `${emploi}.project()`).context, staffId: p.id, salary: p.salary });

    vue = lire(run, `${emploi}.project()`);
    assert.equal(run('S.staffEmployment.contracts.reduce((n, c) => n + c.salary, 0)'), HEBDO, 'contrats enregistrés au montant de chaque paie');
    assert.equal(vue.weeklyWages, HEBDO);
    assert.equal(vue.currentWeeklyTotal, HEBDO);
    for (const p of vue.own) {
      assert.equal(p.employed, true);
      assert.equal(p.displayPaidSalary, Math.round(p.paidSalary * PAIES / 52));
      assert.equal(p.severance, Math.min(2, p.remainingPayments) * p.paidSalary, 'indemnité en euros réels');
    }
    assert.equal(vue.displayWeeklyWages, vue.displayWeeklyTotal);
    assert.ok(Math.abs(vue.displayWeeklyTotal * 52 - SAISON) <= 26);
    console.log(`# Toulouse : ${HEBDO} € par paie × ${PAIES} = ${SAISON} € ; affiché ${vue.displayWeeklyTotal} €/sem. (× 52 = ${vue.displayWeeklyTotal * 52} €)`);

    // Renforts par service : forfait par poste et total de la semaine affichés selon la même règle, paie inchangée.
    h.command('staff_services_target', { service: 'coaching', cible: 1 });
    const services = lire(run, 'nativeSystems.domain("staffServices").project()');
    const coaching = services.services.find(x => x.id === 'coaching');
    assert.equal(coaching.enPlus.length, 1);
    assert.equal(coaching.salaire.parPoste, 2500, 'forfait de chaque paie inchangé');
    assert.equal(coaching.salaire.affiche.parPoste, Math.round(2500 * PAIES / 52));
    assert.equal(coaching.salaire.affiche.semaine, Math.round(coaching.salaire.semaine * PAIES / 52));
    assert.equal(services.salaireSemaineAffiche, Math.round(services.salaireSemaine * PAIES / 52));
  } finally { h.close(); }
});
