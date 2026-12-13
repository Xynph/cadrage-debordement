'use strict';
// Ancien direct (sans bancVersion) : l'heure de retour d'un exclu reste celle de main (minute brute de fin du jaune),
// avant, pendant et après l'entracte. La prévision recalée sur l'horloge de jeu est réservée au banc v1
// (tests/horloge-retour-carton.cjs).
const assert = require('node:assert/strict');
const { context } = require('./monde-harness.cjs');

const jeu = context(82389, { club: 40 }).toMatch();
try {
  const resultats = JSON.parse(jeu.run(`JSON.stringify((() => {
    const pair = nextMatch();
    globalThis.nativeBancVersion = 0;
    let l;
    try { l = createRugbyMatch(pair, null, false); } finally { delete globalThis.nativeBancVersion; }
    if (bancRules(l)) throw Error('ancien direct attendu');
    l.worldContext = { id: 'horloge-retour-ancien', competitionId: 'urc', phase: 'quarter', season: 1,
      week: S.round, homeId: pair[0], awayId: pair[1] };
    S.live = l;
    const side = l.userSide, sh = l.sheets[side];
    const retour = id => nativeMatchDirect.etat().cartons.find(c => c.id === id)?.retour;
    l.minute = 38;
    const id = sh.on[9];
    if (!giveMatchCard(l, side, id)) throw Error('jaune refusé');
    const avantMiTemps = retour(id);
    l.minute = 43;
    endFlowPeriod(l);
    const aLaMiTemps = retour(id);
    resumeFlowHalf(l);
    return { avantMiTemps, aLaMiTemps, apresMiTemps: retour(id) };
  })())`));
  assert.deepEqual(resultats, { avantMiTemps: 48, aLaMiTemps: 48, apresMiTemps: 48 }, 'ancien direct : retour annoncé comme sur main');
  console.log('Ancien direct : retour d’exclusion annoncé à la 48e, comme sur main.');
} finally {
  jeu.close();
}
