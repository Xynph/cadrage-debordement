'use strict';

const worldCareer = require('../../native/engine/world-career.cjs');

function cloreSaison(run, { victoireClub = false } = {}) {
  // Saisir des scores déterministes. Le moteur produit les phases finales et les mouvements de clubs.
  run(`(() => {
    CDPreseason.open(S);
    const monde = (${worldCareer})(CDWorldCareer.edition(S), CDWorldCareer.active,
      CDWorldInitialContracts, CDWorldLnrCalendar, CDWorldSeniorCalibration, CDWorldPlayerCorrections);
    const { entry } = monde.multiplex(S);
    while (S.round < S.schedule.length) {
      for (const f of CDWorldCareer.fixtures(S)) {
        const vainqueur = ${victoireClub} && f.awayId === S.club ? 1 : 0;
        const pair = [f.homeId, f.awayId];
        const score = [0, 0];
        const stats = [makeStats(), makeStats()];
        score[vainqueur] = 3;
        Object.assign(stats[vainqueur], { goals: 1, goalAttempts: 1 });
        const resultat = { pair, score, tries: [0, 0], stats, weather: 'Sec', duration: 80 };
        if (!['league', 'pool', 'promotion'].includes(f.phase)) {
          resultat.winner = pair[vainqueur];
          resultat.decision = { method: 'score', extraTime: false, redCards: [0, 0] };
        }
        S.history.push(entry(f, resultat));
      }
      S.worldMode.week++;
      monde.planStages(S);
      monde.sync(S);
    }
    S.ending = 'Saison terminée';
  })()`);
}

module.exports = { cloreSaison };
