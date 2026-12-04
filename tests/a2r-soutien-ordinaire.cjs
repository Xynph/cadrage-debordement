'use strict';
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

test('Monde : le soutien ordinaire et le prêt couvrent uniquement la perte restante', () => {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true, leanModel: true });
  try {
    creer(jeu, 17);
    const bilan = JSON.parse(jeu.bridge.vm.run(`JSON.stringify((()=>{
      const c = club(), compte = S.clubBudget.clubs[c.id];
      S.season = S.clubBudget.saison = 5;
      S.clubBudget.semaines = wageForecastWeeks();
      c.cash = 400000;
      Object.assign(compte, { type: 'mecene', enveloppe: 1000000, reserve: 2000000,
        depart: 1000000, recettes: 10000000, charges: 11500000, masse: budgetMasse(c) * 52,
        rang: 9, taille: 16, apportExceptionnel: 900000 });
      const preteur = nativeClubOwner.preteur(c.id, compte.type);
      const repere = budgetRepere();
      budgetPrevoir(budgetForces(), { ...repere, restantes: { [c.id]: 0 }, classement: { [c.id]: compte } });
      const { apportPrevu, resultatPrevu, tresoreriePrevue } = S.clubBudget.prevision;
      const detteAvant = worldClub(c.id).debt;
      budgetCloturer(false);
      return { preteur, apportPrevu, resultatPrevu, tresoreriePrevue,
        cash: c.cash, dette: worldClub(c.id).debt - detteAvant, historique: santeFiche(c.id).courbe.at(-1).resultat };
    })())`));
    assert.deepEqual(bilan, { preteur: true, apportPrevu: 42900, resultatPrevu: -942900,
      tresoreriePrevue: 1000000, cash: 1000000, dette: 0, historique: -943000 });
  } finally { jeu.fermer(); }
});

// Apport A2R de 900 000 €, perte prévue de 942 900 €, enveloppe ordinaire de 200 000 € : l'écran Finances lit le même reste
// à financer que la clôture (42 900 €, couverts par le soutien ordinaire), pas la perte entière.
test('Monde : après un apport A2R, les leviers de Finances ne réclament pas une perte déjà couverte', () => {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true, leanModel: true });
  try {
    creer(jeu, 17);
    const bilan = JSON.parse(jeu.bridge.vm.run(`JSON.stringify((()=>{
      const c = club(), compte = S.clubBudget.clubs[c.id];
      S.season = S.clubBudget.saison = 5;
      S.clubBudget.semaines = wageForecastWeeks();
      c.cash = 400000;
      Object.assign(compte, { type: 'mecene', enveloppe: 200000, reserve: 2000000,
        depart: 1000000, recettes: 10000000, charges: 11500000, masse: budgetMasse(c) * 52,
        rang: 9, taille: 16, apportExceptionnel: 900000 });
      const repere = budgetRepere();
      budgetPrevoir(budgetForces(), { ...repere, restantes: { [c.id]: 0 }, classement: { [c.id]: compte } });
      const { resultatPrevu, apportPrevu } = S.clubBudget.prevision, { etat, manque, solde } = nativeSystems.domain('clubStrategy').project().finance.levers;
      return { resultatPrevu, apportPrevu, etat, manque, solde };
    })())`));
    assert.deepEqual(bilan, { resultatPrevu: -942900, apportPrevu: 42900, etat: 'serein', manque: 0, solde: 157100 });
  } finally { jeu.fermer(); }
});
