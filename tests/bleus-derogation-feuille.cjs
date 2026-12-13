'use strict';

const assert = require('node:assert/strict');
const test = require('node:test');
const { ouvrir } = require('./helpers/carriere-monde.cjs');
const competitions = require('../native/engine/international-competitions.cjs');
const callups = require('../native/engine/international-callups.cjs');
const { createInternationalCareer } = require('../native/engine/international-career.cjs');

test('la dérogation des Bleus reste proposée sur la feuille manuelle', () => {
  const jeu = ouvrir({ seed: 13, testVm: true, rapide: true });
  try {
    jeu.call('new_career', { mode: 'world-champ', club: 0, nationalRole: 'dual', nation: 'FRA' });
    const players = JSON.parse(jeu.bridge.vm.run(`JSON.stringify(nativeInternationalRoster()
      .filter(p => nativeFacts.eligible(p.id, "FRA")))`));
    const facts = { players: Object.fromEntries(players.map(p => [p.id, { eligibilityNations: ['FRA'] }])) };
    const career = createInternationalCareer(competitions, callups, facts);
    const initial = career.initial('2026-08-17', 13);
    const date = '2027-10-02';
    const avantRepos = players.map(p => ({ ...p, listeElite: false }));
    const { state } = career.advance(initial, { from: initial.date, to: date, players: avantRepos });
    const { currentFixture, sheet } = career.project(state, { players: avantRepos, managedNation: 'FRA' });
    const talonneur = sheet.lineup[1];
    assert.equal(currentFixture.id, 'rugby-world-cup-2027-pool-e-1');
    assert.ok(players.some(p => p.id === talonneur && !p.injury));
    assert.ok(state.appearances.filter(row => row.nation === 'FRA').slice(-11)
      .filter(row => row.playedIds.includes(talonneur)).length >= 9);
    const listeElite = players.map(p => ({ ...p, listeElite: p.id === talonneur }));
    const vue = career.project(state, { players: listeElite, managedNation: 'FRA' });
    const camp = vue.callups.find(row => row.nation === 'FRA' && row.competitionId === currentFixture.competitionId);
    assert.ok(camp.playerIds.includes(talonneur));
    assert.ok(![...vue.sheet.lineup, ...vue.sheet.reserves].includes(talonneur), 'repos automatique');
    const match = career.play(state, {
      date, fixtureId: currentFixture.id, managedNation: 'FRA', players: listeElite, lineup: [null, talonneur],
    });
    const joue = match.state.appearances.find(row => row.fixtureId === currentFixture.id && row.nation === 'FRA');
    assert.equal(joue.playedIds[1], talonneur, 'dérogation manuelle valide au coup d’envoi');

    assert.ok(vue.choicesBySlot.lineup[1].includes(talonneur), 'le talonneur doit figurer dans le menu du XV');
    assert.ok(vue.choicesBySlot.reserves[0].includes(talonneur), 'le talonneur doit figurer dans le menu du banc');
    assert.ok(vue.squad.some(p => p.id === talonneur), 'la feuille doit disposer du nom et du poste');
    const blesses = listeElite.map(p => p.id === talonneur ? { ...p, injury: 1 } : p);
    const vueBlesses = career.project(state, { players: blesses, managedNation: 'FRA' });
    assert.ok(!vueBlesses.choicesBySlot.lineup[1].includes(talonneur), 'un blessé reste absent des choix');
  } finally {
    jeu.fermer();
  }
});
