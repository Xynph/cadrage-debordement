'use strict';

const createWorldCareer = require('../../native/engine/world-career.cjs');

// Résultats fixés pour atteindre juin rapidement. Le Monde établit lui-même
// classements, phases finales, barrages, mouvements, archives et calendrier.
// Chaque semaine passe par l'économie du jeu (finances du club joué et des clubs gérés, A2R), comme finishWeek ;
// une rencontre déjà inscrite (semaine de départ entamée) n'est jamais réinscrite.
function avancerCalendrier(run, semaine) {
  run(`
    var calendrierFixtureMonde;
    calendrierFixtureMonde ??= (${createWorldCareer.toString()})(
      CDWorldCareer.edition(S), CDWorldCareer.active, CDWorldInitialContracts,
      CDWorldLnrCalendar, CDWorldSeniorCalibration, CDWorldPlayerCorrections,
    );
    {
      const { fixtures, planStages, sync } = calendrierFixtureMonde;
      if (S.round < ${JSON.stringify(semaine)} && CDPreseason.pending(S)) CDPreseason.open(S);
      while (S.round < ${JSON.stringify(semaine)} && S.phase !== 'ended') {
        const resultatsSemaine = [], rencontreClub = calendrierFixtureMonde.userFixture(S);
        for (const f of fixtures(S)) {
          if (S.history.some(r => r.fixtureId === f.id)) continue;
          const stats = [3, 1].map((essais, i) => ({
            ...makeStats(), conversionAttempts: essais, conversions: 2 - i,
          }));
          const r = {
            pair: [f.homeId, f.awayId], score: [19, 7], tries: [3, 1], stats,
            weather: 'Sec', duration: 80, fixtureId: f.id,
            competitionId: f.competitionId, leagueId: f.competitionId, season: S.season,
            round: f.week, competitionRound: f.round, week: f.week, date: f.date,
            phase: f.phase, poolId: f.poolId ?? null, neutral: f.neutral,
          };
          if (!['league', 'pool', 'promotion'].includes(f.phase)) {
            r.winner = f.homeId;
            r.decision = { method: 'score', extraTime: false, redCards: [0, 0] };
          }
          S.history.push(r);
          resultatsSemaine.push(r);
        }
        const propre = resultatsSemaine.find(r => r.pair.includes(S.club));
        financeWeek(rencontreClub && !rencontreClub.neutral ? [rencontreClub.homeId, rencontreClub.awayId] : null,
          CDFranceCareer.recordOwnOutcome(propre));
        worldWeeklyEconomy(resultatsSemaine);
        S.worldMode.week++;
        if (S.worldMode.day !== undefined) S.worldMode.day = 0;
        planStages(S);
        S.round = S.worldMode.week;
      }
      sync(S);
      const ordre = new Map(S.worldMode.fixtures.map((f, index) => [f.id, index]));
      S.history.sort((a, b) => ordre.get(a.fixtureId) - ordre.get(b.fixtureId));
      if (S.phase === 'ended') {
        S.worldManagement.champion = S.worldMode.leagues.elite.champion;
        S.ending = S.clubs[S.worldManagement.champion].name + ' remporte le championnat.';
      }
    }
  `);
}

module.exports = { avancerCalendrier };
