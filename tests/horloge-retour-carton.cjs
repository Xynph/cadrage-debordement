'use strict';
const assert = require('node:assert/strict');
const { context } = require('./monde-harness.cjs');

const jeu = context(82389, { club: 40 }).toMatch();
try {
  const resultats = JSON.parse(jeu.run(`JSON.stringify((() => {
    const pair = nextMatch(), l = createRugbyMatch(pair, null, false);
    l.worldContext = { id: 'horloge-retour', competitionId: 'urc', phase: 'quarter', season: 1,
      week: S.round, homeId: pair[0], awayId: pair[1] };
    S.live = l;
    const side = l.userSide, sh = l.sheets[side];
    const retour = id => nativeMatchDirect.etat().cartons.find(c => c.id === id)?.retour;
    const jaune = (minute, slot) => {
      l.minute = minute;
      const id = sh.on[slot];
      if (!giveMatchCard(l, side, id)) throw Error('jaune refusé');
      return id;
    };
    const premier = jaune(38, 9);
    const avantMiTemps = retour(premier);
    l.minute = 43;
    endFlowPeriod(l);
    const aLaMiTemps = retour(premier);
    resumeFlowHalf(l);
    const apresMiTemps = retour(premier);

    const fin = jaune(79, 10);
    l.minute = 86;
    endFlowPeriod(l);
    if (l.knockout?.period !== 1) throw Error('première prolongation non déclenchée');
    const premiereProlongation = retour(fin);
    const extra = jaune(93, 11);
    const avantChangementDeCamp = retour(extra);
    l.minute = 98;
    endFlowPeriod(l);
    if (l.knockout?.period !== 2) throw Error('deuxième prolongation non déclenchée');
    return { avantMiTemps, aLaMiTemps, apresMiTemps, premiereProlongation, avantChangementDeCamp,
      secondeProlongation: retour(extra) };
  })())`));
  assert.deepEqual(resultats, { avantMiTemps: 48, aLaMiTemps: 45, apresMiTemps: 45,
    premiereProlongation: 83, avantChangementDeCamp: 97, secondeProlongation: 95 });
  console.log('Retour d’exclusion : horloge de mi-temps et des deux prolongations validée');
} finally {
  jeu.close();
}
