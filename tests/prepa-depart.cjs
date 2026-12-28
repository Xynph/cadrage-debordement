'use strict';
// Préparation collective de départ (audit du 28/12, match P4) : une carrière neuve de la partie du joueur part sur la
// défense, comme les clubs adverses préparent toujours quelque chose ; sans la marque, rien de choisi comme avant.
const assert = require('node:assert/strict');
const H = require('./helpers/carriere-monde.cjs');

const focus = options => {
  const jeu = H.ouvrir({ testVm: true, rapide: true, ...options });
  try { H.creer(jeu, 102); return jeu.bridge.vm.run('S.collectiveFocus'); } finally { jeu.fermer(); }
};
assert.equal(focus({ prepaDepart: true }), 'defence');
assert.equal(focus({}), 'aucune');
console.log('PASS préparation collective de départ : défense sous la marque prepaDepart, aucune sans elle');
