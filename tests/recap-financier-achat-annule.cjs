'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir } = require('./helpers/carriere-monde.cjs');
const { terminerCalendrier } = require('./helpers/calendrier-monde-synthetique.cjs');

for (const avecApport of [false, true]) {
  test('Monde : indemnité rendue avant clôture, ' + (avecApport ? 'avec' : 'sans') + ' apport', () => {
    const jeu = ouvrir({ testVm: true, rapide: true, mandatoryPress: false, internationalCareer: false });
    const vm = jeu.bridge.vm;
    try {
      jeu.call('new_career', { mode: 'world-champ', club: 30, start: 'premiers-clubs' });
      terminerCalendrier(vm);
      vm.run(`{
        const compte = S.clubBudget.clubs[S.club], vendeur = S.clubs[1];
        Object.assign(compte, { type: '${avecApport ? 'mecene' : 'association'}',
          enveloppe: ${avecApport ? 100000 : 0}, reserve: 2500000, depart: 2200000,
          recettes: 1000000, charges: 2500000, masse: 12000000 });
        club().cash = 850000;
        ledgerEntry('Indemnité de transfert : Joueur parti', -150000);
        vendeur.cash += 150000;
        venteNouvelAccord({ sens: 'achat', playerId: 'absent-test', joueur: 'Joueur parti',
          seller: vendeur.id, vendeur: vendeur.name, fee: 150000, salary: 3000,
          saison: S.season, date: '2027-07-01', bascule: true, paye: true });
        CDJiff.initialize(S);
        S.jiff.counts[S.club] = [18, 18 * 8];
      }`);
      const avant = vm.run('club().cash'), graine = vm.seed();
      const bilan = jeu.call('snapshot').seasonRecap.finances;
      assert.equal(vm.run('club().cash'), avant);
      assert.equal(vm.seed(), graine);
      assert.equal(jeu.call('next_season', { confirmed: true }).meta.season, 2);
      const cloture = JSON.parse(vm.run(`JSON.stringify(S.ledger.slice(0,
        S.ledger.findIndex(e => e.title === 'Indemnité de transfert : Joueur parti')).reverse())`));
      const remboursement = cloture.findIndex(e => e.title === 'Indemnité rendue : Joueur parti');
      const prime = cloture.findIndex(e => e.title.startsWith('Prime de classement'));
      assert.ok(remboursement >= 0 && remboursement < prime);
      assert.equal(cloture[remboursement].amount, 150000);
      const apport = cloture.findIndex(e => e.title === 'Apport du propriétaire');
      assert.equal(apport > prime, avecApport);
      const derniere = Math.max(apport, prime, cloture.findLastIndex(e => e.title.startsWith('Amende de la ligue')));
      const soldeClos = cloture.slice(0, derniere + 1).reduce((cash, e) => cash + e.amount, avant);
      assert.equal(bilan.cashEnd, soldeClos, 'solde de clôture après ' + JSON.stringify(cloture.slice(0, derniere + 1)));
      assert.equal(bilan.result, soldeClos - bilan.cashStart);
    } finally { jeu.fermer(); }
  });
}
