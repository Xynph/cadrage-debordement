'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

test('Monde : le devis et le reçu engagent les salaires du joker et des espoirs effectivement signés', () => {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true, journal: true });
  try {
    creer(jeu, 0);
    const { run } = jeu.bridge.vm;
    const lire = expression => JSON.parse(run('JSON.stringify(' + expression + ')'));
    const joker = lire(`(() => {
      for (const p of club().players) {
        p.salary = budgetPlancherHebdo();
        if (slotEligible(p, 0) || benchEligible(p, 1)) p.injury = 2;
      }
      (S.startingSalaries.calage ??= {})[budgetLigue(S.club)] = 10;
      // Un libre ne demande pas plus que ses pairs (libresCredibles) : ils sont ici au maximum, sa demande le dépasse encore.
      for (const c of S.clubs) if (c.id !== S.club) for (const p of c.players) p.salary = CONTRACT_MAX_WEEKLY_WAGE;
      const libres = new Map([...S.economy.freeAgents, ...S.market].map(p => [p.id, p]));
      const piliers = [...libres.values()].filter(p => p.pos === POS[0]);
      for (const p of piliers) {
        Object.assign(p, { rating: 99, age: 31, injury: 0 });
        Object.assign(p.dev, { potential: 99, retireAge: 38 });
      }
      const demande = p => salaryDemandBreakdown(p, 'recruit').asked;
      const libre = piliers.sort((a, b) => demande(b) - demande(a))[0];
      S.economy.freeAgents = [libre];
      S.market = [libre];
      return { id: libre.id, demande: demande(libre) };
    })()`);
    assert.ok(joker.demande > 100000);
    run('repairSheet()');
    const etat = () => lire(`({effectif: club().players.map(p => [p.id, p.salary]), caisse: club().cash,
      libres: S.economy.freeAgents.map(p => [p.id, p.salary]), serie: S.playerSerial,
      annonces: S.economy.transfers, courrier: S.manager.serial})`);
    const avantDevis = etat();
    const graine = jeu.bridge.vm.seed();
    const devis = lire('nativeModel().selection.coverage');
    assert.equal(jeu.bridge.vm.seed(), graine, 'consulter le devis ne fait aucun tirage');
    assert.deepEqual(etat(), avantDevis, 'le devis ne signe ni ne publie de transfert');
    assert.ok(devis.slots.length >= 2 && devis.places >= devis.slots.length);
    const avant = new Set(lire('club().players.map(p => p.id)'));
    const accord = { confirmed: true, expectedSlots: devis.slots, expectedTotalWeeklySalary: devis.totalWeeklySalary,
      expectedContracts: devis.contracts };
    const signe = jeu.call('promote_cover', accord);
    const contrats = lire('club().players.map(p => ({id: p.id, salaire: p.salary}))').filter(p => !avant.has(p.id));
    assert.equal(contrats.find(p => p.id === joker.id)?.salaire, 100000);
    assert.equal(contrats.length, devis.slots.length);
    const total = contrats.reduce((somme, p) => somme + p.salaire, 0);
    assert.equal(devis.totalWeeklySalary, total, 'le devis correspond à la somme des contrats');
    assert.deepEqual(devis.contracts.map(c => ({id: c.id, salaire: c.salary})), contrats, 'mêmes joueurs, mêmes salaires');
    assert.equal(signe.meta.coverage.totalWeeklySalary, total, 'le reçu correspond à la somme des contrats');
    assert.ok(signe.meta.coverage.message.includes(total.toLocaleString('fr-FR')), 'total écrit dans le reçu');

    // Même feuille, autre devis : le salaire a changé depuis l'ouverture de la confirmation.
    jeu.regler(signe);
    run(`club().players = club().players.filter(p => !${JSON.stringify(contrats.map(p => p.id))}.includes(p.id)); repairSheet();`);
    jeu.call('save');
    const actuel = lire('nativeModel().selection.coverage');
    assert.deepEqual(actuel.slots, devis.slots);
    assert.notEqual(actuel.totalWeeklySalary, devis.totalWeeklySalary);
    const avantRefus = etat(), graineAvantRefus = jeu.bridge.vm.seed();
    const refuse = jeu.brut('promote_cover', accord);
    assert.equal(refuse.ok, false, 'une feuille identique ne vaut pas accord sur un nouveau salaire');
    assert.match(refuse.error, /nouveau devis/);
    assert.deepEqual(etat(), avantRefus);
    assert.equal(jeu.bridge.vm.seed(), graineAvantRefus);
  } finally {
    jeu.fermer();
  }
});
