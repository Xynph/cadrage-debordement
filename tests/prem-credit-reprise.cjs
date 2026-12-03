'use strict';
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const { preparerFin, reprendre } = require('./helpers/fin-de-saison-monde.cjs');

test('Premiership : les comptes ouverts d’une ancienne carrière gardent le crédit du joueur de 23 ans', () => {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true });
  try {
    creer(jeu, 30);
    preparerFin(jeu);
    const vm = jeu.bridge.vm;
    const temoins = JSON.parse(vm.run(`JSON.stringify([S.club, 31].map(id => {
      const c = S.clubs[id], compte = S.clubBudget.clubs[id];
      const jeune = academyPlayer(id, 0, S.season, 9999);
      Object.assign(jeune, { age: 23, academy: false, salary: 1200, contractEnd: S.season + 2 });
      const cible = 146154;
      const formes = c.players.filter(p => p.id.startsWith('youth-' + id + '-'));
      const autres = c.players.filter(p => !formes.includes(p));
      formes.forEach(p => { p.salary = 1000; });
      const salaire = Math.floor((cible - formes.length * 1000 - jeune.salary) / autres.length);
      autres.forEach(p => { p.salary = salaire; });
      autres[0].salary += cible - budgetMasse(c) - jeune.salary;
      c.players.push(jeune);
      c.cash = compte.depart = 20000000;
      Object.assign(compte, { masse: cible * 52, clos: false });
      delete compte.creditAcademie;
      const prime = nativeClubBudget.primeClassement(compte.division, compte.rang, compte.taille);
      const resultat = Math.round((prime + (compte.rembourse || 0)) / 1000);
      return { id, joueur: jeune.id, division: compte.division, masse: compte.masse, resultat,
        credit: nativeClubBudget.creditAcademie(compte.division, c.players, id) };
    }))`));
    for (const t of temoins) {
      assert.equal(t.division, 'prem');
      assert.equal(t.masse, 7600008);
      assert.equal(t.credit, 115000);
    }

    // Ancienne prévision mémorisée, avant le crédit de formation.
    vm.run(`nativeAttributeStore.complete(S);
    S.clubBudget.semaines = wageForecastWeeks();
    Object.assign(S.clubBudget.prevision, {
      masseSalariale: 7600008, plafondSalarial: 7500000, margePlafond: -100008, amendePrevue: 50000
    });`);
    const budget = reprendre(jeu).clubLife.clubStrategy.finance.budget;
    assert.equal(vm.run('S.clubBudget.clubs[S.club].creditAcademie === undefined'), true,
      'la reprise distingue bien un compte ancien dont la masse est déjà comptée');

    const nouvelle = jeu.call('next_season', { confirmed: true });
    assert.equal(nouvelle.meta.season, 2);
    assert.equal(vm.run(`player(${JSON.stringify(temoins[0].joueur)}).age`), 24);
    const amendes = JSON.parse(vm.run(`JSON.stringify(S.ledger
      .filter(e => e.title === 'Amende de la ligue (dépassement du plafond salarial)')
      .map(e => e.amount))`));
    const resultats = JSON.parse(vm.run(`JSON.stringify([30,31].map(id => S.clubFinances.clubs[id]
      .find(([saison]) => saison === 1)?.[1]))`));
    // Le club joué paie les prolongations avant la clôture, contrairement aux clubs gérés.
    const primes = vm.run("S.ledger.filter(e => e.title.startsWith('Prolongation : ')).reduce((total, e) => total + e.amount, 0)");
    resultats[0] -= Math.round(primes / 1000);
    assert.deepEqual({
      prevision: [budget.plafondSalarial, budget.amendePrevue], amendes, resultats,
    }, {
      prevision: [7615000, 0], amendes: [], resultats: temoins.map(t => t.resultat),
    });
  } finally { jeu.fermer(); }
});
