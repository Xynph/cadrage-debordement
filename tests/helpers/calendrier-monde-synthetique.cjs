'use strict';

const worldCareer = require('../../native/engine/world-career.cjs');

// Termine le calendrier du Monde avec des résultats synthétiques valides, sans jouer les matchs.
function terminerCalendrier(vm) {
  vm.run(`{
    if (S.round !== 0 || S.history.length !== 0) throw Error('Un début de carrière Monde est requis');
    CDPreseason.open(S);
    if (S.reprise) CDReprise.handover(S); // Déjà passée quand la carrière a dépassé l'ouverture.
    const monde = (${worldCareer.toString()})(CDWorldEditions.forState(S), () => true, null, CDWorldLnrCalendar);
    const joues = new Set();
    for (let semaine = 0; semaine < monde.sizing().maxRound; semaine++) {
      for (const f of S.worldMode.fixtures.filter(f => f.week === semaine)) {
        const pair = [f.homeId, f.awayId], tries = f.awayId === 0 ? [1, 3] : [3, 1];
        const stats = tries.map(n => ({...makeStats(), conversions: n, conversionAttempts: n}));
        const decision = !['league', 'pool', 'promotion'].includes(f.phase)
          ? {winner: pair[tries.indexOf(3)], decision: {method: 'score', extraTime: false, redCards: [0, 0]}}
          : {};
        if (joues.has(f.id)) throw Error('Rencontre synthétique dupliquée');
        joues.add(f.id);
        S.history.push({pair, tries, stats, score: tries.map(n => n * 7), weather: 'Sec', duration: 80,
          fixtureId: f.id, competitionId: f.competitionId, leagueId: f.competitionId, season: S.season,
          round: f.week, competitionRound: f.round, week: f.week, date: f.date, phase: f.phase,
          poolId: f.poolId ?? null, neutral: f.neutral, ...decision});
      }
      S.worldMode.week++;
      monde.planStages(S);
      monde.sync(S);
    }
    S.ending = 'Saison synthétique terminée.';
    delete S.clubMeetings; // Les rendez-vous des semaines simulées n'ont pas été joués.
  }`);
}

module.exports = { terminerCalendrier };
