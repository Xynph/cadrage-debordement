'use strict';
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer, jouerLeMatch } = require('./helpers/carriere-monde.cjs');
const { preparerFin, reprendre } = require('./helpers/fin-de-saison-monde.cjs');

test('Pro D2 : la prévision de la dernière semaine reprend l’aide de relégation encore due', () => {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true });
  try {
    creer(jeu, 0);
    preparerFin(jeu, { dernierClub: 0 });
    const deuxiemeSaison = jeu.regler(jeu.call('next_season', { confirmed: true }));
    assert.equal(deuxiemeSaison.meta.season, 2);
    const vm = jeu.bridge.vm;
    assert.equal(vm.run('budgetLigue(S.club)'), 'accession');
    assert.equal(vm.run('S.clubBudget.clubs[S.club].aideRelegation'), 600000);
    preparerFin(jeu, { derniereSemaine: true });

    // Les résultats précédents sont posés par le harnais. Leur trésorerie comprend
    // ici les 45 acomptes de la première saison, avant le véritable dernier versement.
    const projection = JSON.parse(vm.run(`JSON.stringify((() => {
      const compte = S.clubBudget.clubs[S.club];
      const aide = compte.aideRelegation;
      S.clubBudget.semaines = compte.semainesComptees = 45;
      compte.recettes += 585000;
      club().cash += 585000;
      const forces = budgetForces(), repere = budgetRepere();
      compte.aideRelegation = 0;
      budgetPrevoir(forces, repere);
      const base = S.clubBudget.prevision.recettesPrevues;
      compte.aideRelegation = aide;
      budgetPrevoir(forces, repere);
      const prevision = S.clubBudget.prevision;
      const calcule = prevision.recettesPrevues - base;
      // Reconstitue aussi la prévision sauvegardée avant la correction.
      prevision.recettesPrevues = base + 13000;
      prevision.resultatPrevu += 13000 - calcule;
      prevision.tresoreriePrevue += 13000 - calcule;
      delete prevision.aideRelegationRestante;
      return { base, calcule };
    })())`));
    const model = reprendre(jeu);
    const repris = model.clubLife.clubStrategy.finance.budget.recettesPrevues - projection.base;
    const fin = model.next ? jouerLeMatch(jeu, model) : jeu.call('finish_round');
    assert.equal(fin.meta.phase, 'ended');
    const verse = vm.run(`S.ledger.find(e =>
      e.title.endsWith(nativeClubBudget.LIBELLE_AIDE_RELEGATION))?.amount`);
    assert.equal(verse, 15000);
    assert.deepEqual({ calcule: projection.calcule, repris }, { calcule: verse, repris: verse },
      'Finances prévoit le reliquat de 15 000 € du journal, y compris à la reprise');
  } finally { jeu.fermer(); }
});
