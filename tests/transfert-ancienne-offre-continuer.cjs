'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

test('Monde : une ancienne offre hors plafond laisse avancer la semaine et peut être refusée', () => {
  const dataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-ancienne-offre-'));
  const demarrer = () => ouvrir({ dataDir, testVm: true, deferredCommits: true });
  const offerId = 'ancienne-relance-hors-plafond';
  const offre = modele => modele.sales.offers.find(o => o.id === offerId);
  let jeu = demarrer();
  const continuer = modele => {
    const pret = jeu.regler(modele);
    assert.equal(pret.meta.calendarCadence.canAdvance, true, pret.meta.calendarToday);
    const depart = pret.meta.calendarToday;
    const suite = jeu.call('advance_until_event', { fromDate: depart, maxDays: 1 });
    assert.equal(suite.meta.advanceUntilEvent.days, 1, JSON.stringify(suite.meta.advanceUntilEvent));
    assert.notEqual(suite.meta.advanceUntilEvent.stop.kind, 'blocage');
    const lendemain = new Date(Date.parse(depart) + 86_400_000).toISOString().slice(0, 10);
    assert.equal(suite.meta.calendarToday, lendemain);
    return suite;
  };

  try {
    let modele = creer(jeu);
    modele = jeu.regler(jeu.call('preseason_advance', { fromDate: modele.meta.calendarToday, until: 'saison' }));
    const ancienPrix = jeu.bridge.vm.run(`(() => {
      const p = club().players.find(p => p.contractEnd > S.season && !venteGarde(p) && !calRaisonRetraite(p));
      const acheteur = S.clubs.find(c => c.id !== S.club && professionalPlaces(c) > 0);
      const plafond = calIndemnite(p, 1e9);
      const fee = nativeVenteJoueurs.relance(plafond, 5, venteReglages());
      if (fee <= plafond) throw Error('Une ancienne relance supérieure au plafond est attendue.');
      S.economy.offers.push({ id: ${JSON.stringify(offerId)}, playerId: p.id, buyer: acheteur.id,
        fee, expires: S.economy.week + 2, countered: 5 });
      return fee;
    })()`);
    jeu.call('save');
    jeu.fermer();
    jeu = demarrer();

    modele = jeu.call('snapshot');
    assert.equal(modele.meta.recoveryRequired, false, modele.meta.profileError);
    assert.equal(offre(modele)?.fee, ancienPrix, 'le prix historique survit au rechargement');
    // Décision du directeur, 03/12 : une offre annoncée avant le plafond reste acceptable à son montant jusqu'à expiration.
    assert.equal(offre(modele).accept.available, true, offre(modele).accept.reason);
    const semaine = modele.meta.week;
    for (let jour = 0; jour < 7; jour++) {
      modele = continuer(modele);
      assert.equal(offre(modele)?.fee, ancienPrix, 'l’offre hors plafond reste en attente');
    }
    assert.equal(modele.meta.week, semaine + 1, 'la semaine s’est clôturée avec l’offre en attente');

    modele = jeu.call('sale_answer', { offerId, action: 'decline' });
    assert.equal(modele.meta.saleAnswer.action, 'decline');
    assert.equal(modele.meta.affaire.statut, 'refuse');
    assert.equal(offre(modele), undefined, 'l’offre refusée quitte les offres reçues');
    assert.equal(offre(continuer(modele)), undefined, 'l’offre refusée ne revient pas le lendemain');
  } finally {
    jeu.fermer();
    fs.rmSync(dataDir, { recursive: true, force: true });
  }
});
