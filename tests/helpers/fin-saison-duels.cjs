'use strict';

const creerMoteur = require('../../native/engine/world-career.cjs');

// Scores déterministes sur le calendrier du moteur. Les phases finales et les
// mouvements restent construits par le Monde, sans simuler les actions des matchs.
function finirSaison(vm, { scoreAncien, interclubs = false } = {}) {
  vm.ctx.scoreAncienDuels = scoreAncien ? JSON.stringify(scoreAncien) : 'null';
  return vm.run(`(() => {
    if (S.preseason) CDPreseason.open(S);
    const edition = CDWorldCareer.edition(S);
    const moteur = (${creerMoteur})(edition, etat => CDWorldCareer.edition(etat) === edition,
      CDWorldInitialContracts, CDWorldLnrCalendar, CDWorldSeniorCalibration, CDWorldPlayerCorrections);
    const ancien = JSON.parse(scoreAncienDuels);
    for (let week = 0; week < moteur.sizing().rounds; week++) {
      S.round = S.worldMode.week = week;
      for (const f of S.worldMode.fixtures.filter(f => f.week === week)) {
        const pair = [f.homeId, f.awayId];
        const tries = pair.map(id => id === Math.min(...pair) ? 2 : 1);
        const r = moteur.multiplex(S).entry(f, {
          pair, tries, score: tries.map(n => 7 * n), duration: 80, weather: 'Sec',
          stats: tries.map(n => ({...makeStats(), conversions: n, conversionAttempts: n}))
        });
        if (!['league', 'pool', 'promotion'].includes(f.phase)) {
          r.winner = Math.min(...pair);
          r.decision = { method: 'score', extraTime: false, redCards: [0, 0] };
        }
        S.history.push(ancien?.fixtureId === f.id ? ancien : r);
        if (${interclubs}) CDInterclubWorld.accept(S, S.history.at(-1));
      }
      moteur.planStages(S);
    }
    S.worldMode.week = moteur.sizing().rounds;
    moteur.sync(S);
    const ordre = new Map(S.worldMode.fixtures.map((f, index) => [f.id, index]));
    S.history.sort((a, b) => ordre.get(a.fixtureId) - ordre.get(b.fixtureId));
    S.ending = CDWorldCareer.label(S);
    return S.history.length;
  })()`);
}

module.exports = { finirSaison };
