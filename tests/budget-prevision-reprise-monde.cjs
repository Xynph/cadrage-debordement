'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const options = { hebdomadaire: true, testVm: true, leanModel: true };
const prevision = jeu => jeu.call('snapshot').clubLife.clubStrategy.finance.budget;

test('Monde : en fin de calendrier, seuls les 46 prélèvements réels passent en prévision', () => {
  const jeu = ouvrir(options);
  try {
    creer(jeu, 15);
    jeu.bridge.vm.run(`
      const compteFin = S.clubBudget.clubs[S.club];
      S.clubBudget.semaines = wageForecastWeeks();
      compteFin.remboursement = 102000;
      compteFin.rembourse = 101200;
      pretsEtat()[S.club] = { restant: 800, annuite: 102000, saison: 1, dernier: 102000 };
      worldClub(S.club).debt = 800;
      budgetPrevoir(budgetForces(), budgetRepere());
    `);
    assert.equal(prevision(jeu).remboursementPret, 101200);
  } finally { jeu.fermer(); }
});

test('Monde : Finances recalcule une ancienne prévision au chargement du profil', () => {
  const dataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-prevision-reprise-'));
  let jeu = ouvrir({ ...options, dataDir });
  try {
    creer(jeu, 15);
    jeu.bridge.vm.run(`
      const compteRepris = S.clubBudget.clubs[S.club];
      S.clubBudget.semaines = wageForecastWeeks();
      compteRepris.remboursement = 102000;
      compteRepris.rembourse = 101200;
      S.clubBudget.prevision.remboursementPret = 102000;
      delete S.clubBudget.previsionVersion;
    `);
    jeu.call('save');
    jeu.fermer();
    jeu = ouvrir({ ...options, dataDir });
    assert.equal(prevision(jeu).remboursementPret, 101200);
  } finally {
    jeu.fermer();
    fs.rmSync(dataDir, { recursive: true, force: true });
  }
});

test('Monde : le versement A2R est immédiatement pris en compte dans Finances', () => {
  const jeu = ouvrir(options);
  try {
    creer(jeu, 15);
    const bilan = JSON.parse(jeu.bridge.vm.run(`JSON.stringify((()=>{
      const c = club(), compte = S.clubBudget.clubs[c.id];
      S.season = S.clubBudget.saison = 5;
      S.clubBudget.semaines = wageForecastWeeks();
      c.cash = -500000;
      Object.assign(compte, { type: 'mecene', enveloppe: 1000000, reserve: 1000000,
        depart: 1000000, recettes: 10000000, charges: 11500000, masse: budgetMasse(c) * 52 });
      a2rEtat().decisions[c.id] = { niveau: 3, initial: 3, montant: 900000, etat: 'actif',
        saison: 5, echeance: '2031-06-30' };
      budgetPrevoir(budgetForces(), budgetRepere());
      const r = a2rAction('apport');
      return { accepte: r.ok, cash: c.cash, prevision: budgetFinance(0, 0, 0).budget.tresorerie };
    })())`));
    assert.deepEqual(bilan, { accepte: true, cash: 400000, prevision: 400000 });
  } finally { jeu.fermer(); }
});
