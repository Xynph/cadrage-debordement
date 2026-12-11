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

// Clôture de semaine ralentie (11/12/2026 : 15 s sur la CI pour 5 à 6 s fin novembre) : la liste était recalculée deux fois
// par semaine (la confiance du président, lue sans servir, la périmait après la conférence de presse) et, pour chacun des
// milliers de joueurs, refaisait la place de la saison suivante et la moyenne de notre XV, propres à notre club.
test('Monde : une passe de la liste « Entre clubs » ne lit pas la confiance et calcule une fois notre place', { timeout: 120000 }, () => {
 const jeu = M.ouvrir({ testVm: true, hebdomadaire: true });
 try {
  M.creer(jeu);
  const r = JSON.parse(jeu.bridge.vm.run(`(()=>{const real=S,place=calRaisonPlaceSuivante;let confiance=0,places=0;
   calRaisonPlaceSuivante=function(){places++;return place.apply(this,arguments);};
   S=new Proxy(real,{get(t,k){if(k==='trust')confiance++;return t[k];}});
   let liste;try{liste=nativeSystems.domain('interclubMarket').project();}finally{S=real;calRaisonPlaceSuivante=place;}
   return JSON.stringify({joueurs:liste.candidates.length,confiance,places,v2:calBascule()});})()`));
  assert.ok(r.joueurs > 1000, 'liste du marché Monde : ' + r.joueurs + ' joueurs');
  assert.equal(r.confiance, 0, 'confiance lue ' + r.confiance + ' fois par la liste');
  assert.ok(r.v2, 'carrière v2 : place de la saison suivante contrôlée');
  assert.equal(r.places, 1, r.places + ' calculs de notre place pour ' + r.joueurs + ' joueurs');
 } finally { jeu.fermer(); }
});
