'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir } = require('./helpers/carriere-monde.cjs');
const { terminerCalendrier } = require('./helpers/calendrier-monde-synthetique.cjs');

// Le récap de fin de saison rejoue la bascule dans une copie de la carrière (worker.cjs, nativeArreteClub) pour annoncer
// le solde réellement clos (≈ 3 s). Sa mémoire a pour clé l'état et la graine, pas les mémos du budget que la projection
// remplit elle-même (sinon la 2e projection recalcule toujours). Compteur : chaque copie lancée clôture une fois le club géré.
test('Monde : le bilan de clôture du récap est mémorisé par état et graine, et recalculé dès que la bascule change', () => {
  // Le test modifie S par vm.run entre deux snapshots : sans cache de lecture des projections.
  const jeu = ouvrir({ testVm: true, rapide: true, mandatoryPress: false, internationalCareer: false, cacheProjections: false });
  const vm = jeu.bridge.vm;
  try {
    jeu.call('new_career', { mode: 'world-champ', club: 30, start: 'premiers-clubs' });
    terminerCalendrier(vm);
    vm.run(`{
      Object.assign(S.clubBudget.clubs[S.club], { type: 'association', enveloppe: 0,
        reserve: 2500000, depart: 2200000, recettes: 1000000, masse: 12000000, charges: 2500000 });
      club().cash = 700000;
      S.manager.delegation.contracts = true;
    }`);
    const budget = vm.ctx.nativeClubBudget;
    let copies = 0;
    vm.ctx.nativeClubBudget = { ...budget, cloture(params) { if (params.joue) copies++; return budget.cloture(params); } };
    const recap = () => jeu.call('snapshot').seasonRecap.finances;
    const graine = vm.seed();
    // Recalcul à froid : la mémoire ne garde qu'un bilan ; un calcul sous une autre graine l'en chasse.
    const aFroid = () => { vm.setSeed(graine + 1); vm.run('nativeArreteClub(S)'); vm.setSeed(graine); const n = copies; const r = recap(); assert.equal(copies, n + 1); return r; };

    const memos = vm.etat().memos;
    const premier = recap();
    assert.notEqual(vm.etat().memos, memos, 'la projection remplit elle-même des mémos du budget');
    const n1 = copies;
    assert.ok(n1 >= 1);
    assert.deepEqual(recap(), premier);
    assert.equal(copies, n1, '2e projection identique : bilan servi par la mémoire malgré les mémos remplis');
    assert.equal(n1, 1, 'une seule copie pour la 1re projection');
    assert.equal(vm.seed(), graine);
    assert.deepEqual(aFroid(), premier, 'mémoire = recalcul à froid');

    // Autre graine : la bascule tirerait d'autres hasards, aucun bilan mémorisé n'est servi.
    vm.setSeed(graine + 7);
    let n = copies;
    recap();
    assert.equal(copies, n + 1, 'graine changée : bilan recalculé');
    vm.setSeed(graine);
    n = copies;
    assert.deepEqual(recap(), premier);
    assert.equal(copies, n + 1, 'retour à la graine : recalculé, la mémoire ne garde que le dernier bilan');

    // Caisse changée : la bascule change, le bilan suit et égale un recalcul à froid.
    vm.run('club().cash += 250000');
    n = copies;
    const caisse = recap();
    assert.equal(copies, n + 1, 'caisse changée : bilan recalculé');
    assert.notEqual(caisse.cashEnd, premier.cashEnd);
    assert.deepEqual(recap(), caisse);
    assert.equal(copies, n + 1);
    assert.deepEqual(aFroid(), caisse);

    // Prolongation signée par le manager : la bascule change, le bilan suit et égale un recalcul à froid.
    const pro = jeu.call('snapshot').squad.find(p => p.renewal?.available && p.renewal.fee > 0);
    assert.ok(pro, 'un joueur à prolonger');
    const r = jeu.brut('extend_contract', { playerId: pro.id, salary: Math.min(100000, Math.ceil(pro.renewal.salary * 1.4 / 100) * 100), years: pro.renewal.minYears, confirmed: true });
    assert.equal(r.ok, true, r.error);
    n = copies;
    const prolonge = recap();
    assert.equal(copies, n + 1, 'prolongation : bilan recalculé');
    assert.notDeepEqual(prolonge, caisse);
    assert.deepEqual(recap(), prolonge);
    assert.equal(copies, n + 1);
    assert.deepEqual(aFroid(), prolonge);
  } finally { jeu.fermer(); }
});
