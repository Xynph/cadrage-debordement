'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { createContext, runInContext } = require('node:vm');
const eligibility = require('../native/engine/epcr-eligibility.cjs');
const liste = require('../native/engine/liste-europe.cjs');

// La liste se valide à toutes les saisons (règles 2026/27 reconduites par le jeu) et ne vaut que pour la sienne.
for (const [saison, annee] of [[1, '2026/27'], [2, '2027/28'], [10, '2035/36']]) {
  test(`Europe · ${annee} · 42 au plus, liste enregistrée pour sa saison seulement`, () => {
    const joueurs = Array.from({ length: 50 }, (_, i) => ({ id: 'p' + i, fam: i < 12 ? i % 2 : 4 }));
    const S = { season: saison, club: 0, clubs: [{ players: joueurs }], worldMode: { europe: { champions: { pools: [[0, 1]] } } } };
    const contexte = createContext({ S, CDEpcr: eligibility, POS: [], FAMILIES: [] });
    const domaine = runInContext('(' + liste.factory.toString() + ')()', contexte);
    const valider = n => domaine.execute('epcr_validate', runInContext('JSON.parse', contexte)(JSON.stringify({ competitionId: 'champions', registeredIds: joueurs.slice(0, n).map(p => p.id) })));
    assert.throws(() => valider(43), /42 joueurs maximum/);
    assert.equal(S.listeEurope, undefined);
    valider(42);
    assert.equal(S.listeEurope.season, saison);
    assert.equal(domaine.project().ids.length, 42);
    assert.equal(domaine.validate(S), true);
    S.season += 1;
    assert.equal(domaine.project(), undefined, 'saison suivante : à refaire');
    assert.equal(domaine.validate(S), true, 'l’ancienne liste reste une sauvegarde valide');
  });
}
