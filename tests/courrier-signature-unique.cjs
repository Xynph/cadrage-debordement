'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

test('Une signature est annoncée une seule fois après la purge des courriers', () => {
  const options = { testVm: true, deferredCommits: true };
  const jeu = ouvrir(options);
  let recharge;
  try {
    creer(jeu);
    // Joueur libre cher : au club 102 ils refusent tous de venir (vedettes-petits-clubs.cjs) ; refus hors sujet ici.
    jeu.bridge.vm.run("vedetteRefus=()=>''");
    jeu.bridge.vm.run('club().cash=3e7;budgetTransfertsEtat(true).enveloppe=8e6');
    const cible = jeu.call('snapshot').market.find(p => p.available && p.agent && p.salary >= 3000);
    assert.ok(cible, 'joueur libre disponible');
    const devis = jeu.call('affaire_devis_contrat', { playerId: cible.id }).meta.devis;
    const { salaire, saisons } = devis.agent.demande;
    const offre = jeu.call('affaire_contrat', { playerId: cible.id, salaire: Math.max(salaire, devis.paliers[0].salaire), saisons }).meta.affaire;
    assert.equal(offre.etape, 4, 'accord de principe');
    const affaire = jeu.call('affaire_signer', { id: offre.id }).meta.affaire;
    assert.equal(affaire.statut, 'conclu');
    const id = JSON.stringify(affaire.id);
    const recevoir = (vm, decalage) => JSON.parse(vm.run(`JSON.stringify((() => {
      const date = new Date(Date.parse(${JSON.stringify(affaire.conclu)} + 'T00:00:00Z') + ${decalage} * 86400000).toISOString().slice(0, 10);
      nativeSystems.domain('clubMail').recevoir(S, date);
      return S.clubMail.mails.filter(m => m.type === 'affaire_signature_libre' && m.affaire === ${id}).map(m => m.id);
    })())`));
    recevoir(jeu.bridge.vm, 1);
    const originaux = recevoir(jeu.bridge.vm, 2);
    assert.equal(originaux.length, 1, 'première annonce reçue');
    const horizon = require('../native/engine/club-mail.json').cadence.memoire;
    const boite = jeu.bridge.vm.run('JSON.stringify(S.clubMail)');
    const cle = JSON.stringify('affaire_signature_libre:sig:' + affaire.id);
    assert.deepEqual(recevoir(jeu.bridge.vm, 3 + horizon), originaux, 'premier jour après la purge');
    assert.equal(jeu.bridge.vm.run(`Object.hasOwn(S.clubMail.sent, ${cle})`), false, 'la purge ordinaire a toujours lieu');
    assert.deepEqual(recevoir(jeu.bridge.vm, 4 + horizon), originaux, 'la purge ne redéclenche pas la signature');

    // Ancienne sauvegarde après cinq mois : l’annonce est encore dans la boîte et sa clé a déjà été élaguée.
    jeu.bridge.vm.run(`S.clubMail = JSON.parse(${JSON.stringify(boite)});
      delete S.clubMail.sent[${cle}]; delete S.clubMail.memo.signatures;
      S.clubMail.last = CDWorldCareer.calendarToday(S);`);
    jeu.call('save');
    jeu.bridge.close();
    recharge = ouvrir({ ...options, dataDir: jeu.dataDir });
    recharge.call('snapshot');
    const vm = recharge.bridge.vm;
    assert.equal(vm.run(`S.clubMail.memo.signatures === undefined && !Object.hasOwn(S.clubMail.sent, ${cle})`), true, 'la sauvegarde relue ne contient que la lettre');
    assert.deepEqual(recevoir(vm, 3 + horizon), originaux, 'une ancienne lettre suffit à restituer sa trace d’envoi');
    // La boîte est bornée. L’annonce peut ensuite quitter la boîte alors que l’affaire reste consultable.
    vm.run(`S.clubMail.mails = S.clubMail.mails.filter(m => m.id !== ${JSON.stringify(originaux[0])})`);
    assert.deepEqual(recevoir(vm, 4 + horizon), [], 'aucun doublon sans la lettre visible');
    assert.deepEqual(recevoir(vm, 5 + horizon), [], 'la trace survit aussi à la purge suivante');
  } finally {
    recharge?.fermer();
    jeu.fermer();
  }
});
