'use strict';
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

// Clôture d'un journal écrit avant le lot : l'ancien moteur ne déduisait pas les départs déjà conclus de l'effectif.
// Un pilier droit vendu pour juillet n'empêchait donc pas l'offre spontanée pour un autre pilier droit ; la vente
// confirmée ensuite dans ce journal doit retrouver son offre.
test('Monde : rejeu d’une ancienne clôture, l’offre spontanée ignore les départs déjà conclus', () => {
  const jeu = ouvrir({ testVm: true, hebdomadaire: true });
  try {
    creer(jeu);
    const { run } = jeu.bridge.vm;
    const piliers = JSON.parse(run(`JSON.stringify((() => {
      const piliers = club().players.filter(p => p.pos === POS[2]);
      if (piliers.length !== 3) throw Error('Trois piliers droits attendus');
      const acheteur = S.clubs.find(c => c.id !== S.club && c.cash >= 2000000 && calIASuivante(c).places > 0);
      S.economy.offers.push({ id: 'vente-pilier', playerId: piliers[0].id, buyer: acheteur.id, fee: 10000, expires: S.economy.week + 1 });
      return piliers.map(p => p.id);
    })())`));
    assert.equal(jeu.call('sale_answer', { offerId: 'vente-pilier', action: 'accept', confirmed: true }).meta.saleAnswer.deferred, true,
      'premier pilier vendu pour la bascule');
    // Seul le deuxième pilier droit reste proposable ; la semaine d'offre spontanée est tirée.
    const offre = rejeu => JSON.parse(run(`JSON.stringify((() => {
      const cible = ${JSON.stringify(piliers[1])}, semaine = S.worldMode.week, offres = S.economy.offers.slice();
      for (const p of club().players) if (p.id !== cible && !venteRaisonListe(p)) S.economy.listings[p.id] = true;
      let w = venteReglages().spontanees.semaineMin;
      while (!nativeVenteJoueurs.semaineTiree(venteGraine(), S.season, w, venteReglages())) w++;
      S.worldMode.week = w;
      globalThis.nativeRejeuAncienneCloture = ${rejeu};
      try { return venteSpontanee()?.playerId ?? null; }
      finally { globalThis.nativeRejeuAncienneCloture = false; S.worldMode.week = semaine; S.economy.offers = offres; }
    })())`));
    assert.equal(offre(false), null, 'partie en cours : le départ conclu compte, aucun pilier droit proposé');
    assert.equal(offre(true), piliers[1], 'ancienne clôture : offre spontanée comme l’ancien moteur');
  } finally { jeu.fermer(); }
});
