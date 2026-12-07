'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const { ouvrir, creer, jouerLeMatch } = require('./helpers/carriere-monde.cjs');

test('Monde : le vendeur encaisse les offres en attente au prix annoncé avant le plafond', async t => {
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-vente-avant-plafond-'));
  const ouvrirProfil = nom => ouvrir({ dataDir: path.join(racine, nom), testVm: true, hebdomadaire: true, deferredCommits: true });
  let jeu = ouvrirProfil('origine');
  const recharger = nom => {
    jeu.fermer();
    jeu = ouvrirProfil(nom);
    const m = jeu.call('snapshot');
    assert.equal(m.meta.recoveryRequired, false, m.meta.profileError);
    return m;
  };
  const encaisser = (m, id, montant) => {
    const offre = m.sales.offers.find(o => o.id === id);
    assert.equal(offre.fee, montant, 'prix proposé pour ' + id);
    assert.equal(offre.accept.available, true, offre.accept.reason);
    const caisse = jeu.bridge.vm.run('club().cash');
    const signe = jeu.call('sale_answer', { offerId: id, action: 'accept', confirmed: true });
    assert.equal(signe.meta.saleAnswer.fee, montant);
    assert.equal(jeu.bridge.vm.run('club().cash'), caisse + montant);
    assert.equal(signe.sales.pending.find(a => a.playerId === offre.playerId).fee, montant);
  };
  try {
    creer(jeu);
    const aLister = jeu.bridge.vm.run(`(() => {
      const eligibles = club().players.filter(p => !venteRaisonListe(p) && !venteGarde(p) && transferValue(p) >= 50000);
      const [releve, simple, suivant, negociable] = eligibles;
      const acheteur = S.clubs.find(c => c.id !== S.club && professionalPlaces(c) > 0 && calIASuivante(c).places > 0 && c.cash >= 2e6);
      for (const p of [releve, simple, suivant, negociable]) p.contractEnd = S.season + 1;
      releve.salary = negociable.salary = 720;
      simple.salary = suivant.salary = 320;
      const termes = { buyer: acheteur.id, expires: S.economy.week + 1 };
      S.economy.offers.push({ ...termes, id: 'relevee', playerId: releve.id, fee: 74880, countered: 5 },
        { ...termes, id: 'simple', playerId: simple.id, fee: 33280 },
        { ...termes, id: 'negociable', playerId: negociable.id, fee: 20000 },
        { ...termes, id: 'derniere-semaine', playerId: suivant.id, fee: 33280, expires: S.economy.week });
      return suivant.id;
    })()`);
    jeu.call('save');
    const exportAncien = jeu.call('export').meta.exportText;
    jeu.fermer();
    const profil = nom => path.join(racine, nom, 'PrototypeGodot', 'donnees.json');
    fs.mkdirSync(path.dirname(profil('partie')), { recursive: true });
    const repartir = () => {
      fs.copyFileSync(profil('origine'), profil('partie'));
      jeu = ouvrirProfil('partie');
      const m = jeu.call('snapshot');
      assert.equal(m.meta.recoveryRequired, false, m.meta.profileError);
      return m;
    };

    await t.test('offre relevée, sauvegardée de nouveau avant sa confirmation', () => {
      const m = repartir();
      assert.equal(m.sales.offers.find(o => o.id === 'relevee').counter.available, false);
      jeu.call('save');
      encaisser(recharger('partie'), 'relevee', 74880);
    });
    jeu.fermer();
    await t.test('offre simple, acceptée dès la reprise', () => {
      jeu = ouvrirProfil('import');
      encaisser(jeu.call('import', { text: exportAncien }), 'simple', 33280);
    });
    jeu.fermer();
    await t.test('ancienne offre en fin de semaine et offre neuve reçue le même jour', async t => {
      repartir();
      const demande = jeu.brut('sale_answer', { offerId: 'simple', action: 'counter', percent: 5 });
      assert.equal(demande.ok, false);
      assert.match(demande.error, /plafond.*indemnit/iu);
      const hausse = jeu.call('sale_answer', { offerId: 'negociable', action: 'counter', percent: 5 }).meta.saleAnswer;
      assert.equal(hausse.raised, true);
      assert.equal(hausse.fee, 21000);
      const m = jeu.regler(jeu.call('sale_list', { playerId: aLister, listed: true }));
      assert.equal(m.sales.offers.find(o => o.id === 'derniere-semaine').weeksLeft, 0);
      const semaine = m.meta.week;
      const suite = m.next ? jouerLeMatch(jeu, m) : jeu.regler(jeu.call('finish_round'));
      assert.equal(suite.meta.week, semaine + 1);
      jeu.call('save');
      const reprise = recharger('partie');
      await t.test('l’offre neuve et la hausse accordée après la reprise suivent le plafond', () => {
        assert.ok(!reprise.sales.offers.some(o => o.id === 'derniere-semaine'), 'l’ancienne offre a expiré');
        const neuve = reprise.sales.offers.find(o => o.playerId === aLister);
        assert.equal(neuve.fee, 16640);
        assert.deepEqual(neuve.counter.availablePercents, []);
        assert.equal(jeu.bridge.vm.run("venteOffre('negociable').plafondIndemnite"), true, 'la hausse accordée après la reprise relève du nouveau plafond');
        assert.equal(reprise.sales.offers.find(o => o.id === 'negociable').fee, 21000);
      });
      if (process.env.CD_TRANSFERTS_VERSION_AVANT) {
        await t.test('le moteur antérieur relit le profil contenant les deux générations d’offres', () => {
          const ancien = require(path.resolve(process.env.CD_TRANSFERTS_VERSION_AVANT, 'tests/helpers/carriere-monde.cjs'));
          fs.mkdirSync(path.dirname(profil('ancien')), { recursive: true });
          fs.copyFileSync(profil('partie'), profil('ancien'));
          const lecteur = ancien.ouvrir({ dataDir: path.join(racine, 'ancien'), hebdomadaire: true });
          try {
            const m = lecteur.call('snapshot');
            assert.equal(m.meta.recoveryRequired, false, m.meta.profileError);
            assert.deepEqual(m.sales.offers.map(o => [o.id, o.fee]), reprise.sales.offers.map(o => [o.id, o.fee]));
          } finally { lecteur.fermer(); }
        });
      }
      encaisser(reprise, 'simple', 33280);
      const apresVente = jeu.bridge.vm.run('club().cash');
      jeu.call('save');
      recharger('partie');
      assert.equal(jeu.bridge.vm.run('club().cash'), apresVente);
    });
  } finally {
    jeu.fermer();
    fs.rmSync(racine, { recursive: true, force: true });
  }
});
