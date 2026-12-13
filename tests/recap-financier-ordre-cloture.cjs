'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir } = require('./helpers/carriere-monde.cjs');
const { terminerCalendrier } = require('./helpers/calendrier-monde-synthetique.cjs');

test('Monde : le récap suit la décision de prolonger et la caisse réellement transmise à la nouvelle saison', () => {
  // Le test modifie S par vm.run entre deux snapshots : sans cache de lecture, il tient aussi avec CD_MEMO_DOMAINES=0.
  const jeu = ouvrir({ testVm: true, rapide: true, mandatoryPress: false, internationalCareer: false, cacheProjections: false });
  const vm = jeu.bridge.vm;
  try {
    jeu.call('new_career', { mode: 'world-champ', club: 30, start: 'premiers-clubs' });
    terminerCalendrier(vm);
    vm.run(`{
      Object.assign(S.clubBudget.clubs[S.club], { type: 'association', enveloppe: 0,
        reserve: 2500000, depart: 2200000, recettes: 1000000, masse: 12000000, charges: 2500000 });
      club().cash = 700000;
      CDJiff.initialize(S);
      S.jiff.counts[S.club] = [18, 18 * 8];
      S.manager.delegation.contracts = false;
    }`);
    const sansProlongations = jeu.call('snapshot').seasonRecap.finances;
    vm.run('S.manager.delegation.contracts = true');
    const etat = vm.run('JSON.stringify(S)'), graine = vm.seed();
    const avecProlongations = jeu.call('snapshot').seasonRecap.finances;
    assert.ok(vm.run('JSON.stringify(S)') === etat, 'consulter le récap préserve toute la carrière');
    assert.equal(vm.seed(), graine);

    // worldNewSeason ouvre l'exercice suivant, juste après la dernière écriture de clôture.
    vm.run(`let caisseAlaCloture, primesVersees;
      const ouverture = worldNewSeason;
      worldNewSeason = function() {
        caisseAlaCloture = club().cash;
        primesVersees = S.ledger.filter(e => e.title.startsWith('Prolongation : ')).reduce((n,e) => n - e.amount, 0);
        return ouverture.apply(this, arguments);
      };`);
    assert.equal(jeu.call('next_season', { confirmed: true }).meta.season, 2);
    const clos = vm.run('caisseAlaCloture'), primes = vm.run('primesVersees');
    assert.ok(primes > 0);
    assert.equal(sansProlongations.cashEnd, clos + primes);
    assert.equal(avecProlongations.cashEnd, clos, 'le solde annoncé inclut les prolongations décidées à la bascule');
    assert.equal(avecProlongations.result, clos - avecProlongations.cashStart);
  } finally { jeu.fermer(); }
});
