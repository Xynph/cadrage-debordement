'use strict';
// Direct banc v1 repris par un ancien exécutable (rétrogradation, comme 62b4384a2) : il écrit le 2e jaune sans la
// marque `second-yellow`. La feuille du joueur compte quand même deux jaunes (choix A de Léo), et un rouge de
// 20 minutes direct écrit par le même ancien exécutable reste un rouge.
const assert = require('node:assert/strict');
const { context } = require('./monde-harness.cjs');
const { feuilleStatistiques } = require('../native/engine/match-stats.cjs');

const jeu = context(4242, { club: 102 }).toMatch();
try {
  const { events, double, rouge } = JSON.parse(jeu.run(`JSON.stringify((() => {
    beginMatch();
    const l = S.live, side = l.userSide, sh = l.sheets[side];
    if (!bancRules(l)) throw Error('banc v1 attendu');
    const double = sh.on[12], rouge = sh.on[13];
    l.minute = 5; if (!giveMatchCard(l, side, double)) throw Error('premier jaune refusé');
    l.minute = 16; if (!giveMatchCard(l, side, double)) throw Error('second jaune refusé');
    l.minute = 18; if (!giveMatchCard(l, side, rouge, 'red20')) throw Error('rouge de 20 minutes refusé');
    // Journal tel que l'écrit l'ancien exécutable : aucune marque de cause sur les cartons.
    for (const e of l.events) if (e.scene?.kind === 'card') delete e.scene.cause;
    return { events: l.events, double, rouge };
  })())`));
  const feuille = feuilleStatistiques(events);
  const j = feuille.joueurs[double], r = feuille.joueurs[rouge];
  assert.deepEqual([j.cartonsJaunes, j.cartonsRouges], [2, 0], '2e jaune sans marque : deux jaunes, aucun rouge');
  assert.deepEqual([r.cartonsJaunes, r.cartonsRouges], [0, 1], 'rouge de 20 minutes direct : un rouge');
  console.log('Direct v1 écrit par l’ancien exécutable : 2e jaune compté comme jaune, rouge de 20 minutes compté comme rouge.');
} finally {
  jeu.close();
}
