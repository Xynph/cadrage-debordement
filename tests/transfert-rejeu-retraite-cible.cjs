'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const { createJournal, sha256 } = require('../native/engine/action-journal.cjs');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

// Journal écrit avant le plafond : le manager se retire d'un dossier dont la cible a annoncé sa retraite, puis confirme
// une vente. Les deux décisions se rejouent comme à l'époque, la vente est encaissée.
test('Monde : rejeu d’un ancien retrait sur une cible qui a annoncé sa retraite', () => {
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-rejeu-retraite-'));
  const demarrer = nom => ouvrir({ dataDir: path.join(racine, nom), testVm: true, leanModel: true, hebdomadaire: true, journal: true });
  const origine = demarrer('origine');
  let jeu = null;
  try {
    creer(origine);
    const cible = JSON.parse(origine.bridge.vm.run(`JSON.stringify((() => {
      club().cash = 30e6;
      const marche = nativeSystems.domain('interclubMarket');
      const c = marche.project().candidates.find(c => c.available && !c.clause && c.age <= 25);
      const p = S.clubs[c.clubId].players.find(p => p.id === c.id);
      p.contractEnd = S.season + 1;
      // Retraite annoncée (calAnnoncesRetraite) après l'ouverture du dossier.
      p.dev.annonceRetraite = S.season; p.dev.retireAge = p.age + 1;
      const jour = venteJour();
      S.affairesTransferts = { version: 1, suivant: 2, affaires: { a1: { id: 'a1', sens: 'achat', playerId: p.id, clubId: c.clubId,
        etape: 1, statut: 'a_traiter', ouverteJour: jour, echeanceJour: null, reponseJour: null, propositions: { n: 1, max: 3 },
        reaction: null, club: { demandeMin: null }, agent: { demande: null }, accord: null, indemnite: null, contrat: null,
        nom: p.name, poste: p.pos, age: p.age, echanges: [{ jour, de: 'nous', kind: 'offre', montant: 200000, unite: 'eur', verdict: 'non' }] } } };
      const vendu = club().players.find(p => !venteRaisonListe(p) && !venteGarde(p) && transferValue(p) >= 50000);
      vendu.contractEnd = S.season + 1; vendu.salary = 320;
      const acheteur = S.clubs.find(c => c.id !== S.club && professionalPlaces(c) > 0 && calIASuivante(c).places > 0 && c.cash >= 2e6);
      S.economy.offers.push({ id: 'vente-confirmee', playerId: vendu.id, buyer: acheteur.id, fee: 30000, expires: S.economy.week + 1 });
      return { retraite: calRaisonRetraite(p) };
    })())`));
    assert.ok(cible.retraite, 'la cible a annoncé sa retraite');
    origine.call('save');
    const profil = fs.readFileSync(path.join(origine.dataDir, 'PrototypeGodot', 'donnees.json'));
    const caisse = origine.bridge.vm.run('club().cash');
    origine.fermer();
    const dossier = path.join(racine, 'reprise', 'PrototypeGodot');
    fs.mkdirSync(dossier, { recursive: true });
    fs.writeFileSync(path.join(dossier, 'donnees.json'), profil);
    const { seed, clock } = JSON.parse(profil);
    // Format historique : aucune version des transferts, aucun tirage.
    createJournal(dossier).reset(sha256(profil), [
      { c: 'affaire_abandonner', p: { id: 'a1' }, s: seed, e: seed, k: clock },
      { c: 'sale_answer', p: { offerId: 'vente-confirmee', action: 'accept', confirmed: true }, s: seed, e: seed, k: clock },
    ]);
    jeu = demarrer('reprise');
    const notice = jeu.call('snapshot').meta.autosave.notice;
    assert.equal(notice.alert, false, notice.text);
    assert.equal(notice.replayed, 2, 'les deux décisions sont reprises');
    assert.equal(jeu.bridge.vm.run('S.affairesTransferts.affaires.a1.statut'), 'abandonne');
    assert.equal(jeu.bridge.vm.run('club().cash'), caisse + 30000, 'la vente confirmée est encaissée');
  } finally {
    origine.fermer();
    jeu?.fermer();
    fs.rmSync(racine, { recursive: true, force: true });
  }
});
