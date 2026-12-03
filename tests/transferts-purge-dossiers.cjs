'use strict';
const assert = require('node:assert/strict');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const { gardeAffaires } = require('../native/engine/affaires-transferts.json');

const jeu = ouvrir({ testVm: true, deferredCommits: true, leanModel: true });
let reprise;
try {
  creer(jeu);
  const { run } = jeu.bridge.vm;
  const lire = source => JSON.parse(run('JSON.stringify(' + source + ')'));
  const ventes = ['refus', 'retrait', 'vente'];
  run(`(() => {
    club().cash = 30e6;
    budgetTransfertsEtat(true).enveloppe = 8e6;
    const joueurs = club().players.filter(p => p.dev && !venteRaisonListe(p) && !venteGarde(p));
    const clubs = S.clubs.filter(c => c.id !== S.club && calIASuivante(c).places > 0);
    S.economy.offers = ${JSON.stringify(ventes)}.map((id, i) => {
      const p = joueurs[i], acheteur = clubs[i];
      acheteur.cash = Math.max(acheteur.cash, 3e6);
      return { id, playerId: p.id, buyer: acheteur.id, fee: 10000, expires: S.economy.week + 1 };
    });
    const courrier = nativeSystems.domain('clubMail'), date = Date.parse(venteJour() + 'T00:00:00Z');
    for (let j = 1; j <= 30; j++) {
      courrier.recevoir(S, new Date(date + j * 86400000).toISOString().slice(0, 10));
      if (S.economy.offers.every(o => S.clubMail.mails.some(m => m.affaire === 'v:' + o.id))) break;
    }
    S.clubs[venteOffre('retrait').buyer].cash = 10000;
  })()`);
  assert.deepEqual(lire("S.clubMail.mails.filter(m => m.type === 'offre_transfert').map(m => m.affaire).sort()"),
    ventes.map(id => 'v:' + id).sort(), 'les trois lettres ont été distribuées');
  jeu.call('sale_answer', { offerId: 'refus', action: 'decline' });
  assert.equal(jeu.call('sale_answer', { offerId: 'retrait', action: 'counter', percent: 5 }).meta.saleAnswer.raised, false);
  assert.equal(jeu.call('sale_answer', { offerId: 'vente', action: 'accept', confirmed: true }).meta.saleAnswer.deferred, true);
  const achat = lire(`(() => {
    const im = nativeSystems.domain('interclubMarket'), affaires = nativeSystems.domain('affairesTransferts');
    const p = im.project().candidates.find(p => p.available && !p.clause && p.salary >= 2000);
    const args = { playerId: p.id, sellerId: p.clubId }, fee = im.devisVendeur(p.id, p.clubId).fee;
    const { id } = affaires.execute('affaire_offre', { ...args, fee }).affaire;
    const { salaire, saisons } = affaires.execute('affaire_devis_contrat', { id }).devis.agent.demande;
    affaires.execute('affaire_contrat', { id, salaire, saisons });
    const { interclubTransfer } = affaires.execute('affaire_signer', { id });
    return { args, id, differe: interclubTransfer.deferred };
  })()`);
  assert.equal(achat.differe, true);
  const details = (vm, ids) => {
    const lignes = JSON.parse(vm.run("JSON.stringify(nativeSystems.domain('affairesTransferts').project().affaires)"));
    return ids.map(id => {
      const a = lignes.find(d => d.id === id);
      return a ? { id, statut: a.statut, echanges: a.echanges, accord: a.accord } : null;
    });
  };
  const ids = ventes.map(id => 'v:' + id);
  const avant = details(jeu.bridge.vm, ids);
  assert.deepEqual(avant.map(a => a.statut), ['refuse', 'refuse', 'conclu']);
  function purger(numero) {
    // Historique rempli de refus antérieurs. La réponse suivante déclenche la purge ordinaire.
    run(`(() => {
      const dossiers = S.affairesTransferts.affaires, ancien = Object.values(dossiers).find(a => a.statut === 'refuse');
      for (let i = 0; i < ${gardeAffaires}; i++) {
        const offerId = 'remplissage-${numero}-' + i, id = 'v:' + offerId;
        dossiers[id] = { ...ancien, id, offerId };
      }
      const p = club().players.find(x => x.dev), acheteur = S.clubs.find(c => c.id !== S.club);
      S.economy.offers.push({ id: 'suivante-${numero}', playerId: p.id, buyer: acheteur.id, fee: 10000, expires: S.economy.week });
    })()`);
    jeu.call('sale_answer', { offerId: 'suivante-' + numero, action: 'decline' });
  }
  purger(0);
  assert.equal(run('Object.keys(S.affairesTransferts.affaires).length'), gardeAffaires);
  assert.deepEqual({
    lettres: details(jeu.bridge.vm, ids).map(a => a?.statut),
    ventesEtAchatsEnAttente: lire(`['v:vente', ${JSON.stringify(achat.id)}].map(id => !!S.affairesTransferts.affaires[id])`),
  }, { lettres: ['refuse', 'refuse', 'conclu'], ventesEtAchatsEnAttente: [true, true] });
  assert.equal(jeu.call('affaire_devis', achat.args).meta.affaire.id, achat.id);
  assert.equal(run("venteExecuterAccords('ventes')"), 1);
  purger(1);
  assert.equal(run("Object.hasOwn(S.affairesTransferts.affaires, 'v:vente')"), false);
  jeu.call('save');
  jeu.bridge.close();
  reprise = ouvrir({ dataDir: jeu.dataDir, testVm: true, leanModel: true });
  reprise.call('snapshot');
  assert.deepEqual(details(reprise.bridge.vm, ids), avant, 'les lettres restituent refus, retrait, prix et crédit après reprise');
  console.log('Purge : refus, retrait et vente conservés avec les lettres, achat et vente en attente protégés.');
} finally {
  reprise?.fermer();
  jeu.fermer();
}
