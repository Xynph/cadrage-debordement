'use strict';
// Écran des sélections : la réputation du manager et les chances des postes suivent la carrière, même quand la section
// internationale est reprise de la réponse précédente (une conférence de presse change la confiance sans rien changer
// d'autre à ses entrées ; 50 restait affiché au lieu de 51).
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { ouvrir } = require('./helpers/carriere-monde.cjs');

test('La réputation affichée aux sélections suit la confiance du président', { timeout: 600000 }, t => {
  const jeu = ouvrir({ testVm: true });
  t.after(() => jeu.fermer());
  jeu.call('new_career', { mode: 'world-champ', club: 29 });
  const vraie = () => jeu.bridge.vm.run('managerMobilityProfile()');
  const avant = jeu.call('snapshot').international.managerReputation;
  assert.equal(avant, vraie());
  jeu.bridge.vm.run('S.trust=S.trust>50?S.trust-40:S.trust+40');
  assert.notEqual(vraie(), avant, 'la confiance change la réputation');
  assert.equal(jeu.call('snapshot').international.managerReputation, vraie());
});
