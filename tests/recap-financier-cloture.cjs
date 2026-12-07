'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir } = require('./helpers/carriere-monde.cjs');
const { terminerCalendrier } = require('./helpers/calendrier-monde-synthetique.cjs');

test('Monde : le récap présente les écritures de clôture sans les comptabiliser deux fois', () => {
  const jeu = ouvrir({ testVm: true, rapide: true, mandatoryPress: false, internationalCareer: false });
  const vm = jeu.bridge.vm;
  const lire = source => JSON.parse(vm.run(`JSON.stringify(${source})`));
  try {
    jeu.call('new_career', { mode: 'world-champ', club: 30, start: 'premiers-clubs' });
    terminerCalendrier(vm);
    vm.run(`{
      const compte = S.clubBudget.clubs[S.club];
      Object.assign(compte, { type: 'mecene', enveloppe: 1000000, reserve: 2500000,
        depart: 2200000, recettes: 1000000, masse: 12000000, charges: 2500000 });
      club().cash = 700000;
      CDJiff.initialize(S);
      S.jiff.counts[S.club] = [18, 18 * 8];
    }`);

    const avant = lire('({ cash: club().cash, ledger: S.ledger, compte: S.clubBudget.clubs[S.club], jiff: S.jiff })');
    const graine = vm.seed();
    const bilan = jeu.call('snapshot').seasonRecap.finances;
    assert.deepEqual(jeu.call('snapshot').seasonRecap.finances, bilan);
    assert.deepEqual(lire('({ cash: club().cash, ledger: S.ledger, compte: S.clubBudget.clubs[S.club], jiff: S.jiff })'), avant);
    assert.equal(vm.seed(), graine);

    const avantBascule = jeu.call('export').meta.exportText;
    assert.deepEqual(jeu.call('import', { text: avantBascule }).seasonRecap.finances, bilan);
    assert.equal(jeu.call('next_season', { confirmed: true }).meta.season, 2);
    const apres = lire('({ cash: club().cash, ledger: S.ledger })');
    const ecritures = apres.ledger.filter(e => /^(Prime de classement|Amende de la ligue|Apport du propriétaire)/.test(e.title));
    assert.equal(ecritures.filter(e => /^Prime de classement/.test(e.title)).length, 1);
    assert.equal(ecritures.filter(e => /Amende de la ligue \(quota de joueurs qualifiés\)/.test(e.title)).length, 1);
    assert.equal(ecritures.filter(e => /Amende de la ligue \((?!quota de joueurs qualifiés)/.test(e.title)).length, 1);
    assert.equal(ecritures.filter(e => e.title === 'Apport du propriétaire').length, 1);
    const prolongations = apres.ledger.filter(e => e.title.startsWith('Prolongation : '));
    const primesVersees = prolongations.reduce((somme, e) => somme - e.amount, 0);
    // 04/12 : après #1497 (contre-offre plafonnée) les primes de prolongation passent de 128 000 à 133 000 ; preuve : revert local de 90725ce8e → 128 000
    assert.equal(primesVersees, 133000);
    const soldeClos = avant.cash - primesVersees + ecritures.reduce((somme, e) => somme + e.amount, 0);
    assert.equal(soldeClos, 782700);
    assert.equal(bilan.cashEnd, soldeClos, 'le solde affiché en Fin inclut les écritures de clôture');
    assert.equal(bilan.result, soldeClos - avant.compte.depart);
    assert.equal(bilan.revenue, avant.compte.recettes + ecritures.find(e => /^Prime de classement/.test(e.title)).amount);
    assert.equal(bilan.charges, avant.compte.charges - ecritures.filter(e => e.amount < 0).reduce((somme, e) => somme + e.amount, 0));

    const apresBascule = jeu.call('export').meta.exportText;
    const recharge = jeu.call('import', { text: apresBascule });
    assert.equal(recharge.seasonRecap, null);
    assert.equal(jeu.brut('next_season', { confirmed: true }).ok, false);
    assert.deepEqual(lire('({ cash: club().cash, ledger: S.ledger })'), apres, 'le rechargement et une nouvelle demande ne rejouent pas la clôture');
  } finally {
    jeu.fermer();
  }
});
