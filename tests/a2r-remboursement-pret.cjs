'use strict';
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

test('Monde : en juin, l’A2R distingue le principal remboursé d’une perte', () => {
  const jeu = ouvrir({ hebdomadaire: true, rapide: true, testVm: true });
  try {
    creer(jeu, 88);
    const run = script => jeu.bridge.vm.run(script);
    assert.equal(run('budgetLigue(S.club)'), 'nationale');
    const audition = perte => JSON.parse(run(`JSON.stringify((()=>{
      const c = club(), compte = S.clubBudget.clubs[c.id];
      S.season = 5;
      Object.assign(compte, {type: 'association', enveloppe: 0, depart: 1350000,
        reserve: 1600000, recettes: 4600000, charges: 4600000 + ${perte}, rembourse: 300000});
      c.cash = compte.depart - compte.rembourse - ${perte};
      S.pretsActionnaires = {[c.id]: {restant: 600000, annuite: 300000, saison: 4, dernier: 900000}};
      worldClub(c.id).debt = 600000;
      a2rAudition('2031-06-14');
      const situation = a2rSituation(c), decision = a2rDecision(c.id);
      return {caisse: c.cash, dette: situation.dette, perte: situation.perte, trou: situation.trou,
        etiquette: santeFiche(c.id).etiquette, niveau: decision?.niveau ?? 0, refus: a2rRefusRecrue(500)};
    })())`));

    const remboursement = audition(0);
    const perte = audition(300000);
    assert.deepEqual(remboursement, {
      caisse: 1050000, dette: 0, perte: 0, trou: 0, etiquette: 'fragile', niveau: 0, refus: '',
    });
    assert.deepEqual(perte, {
      caisse: 750000, dette: 0, perte: 300000, trou: 300000, etiquette: 'fragile', niveau: 2,
      refus: 'L’A2R n’homologue pas les contrats des nouvelles recrues tant que les comptes du club ne sont pas rétablis.',
    });
  } finally {
    jeu.fermer();
  }
});
