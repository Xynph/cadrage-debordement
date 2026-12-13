'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const ancienneRacine = process.env.CD_TRANSFERTS_VERSION_AVANT;
const options = { testVm: true, hebdomadaire: true, journal: true, savePolicy: 'mois' };
const donneesProfil = 'PrototypeGodot';
const lire = (jeu, code) => JSON.parse(jeu.bridge.vm.run(`JSON.stringify(${code})`));

test('Un vrai profil avant le plafond conserve l’offre, l’accord de principe et la relance', {
  skip: !ancienneRacine && 'CD_TRANSFERTS_VERSION_AVANT doit pointer sur la copie du parent de 524617275',
}, async t => {
  const ancien = require(path.resolve(ancienneRacine, 'tests/helpers/carriere-monde.cjs'));
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-transferts-avant-'));
  const origine = path.join(racine, 'origine'), journal = path.join(racine, 'journal');
  const offreId = 'relance-ancienne';
  let achat, relance, plafond, historique;
  try {
    const jeu = ancien.ouvrir({ ...options, dataDir: origine });
    try {
      ancien.creer(jeu);
      const fixture = lire(jeu, `(() => {
        club().cash = 30e6;
        S.budgetTransferts.enveloppe = 8e6;
        const cible = nativeSystems.domain('interclubMarket').project().candidates.find(c => c.available && !c.clause && c.age <= 25);
        const recrue = S.clubs[cible.clubId].players.find(p => p.id === cible.id);
        recrue.salary = 1000;
        recrue.contractEnd = S.season + 1;
        const vendu = club().players.find(p => !venteRaisonListe(p) && !venteGarde(p));
        vendu.salary = 2000;
        vendu.contractEnd = S.season + 1;
        const buyer = S.clubs.find(c => c.id !== S.club && professionalPlaces(c) > 0 && calIASuivante(c).places > 0);
        buyer.cash = 30e6;
        const fee = vendu.salary * 52;
        S.economy.offers.push({ id: '${offreId}', playerId: vendu.id, buyer: buyer.id, fee, expires: S.economy.week + 1 });
        return { playerId: recrue.id, sellerId: cible.clubId, plafond: recrue.salary * 52, prixVente: fee };
      })()`);
      jeu.call('save');
      plafond = fixture.plafond;
      const params = { playerId: fixture.playerId, sellerId: fixture.sellerId, fee: plafond + 1000 };
      achat = jeu.call('affaire_offre', params).meta.affaire;
      assert.equal(achat.etape, 3, 'le vendeur accepte dans l’ancienne version');
      const { devis } = jeu.call('affaire_devis_contrat', { id: achat.id }).meta;
      achat = jeu.call('affaire_contrat', { id: achat.id, salaire: devis.paliers.at(-1).salaire, saisons: devis.saisons[0] }).meta.affaire;
      assert.equal(achat.etape, 4, 'ancien accord de principe');
      assert.equal(achat.indemnite, params.fee);
      relance = jeu.call('sale_answer', { offerId: offreId, action: 'counter', percent: 5 }).meta.saleAnswer;
      assert.equal(relance.raised, true, 'ancienne relance acceptée');
      assert.ok(relance.fee > fixture.prixVente);
      historique = lire(jeu, `S.affairesTransferts.affaires['${achat.id}'].echanges`);
      const source = path.join(origine, donneesProfil), cible = path.join(journal, donneesProfil);
      fs.mkdirSync(cible, { recursive: true });
      for (const nom of ['donnees.json', 'journal-actions.jsonl']) fs.copyFileSync(path.join(source, nom), path.join(cible, nom));
      const actions = fs.readFileSync(path.join(cible, 'journal-actions.jsonl'), 'utf8').trim().split('\n').map(l => JSON.parse(l)).filter(l => l.c);
      assert.deepEqual(actions.map(l => l.c).filter(c => c !== 'affaire_devis_contrat'), ['affaire_offre', 'affaire_contrat', 'sale_answer']);
      assert.ok(actions.every(l => l.transferts === undefined), 'journal écrit par le moteur historique');
      jeu.call('save');
    } finally { jeu.fermer(); }

    await t.test('les décisions en attente dans le journal historique sont rejouées', () => {
      const jeu = ouvrir({ ...options, dataDir: journal });
      try {
        const notice = jeu.call('snapshot').meta.autosave.notice;
        assert.equal(notice.alert, false, notice.text);
        assert.ok(notice.replayed >= 3, 'offre, accord de principe et relance rejoués');
        const dossier = lire(jeu, `S.affairesTransferts.affaires['${achat.id}']`);
        assert.equal(dossier.etape, 4);
        assert.equal(dossier.indemnite, achat.indemnite);
        assert.deepEqual(dossier.echanges, historique);
        assert.equal(jeu.bridge.vm.run(`venteOffre('${offreId}').fee`), relance.fee);
      } finally { jeu.fermer(); }
    });

    await t.test('le profil déjà enregistré permet de résoudre les deux négociations', () => {
      const jeu = ouvrir({ ...options, dataDir: origine });
      try {
        const modele = jeu.call('snapshot');
        assert.equal(modele.meta.recoveryRequired, false, modele.meta.profileError);
        const dossier = modele.clubLife.affairesTransferts.affaires.find(a => a.id === achat.id);
        assert.equal(dossier.etape, 2, 'le vendeur revient avec une demande recevable');
        assert.equal(dossier.club.demandeMin, plafond);
        assert.deepEqual(lire(jeu, `S.affairesTransferts.affaires['${achat.id}'].echanges`), historique);
        const id = { id: achat.id };
        assert.equal(jeu.call('affaire_accepter_demande', id).meta.affaire.indemnite, plafond);
        const { devis } = jeu.call('affaire_devis_contrat', id).meta;
        assert.equal(jeu.call('affaire_contrat', { ...id, salaire: devis.paliers.at(-1).salaire, saisons: devis.saisons[0] }).meta.affaire.etape, 4);
        const avant = jeu.bridge.vm.run('club().cash');
        assert.equal(jeu.call('affaire_signer', id).meta.affaire.statut, 'conclu');
        assert.equal(jeu.bridge.vm.run('club().cash'), avant - plafond, 'un seul débit au prix plafonné');
        const conservee = modele.sales.offers.find(o => o.id === offreId);
        assert.equal(conservee.fee, relance.fee);
        assert.equal(conservee.countered, 5);
        // Décision du directeur, 03/12 : la relance annoncée avant le plafond reste acceptable à son montant.
        assert.equal(conservee.accept.available, true, conservee.accept.reason);
        assert.equal(jeu.call('sale_answer', { offerId: offreId, action: 'decline' }).meta.affaire.statut, 'refuse');
        assert.equal(jeu.bridge.vm.run(`venteOffre('${offreId}') === null`), true);
      } finally { jeu.fermer(); }
    });
  } finally { fs.rmSync(racine, { recursive: true, force: true }); }
});
