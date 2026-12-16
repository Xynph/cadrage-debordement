'use strict';

const creerMonde = require('../../native/engine/world-career.cjs');

// Pose les résultats sportifs nécessaires à une fixture de fin de saison. Le moteur
// construit les phases finales, synchronise les classements et valide la carrière.
// Les tests exercent ensuite la reprise et « Saison suivante » par leurs vraies commandes.
// `dernierClub` perd tous ses matchs (relégation), `premierClub` les gagne tous (montée).
// `jusqua` : s'arrête à cette journée au lieu de la fin de saison (les journées sautées sont posées sans les gestes du manager).
function preparerFin(jeu, { derniereSemaine = false, dernierClub = null, premierClub = null, jusqua = null } = {}) {
  jeu.bridge.vm.run(`{
    CDPreseason.open(S);
    const edition = CDWorldCareer.edition(S);
    const monde = (${creerMonde.toString()})(edition, s => CDWorldCareer.edition(s) === edition,
      CDWorldInitialContracts, CDWorldLnrCalendar, CDWorldSeniorCalibration, CDWorldPlayerCorrections);
    const limite = ${jusqua === null ? `monde.sizing(S).maxRound - ${Number(derniereSemaine)}` : Number(jusqua)};
    const dernier = ${JSON.stringify(dernierClub)}; const premier = ${JSON.stringify(premierClub)};
    while (S.round < limite) {
      for (const f of monde.fixtures(S)) {
        const pair = [f.homeId, f.awayId];
        const battu = pair.indexOf(dernier);
        const gagnant = pair.includes(premier) ? pair.indexOf(premier) : battu < 0 ? 0 : 1 - battu;
        const tries = gagnant === 0 ? [4, 1] : [1, 4];
        const stats = tries.map(n => ({ ...makeStats(), conversions: n, conversionAttempts: n }));
        const r = { pair, tries, stats, score: tries.map(n => n * 7), weather: 'Sec', duration: 80 };
        if (!['league', 'pool', 'promotion'].includes(f.phase)) {
          r.winner = pair[gagnant];
          r.decision = { method: 'score', extraTime: false, redCards: [0, 0] };
        }
        S.history.push(monde.multiplex(S).entry(f, r));
      }
      S.worldMode.week++;
      monde.planStages(S);
      monde.sync(S);
    }
    if (S.phase === 'ended') {
      S.worldManagement.champion = S.worldMode.leagues.elite.champion;
      S.ending = 'Bilan de la saison de test.';
    }
    validateCareer(S);
  }`);
}

function reprendre(jeu) {
  const { exportText } = jeu.call('export').meta;
  return jeu.call('import', { text: exportText });
}

module.exports = { preparerFin, reprendre };
