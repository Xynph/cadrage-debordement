'use strict';
// Joueurs de complément des sélections (décision de Léo du 07/12/2026) : un prénom et un nom inventés de leur pays, plus
// « Renfort CHI 07 ». Nom d'affichage seul, tiré de l'identifiant : rien d'enregistré ni de tiré en plus, la carrière
// internationale est identique avec et sans noms.
const { test } = require('node:test');
const assert = require('node:assert/strict');
const competitions = require('../native/engine/international-competitions.cjs');
const callups = require('../native/engine/international-callups.cjs');
const { createInternationalCareer } = require('../native/engine/international-career.cjs');
const noms = require('../native/engine/noms-nationalite.cjs')();

const nations = Object.keys(competitions.TEAM_NAMES);
const ids = nation => callups.nationalReservePool(nation).map(row => row.id);
const listes = nation => nation === competitions.LIONS ? ['ENG', 'IRE', 'SCO', 'WAL'] : [nation];
const deLaNation = (nom, nation) => listes(nation).some(n => noms.groupes(n).some(([, prenoms, familles]) =>
  prenoms.some(p => nom.startsWith(p + ' ') && familles.includes(nom.slice(p.length + 1)))));

test('Chaque sélection : 33 prénoms et noms de son pays, tous différents, toujours les mêmes', () => {
  for (const nation of nations) {
    const donnes = noms.renforts(nation, ids(nation));
    assert.equal(new Set(donnes).size, 33, nation + ' : aucun doublon');
    assert.deepEqual(donnes.filter(nom => !nom || !deLaNation(nom, nation)), [], nation);
    assert.deepEqual(noms.renforts(nation, ids(nation)), donnes, nation + ' : stable');
  }
});

test('Carrière internationale : seuls les noms affichés changent ; un joueur de club homonyme ne crée pas de doublon', () => {
  const nommer = (nation, liste, homonymes) => noms.renforts(nation, liste, homonymes);
  const jouer = (game, players) => {
    const depart = game.initial('2026-12-01', 42);
    const state = game.advance(depart, { from: depart.date, to: '2027-02-06', players, managedNation: 'ITA' }).state;
    const vue = game.project(state, { date: state.date, players, managedNation: 'ITA' });
    const joue = game.play(state, { date: state.date, fixtureId: vue.currentFixture.id, managedNation: 'ITA', players });
    return { state, vue, joue };
  };
  const avant = jouer(createInternationalCareer(competitions, callups), []);
  const apres = jouer(createInternationalCareer(competitions, callups, {}, nommer), []);
  assert.deepEqual(apres.state, avant.state);
  assert.deepEqual(apres.joue, avant.joue);
  assert.deepEqual(apres.vue.sheet, avant.vue.sheet);
  assert.ok(avant.vue.squad.every(p => p.name.startsWith('Renfort ITA ')));
  assert.ok(apres.vue.squad.length >= 23 && apres.vue.squad.every(p => deLaNation(p.name, 'ITA')));
  assert.deepEqual(apres.vue.squad.map(({ name, ...reste }) => reste), avant.vue.squad.map(({ name, ...reste }) => reste));

  const pris = apres.vue.squad[0];
  const homonyme = { id: 'lnr:homonyme', name: pris.name.toUpperCase(), pos: 'Ailier', fam: 6, rating: 99, age: 25 };
  const facts = { players: { 'lnr:homonyme': { seniorNation: 'ITA' } } };
  const vue = jouer(createInternationalCareer(competitions, callups, facts, nommer), [homonyme]).vue;
  const portes = vue.squad.map(p => p.name.toLowerCase());
  assert.equal(new Set(portes).size, portes.length, 'aucun doublon dans la sélection');
  assert.notEqual(vue.squad.find(p => p.id === pris.id)?.name, pris.name);
});

test('Vrai moteur : mêmes noms inventés sur la feuille et les convocations, rien d’enregistré', () => {
  const M = require('./helpers/carriere-monde.cjs');
  const { jusqua, lire } = require('./helpers/feuille-selection-commun.cjs');
  // Sélectionneur du Chili : petite nation, groupe complété par le vivier.
  const jeu = M.ouvrir({ testVm: true }), nation = 'CHI';
  try {
    const depart = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, nationalRole: 'nation', nation }));
    const model = jusqua(jeu, depart, m => !!m.international.choicesBySlot, 'rassemblement');
    const renforts = model.international.squad.filter(p => p.nationalReserve);
    assert.ok(renforts.length > 0, 'des joueurs de complément dans le groupe de ' + nation);
    assert.deepEqual(renforts.filter(p => !deLaNation(p.name, nation)).map(p => p.name), []);
    const attendus = new Map(ids(nation).map((id, i) => [id, noms.renforts(nation, ids(nation))[i]]));
    const convoques = model.international.callups.filter(c => c.nation === nation).flatMap(c => c.players).filter(p => p.id.startsWith('national-'));
    for (const p of [...renforts, ...convoques]) assert.equal(p.name, attendus.get(p.id), p.id);
    assert.ok(!JSON.stringify(model).includes('Renfort ' + nation), 'plus de « Renfort » dans le modèle');
    const enregistre = JSON.stringify(lire(jeu, 'S.national'));
    assert.deepEqual(renforts.filter(p => enregistre.includes(p.name)), [], 'aucun nom du vivier enregistré');
  } finally { jeu.fermer(); }
});
