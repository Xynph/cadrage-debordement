'use strict';
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const { boite, memoire } = require('../native/engine/club-mail.json').cadence;

test('Une ancienne boîte dont la lettre et la clé ont été purgées ne réannonce pas une signature', () => {
  const jeu = ouvrir({ testVm: true, hebdomadaire: true, deferredCommits: true });
  try {
    creer(jeu);
    const vm = jeu.bridge.vm;
    // Joueur libre cher : au club géré ici il refuse de venir (vedettes-petits-clubs.cjs) ; hors sujet, neutralisé.
    vm.run("vedetteRefus = () => ''");
    vm.run('club().cash = 30e6; budgetTransfertsEtat(true).enveloppe = 8e6');
    const cible = jeu.call('snapshot').market.find(p => p.available && p.agent && p.salary >= 3000);
    const { demande } = jeu.call('affaire_devis_contrat', { playerId: cible.id }).meta.devis.agent;
    const accord = jeu.call('affaire_contrat', { playerId: cible.id, ...demande }).meta.affaire;
    const signe = jeu.call('affaire_signer', { id: accord.id }).meta.affaire;
    const cle = 'affaire_signature_libre:sig:' + signe.id;
    const recevoir = jours => {
      const date = new Date(Date.parse(signe.conclu) + jours * 86400000).toISOString().slice(0, 10);
      vm.run(`nativeSystems.domain('clubMail').recevoir(S, ${JSON.stringify(date)})`);
    };
    const lettres = () => vm.run(`S.clubMail.mails.filter(m => m.type === 'affaire_signature_libre' && m.affaire === ${JSON.stringify(signe.id)}).length`);
    recevoir(1);
    recevoir(2);
    assert.equal(lettres(), 1);
    // Remplit la boîte avec de la correspondance ultérieure. Le moteur lui-même évince la lettre et sa clé.
    vm.run(`{
      const st = S.clubMail, exemple = st.mails.find(m => !m.affaire && m.status === 'info');
      for (let i = 0; i < ${boite}; i++) st.mails.push({ ...exemple, id: 'mail-' + (++st.seq), status: 'info' });
    }`);
    recevoir(memoire + 4);
    assert.equal(lettres(), 0);
    assert.equal(vm.run(`Object.hasOwn(S.clubMail.sent, ${JSON.stringify(cle)})`), false);
    // Format du courrier avant l’introduction de memo.signatures. Les deux purges étaient déjà sur disque.
    vm.run('delete S.clubMail.memo.signatures');
    recevoir(memoire + 5);
    recevoir(memoire + 6);
    assert.equal(lettres(), 0, 'la signature ancienne a déjà été annoncée');
  } finally { jeu.fermer(); }
});
