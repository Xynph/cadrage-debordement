'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const options = { hebdomadaire: true, testVm: true, leanModel: true };

// Sauvegarde de main : l'apport A2R versé n'est noté que dans la décision (S.a2r.decisions[id].apport = 'verse'), ni
// apportExceptionnel ni previsionVersion dans le compte, et aucun prêt. Au chargement, Finances doit reprendre l'apport
// et ne plus réclamer la perte qu'il couvre, sans attendre le prochain calcul hebdomadaire.
test('Monde : l’apport A2R d’une sauvegarde de main est repris dans Finances au chargement', () => {
  const dataDir = fs.mkdtempSync(path.join(process.env.TEMP || os.tmpdir(), 'rl27-deta2r-'));
  let jeu = ouvrir({ ...options, dataDir });
  try {
    creer(jeu, 17);
    const avant = JSON.parse(jeu.bridge.vm.run(`JSON.stringify((()=>{
      const c = club(), compte = S.clubBudget.clubs[c.id];
      S.clubBudget.semaines = wageForecastWeeks();
      c.cash = 400000;
      Object.assign(compte, { type: 'mecene', enveloppe: 200000, reserve: 2000000,
        depart: 1000000, recettes: 10000000, charges: 12500000, masse: budgetMasse(c) * 52 });
      budgetPrevoir(budgetForces(), budgetRepere());
      // Décision écrite comme sur main : montant versé, compte inchangé.
      a2rEtat().decisions[c.id] = { niveau: 1, initial: 3, montant: 900000, etat: 'actif', apport: 'verse',
        saison: S.season, echeance: '2031-06-30' };
      delete compte.apportExceptionnel;
      delete S.clubBudget.previsionVersion;
      const { resultatPrevu, apportExceptionnel, apportPrevu } = S.clubBudget.prevision;
      return { resultatPrevu, apportPrevu, apport: apportExceptionnel ?? null };
    })())`));
    assert.equal(avant.apport, null);
    jeu.call('save');
    jeu.fermer();
    jeu = ouvrir({ ...options, dataDir });
    const apres = JSON.parse(jeu.bridge.vm.run(`JSON.stringify((()=>{
      const { resultatPrevu, apportExceptionnel, apportPrevu } = S.clubBudget.prevision;
      return { resultatPrevu, apportPrevu, apport: apportExceptionnel ?? null };
    })())`));
    assert.equal(apres.apport, 900000);
    // L’apport sort du résultat de la saison (il était compté comme une recette hors budget) et couvre la perte.
    assert.equal(apres.resultatPrevu, avant.resultatPrevu - 900000);
    assert.equal(apres.apportPrevu, 0);
  } finally {
    jeu.fermer();
    fs.rmSync(dataDir, { recursive: true, force: true });
  }
});
