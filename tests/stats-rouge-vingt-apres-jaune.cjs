'use strict';
// Décision de Léo : seul le 2e jaune compte comme un jaune ; un rouge de 20 minutes direct reste un rouge,
// même pour un joueur qui a déjà purgé un jaune. Cause lue dans l'événement, pas dans le passé du joueur.
const assert = require('node:assert/strict');
const { context } = require('./monde-harness.cjs');
const { feuilleStatistiques } = require('../native/engine/match-stats.cjs');

const jeu = context(4242, { club: 102 }).toMatch();
try {
  const r = JSON.parse(jeu.run(`JSON.stringify((() => {
    beginMatch();
    const l = S.live, side = l.userSide, sh = l.sheets[side];
    const direct = sh.on[9], second = sh.on[10];
    l.minute = 5;
    if (!giveMatchCard(l, side, direct) || !giveMatchCard(l, side, second)) throw Error('jaunes refusés');
    l.minute = 16; sh.cards = sh.cards.filter(c => c.until > l.minute);
    if (!giveMatchCard(l, side, direct, 'red20') || !giveMatchCard(l, side, second)) throw Error('cartons refusés');
    validateCareer(S);
    const textes = l.events.filter(e => e.type === 'card').map(e => e.text);
    return { events: l.events, side, direct, second, presse: l.stats[side].yellows, textes };
  })())`));
  const feuille = feuilleStatistiques(r.events);
  const cartons = id => [feuille.joueurs[id].cartonsJaunes, feuille.joueurs[id].cartonsRouges];
  assert.deepEqual(cartons(r.direct), [1, 1], 'jaune purgé puis rouge de 20 minutes direct : un jaune et un rouge');
  assert.deepEqual(cartons(r.second), [2, 0], 'deux jaunes : deux jaunes, aucun rouge');
  assert.equal(r.presse, 3, 'compteur de la presse : trois jaunes, le rouge direct exclu');
  assert.equal(r.textes.filter(t => /carton rouge/.test(t)).length, 1, 'le journal annonce un rouge');
  assert.equal(r.textes.filter(t => /second jaune/.test(t)).length, 1, 'le journal annonce un second jaune');
  console.log('Feuille de match : rouge de 20 minutes direct après un jaune purgé compté comme un rouge.');
} finally { jeu.close(); }
