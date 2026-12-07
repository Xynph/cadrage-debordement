'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const { createJournal, sha256 } = require('../native/engine/action-journal.cjs');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const { preparerDuel } = require('./helpers/duel-transfert-ancien.cjs');

// Journal écrit avant le plafond : duel au club en lice, la cible a pris sa retraite (elle n'est plus dans aucun
// effectif), le manager se retire puis confirme une vente. L'ancien moteur notait la perte du dossier même si le rival
// ne pouvait plus recruter ; les deux décisions sont reprises et la vente encaissée.
test('Monde : rejeu d’un ancien retrait de duel dont la cible a quitté le rugby', () => {
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-rejeu-retrait-parti-'));
  const demarrer = nom => ouvrir({ dataDir: path.join(racine, nom), testVm: true, leanModel: true, hebdomadaire: true, journal: true });
  const origine = demarrer('origine');
  let jeu = null;
  try {
    creer(origine);
    const cible = preparerDuel(origine);
    origine.bridge.vm.run(`{
      const vendeur = S.clubs[${cible.sellerId}];
      vendeur.players = vendeur.players.filter(p => p.id !== ${JSON.stringify(cible.playerId)});
      const vendu = club().players.find(p => !venteRaisonListe(p) && !venteGarde(p) && transferValue(p) >= 50000);
      vendu.contractEnd = S.season + 1; vendu.salary = 320;
      const acheteur = S.clubs.find(c => c.id !== S.club && professionalPlaces(c) > 0 && calIASuivante(c).places > 0 && c.cash >= 2e6);
      S.economy.offers.push({ id: 'vente-confirmee', playerId: vendu.id, buyer: acheteur.id, fee: 30000, expires: S.economy.week + 1 });
    }`);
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
    assert.deepEqual(JSON.parse(jeu.bridge.vm.run('JSON.stringify([S.affairesTransferts.affaires.a1.statut, S.affairesTransferts.affaires.a1.rival.statut])')),
      ['perdu', 'gagne'], 'dossier perdu comme sur l’ancien moteur');
    assert.equal(jeu.bridge.vm.run(`calIAAccord(${JSON.stringify(cible.playerId)})`), null, 'aucun achat du rival inventé');
    assert.equal(jeu.bridge.vm.run('club().cash'), caisse + 30000, 'la vente confirmée est encaissée');
  } finally {
    origine.fermer();
    jeu?.fermer();
    fs.rmSync(racine, { recursive: true, force: true });
  }
});
