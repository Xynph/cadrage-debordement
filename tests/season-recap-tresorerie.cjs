'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir } = require('./helpers/carriere-monde.cjs');
const { terminerCalendrier } = require('./helpers/calendrier-monde-synthetique.cjs');

test('Monde : le récap distingue la trésorerie à échéance et la clôture', async t => {
  const jeu = ouvrir({ testVm: true, rapide: true, mandatoryPress: false, internationalCareer: false });
  const vm = jeu.bridge.vm;
  try {
    jeu.call('new_career', { mode: 'world-champ', club: 30, start: 'premiers-clubs' });
    vm.run(`{
      const b = CDBoardCalendar.objective(S.nativeBoardCalendar, {
        id: 'goal:1:30:cash', type: 'cash', deadline: 2, target: 300000
      });
      S.nativeBoardCalendar = CDBoardCalendar.review(b, { week: 2, metrics: { cash: 0 } }).state;
    }`);
    terminerCalendrier(vm);
    vm.run(`{
      club().cash = 720000;
      S.cashHistory = [
        { saison: 1, date: '2027-06-20', cash: 650000 },
        { saison: 1, date: '2027-06-27', cash: 720000 }
      ];
    }`);
    const recap = jeu.call('snapshot').seasonRecap;
    await t.test('la courbe finit au même montant que la tuile Fin', () => {
      const { cashHistory, cashEnd } = recap.finances;
      assert.notEqual(cashEnd, 720000, 'la clôture a bien mouvementé le solde');
      assert.deepEqual(cashHistory.map(h => h.cash), [650000, 720000, cashEnd]);
      assert.equal(vm.run('S.cashHistory.length'), 2, 'les relevés enregistrés restent intacts');
    });
    await t.test('le Conseil conserve le montant jugé à la date limite', () => {
      const objectif = recap.board.objectives.find(o => o.type === 'cash');
      assert.equal(objectif.status, 'missed');
      assert.equal(recap.finances.targetMet, false);
      assert.equal(objectif.achieved, 0, 'le solde à échéance était nul');
    });
    await t.test('la sauvegarde conserve le montant jugé et une seule clôture', () => {
      const relire = () => jeu.call('import', { text: jeu.call('export').meta.exportText }).seasonRecap;
      assert.deepEqual(relire(), recap);
      vm.run(`{
        delete S.nativeBoardCalendar.objectives.find(o => o.type === 'cash').achieved;
        S.cashHistory.at(-1).cash = ${recap.finances.cashEnd};
      }`);
      const ancien = relire();
      assert.equal(ancien.board.objectives.find(o => o.type === 'cash').achieved, null);
      assert.deepEqual(ancien.finances.cashHistory.map(h => h.cash), [650000, recap.finances.cashEnd]);
    });
  } finally {
    jeu.fermer();
  }
});
