'use strict';
const assert = require('node:assert/strict');
const { context } = require('./monde-harness.cjs');
const { feuilleStatistiques } = require('../native/engine/match-stats.cjs');

const jeu = context(4242, { club: 102 }).toMatch();
try {
  const { events, side, rouge20, jaune, rouge } = JSON.parse(jeu.run(`JSON.stringify((() => {
    beginMatch();
    const l = S.live, side = l.userSide, sh = l.sheets[side];
    const jaune = sh.on[9], rouge20 = sh.on[10], rouge = sh.on[11];
    l.minute = 5;
    if (!giveMatchCard(l, side, jaune) || !giveMatchCard(l, side, rouge20, 'red20') || !giveMatchCard(l, side, rouge, 'red')) throw Error('cartons refusés');
    l.minute = 24;
    if (eligibleChanges(l, side, 10).length) throw Error('remplacement du rouge autorisé trop tôt');
    l.minute = 25;
    const entrant = eligibleChanges(l, side, 10)[0];
    if (!entrant || !makeSub(l, side, 10, entrant.id) || sh.on.includes(rouge20)) throw Error('remplacement après vingt minutes incohérent');
    return { events: l.events, side, rouge20, jaune, rouge };
  })())`));
  const feuille = feuilleStatistiques(events);
  const cartons = id => [feuille.joueurs[id].cartonsJaunes, feuille.joueurs[id].cartonsRouges];
  assert.deepEqual(cartons(rouge20), [0, 1], 'le rouge remplaçable est un rouge pour le joueur exclu');
  assert.deepEqual(cartons(jaune), [1, 0]);
  assert.deepEqual(cartons(rouge), [0, 1]);
  assert.equal(feuille.equipes[side].cartonsJaunes, 1);
  assert.equal(feuille.equipes[side].cartonsRouges, 2);
  console.log('Feuille de match : jaune, rouge remplaçable à vingt minutes et rouge définitif validés');
} finally {
  jeu.close();
}
