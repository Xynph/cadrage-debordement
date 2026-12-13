'use strict';
const assert = require('node:assert/strict');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const jeu = ouvrir({ testVm: true, hebdomadaire: true, rapide: true });
try {
  creer(jeu);
  const run = jeu.bridge.vm.run;
  const mesures = JSON.parse(run(`JSON.stringify((()=>{
    const candidats = club().players.filter(p => !venteRaisonListe(p));
    const acheteur = S.clubs.find(c => c.id !== S.club && c.cash >= 2000000);
    for (const p of candidats.slice(0, 3)) {
      S.economy.offers.push({id:'offre-' + p.id, playerId:p.id, buyer:acheteur.id, fee:10000, expires:S.economy.week + 1});
    }
    for (const p of candidats) {
      p.clauseLiberatoire = {niveau:'basse', montant:20000, saison:S.season-1, fin:p.contractEnd, club:S.club};
    }
    const semaines = Array.from({length:52}, (_, i) => i);
    S.worldMode.week = semaines.find(w => nativeVenteJoueurs.semaineTiree(venteGraine(), S.season, w));
    if (!Number.isInteger(S.worldMode.week)) throw Error('Aucune semaine tirée pour cette graine');
    const initial = JSON.stringify(S), calculer = venteDepartsConclus, garder = venteGarde;
    function passage(reference) {
      S = JSON.parse(initial);
      let calculs = 0;
      venteDepartsConclus = () => { calculs++; return calculer(); };
      // Référence : la garde de HEAD reconstruit les départs, joueur par joueur.
      venteGarde = reference ? (p, c) => garder(p, c) : garder;
      function mesurer(recherche) {
        calculs = 0;
        const resultat = recherche();
        return {resultat, calculs};
      }
      const spontanee = mesurer(venteSpontanee);
      const clause = mesurer(() => nativeSystems.domain('clausesContrat').activer({force:true}));
      const offres = mesurer(() => venteVue().offers);
      return {spontanee, clause, offres};
    }
    try { return {reference:passage(true), courant:passage(false)}; }
    finally { venteDepartsConclus = calculer; venteGarde = garder; }
  })())`));
  const { courant, reference } = mesures;
  assert.ok(courant.spontanee.resultat?.spontaneous, 'le tirage produit une offre');
  assert.ok(courant.clause.resultat?.playerId, 'un club paie une clause');
  assert.ok(courant.offres.resultat.length >= 3, 'plusieurs offres sont encore visibles');
  const calculs = {};
  for (const [recherche, mesure] of Object.entries(courant)) {
    assert.deepEqual(mesure.resultat, reference[recherche].resultat, recherche + ' : mêmes résultats et tirages');
    assert.ok(reference[recherche].calculs > 1, recherche + ' : plusieurs candidats soumis à la garde');
    calculs[recherche] = mesure.calculs;
  }
  assert.deepEqual(calculs, {spontanee:1, clause:1, offres:1}, 'un seul parcours des départs conclus par recherche');
  console.log('Offre spontanée, clause et offres reçues identiques : un parcours chacune.');
} finally {
  jeu.fermer();
}
