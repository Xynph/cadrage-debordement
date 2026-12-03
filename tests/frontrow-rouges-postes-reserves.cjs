'use strict';
const assert = require('node:assert/strict');
const { ouvrir, creer, jusquAuMatch, jouerLeMatch } = require('./helpers/carriere-monde.cjs');

const jeu = ouvrir({ hebdomadaire: true, rapide: true, testVm: true });
const run = source => jeu.bridge.vm.run(source);
try {
  jouerLeMatch(jeu, jusquAuMatch(jeu, creer(jeu)), { delegue: false });
  run(`
    var l = S.live, side = l.userSide, sh = l.sheets[side];
    var carton = (slot, kind) => {
      if (!giveMatchCard(l, side, sh.on[slot], kind)) throw Error('Carton refusé');
    };
    // Le n°4 est exclu définitivement. Le pilier gauche, puis sa doublure, sont exclus aussi.
    l.minute = 8; carton(3, 'red');
    l.minute = 10; carton(0, 'red'); prepareFrontRows(l);
    l.minute = 12; carton(0, 'red20'); prepareFrontRows(l);
  `);
  assert.equal(run('sh.front.uncontested'), true);
  assert.equal(run('activePlayers(l, side).length'), 11);
  run('validateCareer(S)');
  run('l.minute = 32; restoreRedReplacements(l, side)');
  assert.doesNotThrow(() => run('validateCareer(S)'), 'sauvegarde à l’expiration du rouge de 20 minutes');
  assert.equal(run('sh.on[3]'), null, 'le poste du n°4 reste réservé au rouge définitif');
  assert.equal(run('activePlayers(l, side).length'), 12);
  assert.equal(run('sh.redCards.find(c => c.until === 32).filled'), true);
  console.log('Rouge de 20 minutes expiré : poste du rouge définitif vacant, 12 joueurs et sauvegarde acceptée.');
} finally {
  jeu.fermer();
}
