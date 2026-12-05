'use strict';
// Renforts « postes en plus » (staff-services.cjs) : la séance de la semaine paie leur forfait et laisse un reçu. Une séance
// jouée avant toute cible réglée ne laisse aucun reçu ; si la première cible est réglée ensuite, dans la même semaine,
// personne n'a payé le renfort au forfait : la clôture le garde dans la paie ordinaire (comme sans réglage) et la prévision
// ne compte pas de forfait pour cette semaine-là.

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { context } = require('./monde-harness.cjs');

const TOULOUSE = 0, GRAINE = 4242;
const lire = (run, expression) => JSON.parse(run('JSON.stringify(' + expression + ')'));
const SERVICES = 'nativeSystems.domain("staffServices").project().services';
const service = (run, id) => lire(run, `${SERVICES}.find(s => s.id === ${JSON.stringify(id)})`);
const forfaitsPayes = run => lire(run, 'S.ledger.filter(e => e.title.includes("postes en plus")).map(e => e.amount)');

function suivreCloture(run) {
  run(`{ const avant = budgetSemaine;
    budgetSemaine = function (...args) { const e = avant.apply(this, args); if (args[2].id === S.club) globalThis.traceCloture = e; return e; }; }`);
}
function cloturer(run) {
  run('globalThis.traceCloture = null; finishRound()');
  const ecritures = lire(run, 'globalThis.traceCloture');
  assert.ok(Array.isArray(ecritures), 'clôture du club observée');
  const ligne = fin => -ecritures.filter(e => e.title.endsWith(' · ' + fin)).reduce((n, e) => n + e.amount, 0);
  return { staff: ligne('Salaires du staff'), cotisations: ligne('Cotisations'), fonctionnement: ligne('Fonctionnement du club'),
    forfait: -ecritures.filter(e => e.title.includes('postes en plus')).reduce((n, e) => n + e.amount, 0) };
}

test('Première cible réglée après la séance : le renfort, que la séance n’a pas payé, reste payé en ordinaire', () => {
  const h = context(GRAINE, { club: TOULOUSE, console: false, bridge: { leanModel: true } });
  try {
    const { run } = h;
    suivreCloture(run);
    assert.equal(lire(run, 'S.staffServices ?? null'), null, 'aucune cible réglée avant la séance');
    h.command('train', { mode: 'normal' });
    assert.deepEqual(forfaitsPayes(run), [], 'la séance n’a payé aucun renfort');
    const seance = h.checkpoint();
    const temoin = cloturer(run); // aucune cible : tout le staff en paie ordinaire
    h.restore(seance);
    h.command('staff_services_target', { service: 'coaching', cible: 1 });
    assert.equal(service(run, 'coaching').enPlus.length, 1, 'un renfort en plus après le premier réglage');
    // Prévision : le forfait de cette semaine n'est plus à payer (la séance est passée sans le payer).
    const prevision = lire(run, 'CDStaffServices.forfaitForecast(S, S.club)');
    assert.ok(prevision.hebdo > 0, 'forfait hebdomadaire des semaines suivantes compté');
    assert.equal(prevision.dejaAuForfait, prevision.hebdo, 'aucun forfait prévu pour la semaine dont la séance est jouée');
    const reglage = cloturer(run);
    console.log(`# premier réglage après la séance : staff ordinaire ${reglage.staff} € (témoin ${temoin.staff} €)`);
    assert.deepEqual(reglage, temoin, 'le renfort, payé par personne à la séance, reste en paie ordinaire');
  } finally { h.close(); }
});

test('Semaine suivante : la séance paie le renfort au forfait et la clôture le retire de la paie ordinaire', () => {
  const h = context(GRAINE, { club: TOULOUSE, console: false, bridge: { leanModel: true } });
  try {
    const { run } = h;
    suivreCloture(run);
    h.command('train', { mode: 'normal' });
    h.command('staff_services_target', { service: 'coaching', cible: 1 });
    const renfort = service(run, 'coaching').enPlus[0];
    cloturer(run);
    h.week(1);
    h.command('train', { mode: 'normal' });
    assert.deepEqual(lire(run, 'S.staffServices.paie.ids'), [renfort], 'la séance suivante a payé le renfort');
    const avec = cloturer(run);
    assert.ok(avec.forfait > 0 || forfaitsPayes(run).length > 0, 'forfait payé par la séance');
  } finally { h.close(); }
});
