'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir } = require('./helpers/carriere-monde.cjs');
const { terminerCalendrier } = require('./helpers/calendrier-monde-synthetique.cjs');

// Bilan de clôture du récap (worker.cjs, nativeArreteClub) : la copie de la bascule suit les règles financières en
// vigueur (nativeReglesDettesJournal, posées par le rejeu d'un journal). Sa mémoire ne sert donc un bilan que sous les
// mêmes règles : état, graine et règles forment la clé. Compteur : chaque copie lancée clôture une fois le club géré.
test('Monde : le bilan de clôture mémorisé n’est pas servi sous d’autres règles financières', () => {
  const jeu = ouvrir({ testVm: true, rapide: true, mandatoryPress: false, internationalCareer: false, cacheProjections: false });
  const vm = jeu.bridge.vm;
  try {
    jeu.call('new_career', { mode: 'world-champ', club: 30, start: 'premiers-clubs' });
    terminerCalendrier(vm);
    const budget = vm.ctx.nativeClubBudget;
    let copies = 0;
    vm.ctx.nativeClubBudget = { ...budget, cloture(params) { if (params.joue) copies++; return budget.cloture(params); } };
    const arrete = () => JSON.parse(vm.run('JSON.stringify(nativeArreteClub(S))'));
    const regles = vm.ctx.nativeReglesDettesJournal;
    assert.ok(Number.isInteger(regles) && regles > 0, 'règles du jeu actuel');

    const actuel = arrete();
    assert.equal(copies, 1);
    assert.deepEqual(arrete(), actuel);
    assert.equal(copies, 1, 'mêmes état, graine et règles : bilan mémorisé');

    // Règles de la base (journal rejoué) : même état, même graine, mais la bascule suit d'autres règles.
    vm.ctx.nativeReglesDettesJournal = 0;
    const base = arrete();
    assert.equal(copies, 2, 'règles changées : bilan recalculé, pas celui des règles actuelles');
    assert.deepEqual(arrete(), base);
    assert.equal(copies, 2);

    vm.ctx.nativeReglesDettesJournal = regles;
    assert.deepEqual(arrete(), actuel, 'retour aux règles actuelles : même bilan qu’avant');
    assert.equal(copies, 3, 'la mémoire ne garde que le dernier bilan');
  } finally { jeu.fermer(); }
});
