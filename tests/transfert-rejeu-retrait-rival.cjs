'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const { createJournal, sha256 } = require('../native/engine/action-journal.cjs');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const { preparerDuel } = require('./helpers/duel-transfert-ancien.cjs');

test('Monde : rejeu du retrait devant un rival avant le plafond', async t => {
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-rejeu-retrait-'));
  const demarrer = nom => ouvrir({ dataDir: path.join(racine, nom), testVm: true, leanModel: true, hebdomadaire: true, journal: true });
  const origine = demarrer('origine');
  try {
    creer(origine);
    const cible = preparerDuel(origine);
    // Au retrait, le rival peut payer le prix promis, même si sa réserve a
    // baissé depuis son entrée dans le duel. L'ancien moteur a conclu cet achat.
    origine.bridge.vm.run(`S.clubs[${cible.buyerId}].cash = 990457`);
    const caisses = jeu => [cible.sellerId, cible.buyerId].map(id => jeu.bridge.vm.run(`S.clubs[${id}].cash`));
    const [vendeur, acheteur] = caisses(origine);
    const accord = jeu => JSON.parse(jeu.bridge.vm.run(`JSON.stringify(calIAAccord(${JSON.stringify(cible.playerId)}))`));
    function journaliserRetrait(nom) {
      origine.call('save');
      const profil = fs.readFileSync(path.join(origine.dataDir, 'PrototypeGodot', 'donnees.json'));
      const dossier = path.join(racine, nom, 'PrototypeGodot');
      fs.mkdirSync(dossier, { recursive: true });
      fs.writeFileSync(path.join(dossier, 'donnees.json'), profil);
      const { seed, clock } = JSON.parse(profil);
      // Format historique : pas de version des transferts et aucun tirage au retrait.
      createJournal(dossier).reset(sha256(profil), [{ c: 'affaire_abandonner', p: { id: 'a1' }, s: seed, e: seed, k: clock }]);
    }
    journaliserRetrait('confirme');
    origine.bridge.vm.run('S.affairesTransferts.affaires.a1.rival.clubId = S.club');
    journaliserRetrait('incoherent');
    origine.fermer();

    await t.test('l’achat confirmé est payé une seule fois', () => {
      const jeu = demarrer('confirme');
      try {
        const notice = jeu.call('snapshot').meta.autosave.notice;
        assert.equal(notice.alert, false, notice.text);
        assert.equal(notice.replayed, 1);
        const achat = accord(jeu);
        assert.equal(achat?.montant, 590458, 'achat confirmé du rival');
        assert.equal(achat.acheteurId, cible.buyerId);
        assert.equal(achat.vendeurId, cible.sellerId);
        assert.equal(achat.paye, true);
        assert.equal(jeu.bridge.vm.run('S.affairesTransferts.affaires.a1.statut'), 'perdu');
        assert.deepEqual(caisses(jeu), [vendeur + 590458, acheteur - 590458]);
        jeu.call('save');
      } finally { jeu.fermer(); }
      const suite = demarrer('confirme');
      try { assert.deepEqual(caisses(suite), [vendeur + 590458, acheteur - 590458]); }
      finally { suite.fermer(); }
    });

    await t.test('un rival incohérent déclenche l’alerte et préserve le journal', () => {
      const jeu = demarrer('incoherent');
      try {
        const notice = jeu.call('snapshot').meta.autosave.notice;
        assert.equal(notice.alert, true, notice.text);
        assert.equal(notice.replayed, 0);
        assert.equal(notice.total, 1);
        assert.match(notice.text, /transfert du rival impossible/i);
        assert.ok(fs.readdirSync(path.join(jeu.dataDir, 'PrototypeGodot')).some(f => f.startsWith('journal-non-rejoue-')));
        assert.equal(accord(jeu), null);
        assert.equal(jeu.bridge.vm.run('S.affairesTransferts.affaires.a1.statut'), 'a_traiter');
        assert.deepEqual(caisses(jeu), [vendeur, acheteur]);
      } finally { jeu.fermer(); }
    });
  } finally {
    origine.fermer();
    fs.rmSync(racine, { recursive: true, force: true });
  }
});
