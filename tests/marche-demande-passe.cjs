'use strict';
// La liste « Entre clubs » (des milliers de joueurs, relue à chaque rafraîchissement) lit les forces des clubs une fois par
// passe, pas une fois par joueur : depuis #1570 (demande unique) chaque journée et les suites longues avaient nettement ralenti.
const test = require('node:test');
const assert = require('node:assert/strict');
const M = require('./helpers/carriere-monde.cjs');

test('Monde : une passe de la liste « Entre clubs » lit les forces des clubs une seule fois', { timeout: 120000 }, () => {
 const jeu = M.ouvrir({ testVm: true, hebdomadaire: true });
 try {
  M.creer(jeu);
  // budgetMemoVerifier très grand : les lectures de la mémoire sont comptées sans recalcul répété.
  const r = JSON.parse(jeu.bridge.vm.run(`(()=>{budgetMemoVerifier=1e9;budgetMemoRetrouvees.clear();
   const n=nativeSystems.domain('interclubMarket').project().candidates.length;
   return JSON.stringify({joueurs:n,lectures:budgetMemoRetrouvees.get('forcesDemande')||0});})()`));
  assert.ok(r.joueurs > 1000, 'liste du marché Monde : ' + r.joueurs + ' joueurs');
  assert.ok(r.lectures <= 1, r.lectures + ' lectures des forces pour ' + r.joueurs + ' joueurs');
 } finally { jeu.fermer(); }
});
