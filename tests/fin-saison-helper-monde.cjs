'use strict';
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const { avancerCalendrier } = require('./helpers/fin-saison-monde.cjs');

// Le raccourci des suites de fin de saison passe chaque semaine par l'économie du jeu et ne réinscrit jamais une
// rencontre déjà jouée dans la semaine de départ.
test('Monde : l’avance rapide du calendrier compte les semaines du budget sans doubler un résultat', () => {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true, leanModel: true });
  const { run } = jeu.bridge.vm;
  try {
    creer(jeu, 102);
    avancerCalendrier(run, 2);
    const avant = JSON.parse(run(`JSON.stringify({ round: S.round, semaines: S.clubBudget.semaines, cash: club().cash })`));
    // Une rencontre de la semaine en cours déjà inscrite, comme après un jour de match du calendrier journalier.
    run(`{
      const f = calendrierFixtureMonde.fixtures(S)[0];
      S.history.push({ pair: [f.homeId, f.awayId], score: [10, 10], tries: [1, 1], stats: [makeStats(), makeStats()],
        weather: 'Sec', duration: 80, fixtureId: f.id, competitionId: f.competitionId, leagueId: f.competitionId,
        season: S.season, round: f.week, competitionRound: f.round, week: f.week, date: f.date, phase: f.phase,
        poolId: f.poolId ?? null, neutral: f.neutral });
    }`);
    avancerCalendrier(run, avant.round + 2);
    const apres = JSON.parse(run(`JSON.stringify({ round: S.round, semaines: S.clubBudget.semaines,
      doublons: S.history.length - new Set(S.history.map(r => r.fixtureId)).size,
      salaires: S.ledger.filter(e => e.title.endsWith('Salaires des joueurs')).length })`));
    assert.equal(apres.round, avant.round + 2);
    assert.equal(apres.doublons, 0, 'aucune rencontre inscrite deux fois');
    assert.equal(apres.semaines, avant.semaines + 2, 'deux semaines comptées au budget');
    assert.ok(apres.salaires >= 2, 'la paie de chaque semaine passe dans la caisse du club joué');
  } finally { jeu.fermer(); }
});
