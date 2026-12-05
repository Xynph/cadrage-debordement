'use strict';
// Choix A de Léo (03/12) : un 2e jaune compte comme un jaune sur la feuille du joueur, comme sur la feuille d'équipe
// et dans la presse ; le joueur reste exclu jusqu'à la fin. Un rouge de 20 minutes direct reste un rouge
// (tests/stats-rouge-vingt-minutes.cjs).
const assert = require('node:assert/strict');
const { context } = require('./monde-harness.cjs');
const { feuilleStatistiques } = require('../native/engine/match-stats.cjs');

const jeu = context(4242, { club: 102 }).toMatch();
try {
  const { events, side, double, stats } = JSON.parse(jeu.run(`JSON.stringify((() => {
    beginMatch();
    const l = S.live, side = l.userSide, sh = l.sheets[side];
    const double = sh.on[12];
    l.minute = 5;
    if (!giveMatchCard(l, side, double)) throw Error('premier jaune refusé');
    l.minute = 16;
    if (!giveMatchCard(l, side, double)) throw Error('second jaune refusé');
    if (sh.on.includes(double) || !sh.sentOff.includes(double)) throw Error('le joueur doit être exclu définitivement');
    return { events: l.events, side, double, stats: l.stats[side] };
  })())`));
  const feuille = feuilleStatistiques(events);
  const j = feuille.joueurs[double];
  assert.deepEqual([j.cartonsJaunes, j.cartonsRouges], [2, 0], 'le 2e jaune compte comme un jaune pour le joueur');
  assert.equal(feuille.equipes[side].cartonsJaunes, 2);
  assert.equal(feuille.equipes[side].cartonsRouges, 0);
  assert.equal(stats.yellows, 2, 'la feuille d\'équipe du direct compte aussi deux jaunes');
  console.log('Feuille de match : 2e jaune compté comme jaune, joueur exclu définitivement');
} finally {
  jeu.close();
}
