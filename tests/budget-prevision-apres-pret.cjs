'use strict';
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

test('Monde S5 : à zéro semaine, Finances prévoit le soutien sur la caisse après le prêt', () => {
  const jeu = ouvrir({ seed: 4242, hebdomadaire: true, testVm: true, leanModel: true });
  try {
    creer(jeu, 15);
    const bilan = JSON.parse(jeu.bridge.vm.run(`JSON.stringify((()=>{
      const c = club(), compte = S.clubBudget.clubs[c.id];
      S.season = S.clubBudget.saison = 5;
      S.clubBudget.semaines = wageForecastWeeks();
      c.cash = 142900;
      Object.assign(compte, { type: 'entreprise', enveloppe: 500000, reserve: 1000000, depart: 1200000,
        recettes: 10000000, charges: 10757100, masse: budgetMasse(c) * 52, rang: 9, taille: 16,
        remboursement: 300000, rembourse: 300000 });
      const repere = budgetRepere();
      budgetPrevoir(budgetForces(), { ...repere, restantes: { [c.id]: 0 }, classement: { [c.id]: compte } });
      const { apportPrevu, tresoreriePrevue, resultatPrevu } = budgetFinance(0, 0, 0).budget;
      const r = nativeClubBudget.cloture({ division: compte.division, compte, tresorerie: c.cash, rang: compte.rang, taille: compte.taille });
      budgetCloturer(false);
      return { division: compte.division, apportPrevu, tresoreriePrevue, resultatPrevu,
        apport: r.apport, tresorerie: c.cash, resultat: r.resultat };
    })())`));
    assert.equal(bilan.division, 'accession');
    assert.equal(bilan.resultat, -200000);
    assert.equal(bilan.resultatPrevu, bilan.resultat);
    assert.deepEqual([bilan.apport, bilan.tresorerie], [200000, 900000]);
    assert.deepEqual([bilan.apportPrevu, bilan.tresoreriePrevue], [bilan.apport, bilan.tresorerie]);
  } finally { jeu.fermer(); }
});
