'use strict';

const assert = require('node:assert/strict');
const { createHash } = require('node:crypto');
const { test } = require('node:test');
const { ouvrir } = require('./helpers/carriere-monde.cjs');
const competitions = require('../native/engine/international-competitions.cjs');
const callups = require('../native/engine/international-callups.cjs');
const { createInternationalCareer } = require('../native/engine/international-career.cjs');

test('Monde : le moteur prépare les choix manuels uniquement pour la feuille affichée', t => {
  const seed = 13;
  const jeu = ouvrir({ seed, testVm: true, rapide: true });
  try {
    jeu.call('new_career', { mode: 'world-champ', club: 0, nationalRole: 'dual', nation: 'FRA' });
    assert.equal(jeu.bridge.vm.run('CDWorldCareer.edition(S).mode'), 'world-champ');

    // Observe les parcours des listes sans changer les identifiants ni l’ordre des convoqués.
    const parcours = [];
    const convocations = {
      ...callups,
      selectCallups(options) {
        const ids = callups.selectCallups(options);
        Object.defineProperty(ids, Symbol.iterator, {
          value() {
            parcours.push(options.nation);
            return Array.prototype[Symbol.iterator].call(this);
          },
        });
        return ids;
      },
    };
    const tirages = [];
    const moteur = createInternationalCareer({
      ...competitions,
      simulateResult(edition, fixtureId, options) {
        const resultat = competitions.simulateResult(edition, fixtureId, options);
        tirages.push({ fixtureId, options, resultat });
        return resultat;
      },
    }, convocations);

    const coupe = moteur.initial('2027-10-25', seed);
    const fin = moteur.advance(coupe, { from: coupe.date, to: '2027-11-15' }).state;
    assert.ok(fin.appearances.some(row => row.fixtureId === 'rugby-world-cup-2027-final'));
    const parcoursSimulation = parcours.splice(0);

    const depart = moteur.initial('2027-02-06', seed);
    const vue = moteur.project(depart, { managedNation: 'FRA' });
    assert.deepEqual(parcours.splice(0), ['FRA'], 'seule la projection de la feuille parcourt les convoqués');
    assert.equal(vue.sheet.complete, true);
    const talonneur = vue.choicesBySlot.lineup[1].at(-1);
    assert.ok(talonneur && vue.squad.some(player => player.id === talonneur));
    const joue = moteur.play(depart, {
      date: depart.date, fixtureId: vue.currentFixture.id, managedNation: 'FRA', lineup: [null, talonneur],
    }).state;
    assert.equal(joue.appearances.find(row => row.nation === 'FRA').playedIds[1], talonneur);

    const empreinte = createHash('sha256').update(JSON.stringify([tirages, fin.results, fin.appearances, joue])).digest('hex');
    t.diagnostic('Empreinte des tirages, scores et feuilles : ' + empreinte);
    assert.equal(empreinte, '8c2bd1c8f7e073195e234a6752dd32f2ef6eb7b2516e058a0b588a55b6c6a7be',
      'les tirages, scores et feuilles sont identiques au rejeu avant correction');
    assert.deepEqual(parcoursSimulation, [], 'la simulation des autres sélections parcourt les convoqués pour un menu inutilisé');
    assert.deepEqual(parcours, [], 'le coup d’envoi du manager parcourt les convoqués pour un menu inutilisé');
  } finally {
    jeu.fermer();
  }
});
