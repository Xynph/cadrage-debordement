'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const journal = require('../native/engine/action-journal.cjs');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

test('Reprise des offres de transfert enregistrées avant le plafond', async t => {
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-journal-transferts-'));
  const demarrer = dataDir => ouvrir({ dataDir, journal: true, testVm: true, leanModel: true, hebdomadaire: true });
  const origine = path.join(racine, 'origine');
  const jeu = demarrer(origine);
  try {
    creer(jeu);
    const achats = JSON.parse(jeu.bridge.vm.run(`JSON.stringify((()=>{
      club().cash = 30e6;
      S.budgetTransferts.enveloppe = 8e6;
      const marche = nativeSystems.domain('interclubMarket');
      const cible = marche.project().candidates.find(p => p.available && !p.clause && p.age <= 25);
      const j = S.clubs[cible.clubId].players.find(p => p.id === cible.id);
      j.salary = 1000; j.contractEnd = S.season + 1;
      const vendu = club().players.find(p => !venteRaisonListe(p) && !venteGarde(p) && p.contractEnd > S.season);
      vendu.salary = 2000; vendu.contractEnd = S.season + 1;
      const buyer = S.clubs.find(c => c.id !== S.club && professionalPlaces(c) > 0 && calIASuivante(c).places > 0);
      buyer.cash = 30e6;
      const fee = calIndemnite(vendu, 1e9);
      S.economy.offers.push({ id: 'vente-historique', playerId: vendu.id, buyer: buyer.id, fee, expires: S.economy.week + 1 });
      return { offre: { playerId: j.id, sellerId: cible.clubId, fee: calIndemnite(j, 1e9) + 1000 },
        relance: nativeVenteJoueurs.relance(fee, 5, venteReglages()) };
    })())`));
    jeu.call('save');
    const dossierOrigine = path.join(origine, 'PrototypeGodot');
    const profil = fs.readFileSync(path.join(dossierOrigine, 'donnees.json'));
    // Ligne de la nouvelle version, écrite par la commande publique.
    jeu.call('sale_answer', { offerId: 'vente-historique', action: 'decline' });
    const decline = journal.createJournal(dossierOrigine).read(journal.sha256(profil)).actions.at(-1);
    jeu.bridge.close();
    const { seed, clock } = JSON.parse(profil);
    // Ancien format du journal, sans version des transferts. Ces décisions n'utilisent aucun tirage du flux moteur.
    function reprendre(nom, commande, params) {
      const dir = path.join(racine, nom), dossier = path.join(dir, 'PrototypeGodot');
      fs.mkdirSync(dossier, { recursive: true });
      fs.writeFileSync(path.join(dossier, 'donnees.json'), profil);
      journal.createJournal(dossier).reset(journal.sha256(profil), [{ c: commande, p: params, s: seed, e: seed, k: clock }]);
      return demarrer(dir);
    }
    await t.test('l’offre d’achat retrouve son montant et son accord du vendeur', () => {
      const reprise = reprendre('achat', 'affaire_offre', achats.offre);
      try {
        const notice = reprise.call('snapshot').meta.autosave.notice;
        assert.equal(notice.alert, false, notice.text);
        assert.equal(notice.replayed, 1);
        const affaire = JSON.parse(reprise.bridge.vm.run('JSON.stringify(Object.values(S.affairesTransferts.affaires)[0])'));
        assert.equal(affaire.indemnite, achats.offre.fee);
        assert.equal(affaire.etape, 3);
        assert.equal(affaire.echanges[0].montant, achats.offre.fee);
      } finally { reprise.fermer(); }
    });
    await t.test('la relance acceptée par l’acheteur conserve son montant relevé', () => {
      const reprise = reprendre('vente', 'sale_answer', { offerId: 'vente-historique', action: 'counter', percent: 5 });
      try {
        const notice = reprise.call('snapshot').meta.autosave.notice;
        assert.equal(notice.alert, false, notice.text);
        assert.equal(notice.replayed, 1);
        assert.equal(reprise.bridge.vm.run('venteOffre("vente-historique")?.fee'), achats.relance);
        assert.equal(reprise.bridge.vm.run('venteOffre("vente-historique")?.countered'), 5);
      } finally { reprise.fermer(); }
    });
    assert.equal(decline?.c, 'sale_answer');
    assert.equal(decline.transferts, 2, 'les nouvelles décisions portent la version du règlement');
  } finally {
    jeu.fermer();
    fs.rmSync(racine, { recursive: true, force: true });
  }
});
