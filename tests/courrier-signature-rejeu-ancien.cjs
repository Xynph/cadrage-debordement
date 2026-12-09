'use strict';
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

// Journée d'un journal écrit avant le lot : l'ancien moteur réannonçait une signature dont la trace d'envoi avait été
// élaguée. Le rejeu doit produire la même lettre, sinon les numéros des courriers suivants se décalent et une réponse
// déjà donnée vise un autre courrier.
test('Rejeu d’une ancienne journée : la signature est réannoncée comme sur l’ancien moteur', () => {
  const jeu = ouvrir({ testVm: true, deferredCommits: true });
  try {
    creer(jeu);
    // Joueur libre cher : au club 102 ils refusent tous de venir (vedettes-petits-clubs.cjs) ; refus hors sujet ici.
    jeu.bridge.vm.run("vedetteRefus=()=>''");
    const { run } = jeu.bridge.vm;
    run('club().cash=3e7;budgetTransfertsEtat(true).enveloppe=8e6');
    const cible = jeu.call('snapshot').market.find(p => p.available && p.agent && p.salary >= 3000);
    const devis = jeu.call('affaire_devis_contrat', { playerId: cible.id }).meta.devis;
    const { salaire, saisons } = devis.agent.demande;
    const offre = jeu.call('affaire_contrat', { playerId: cible.id, salaire: Math.max(salaire, devis.paliers[0].salaire), saisons }).meta.affaire;
    const affaire = jeu.call('affaire_signer', { id: offre.id }).meta.affaire;
    const id = JSON.stringify(affaire.id), cle = JSON.stringify('affaire_signature_libre:sig:' + affaire.id);
    const recevoir = (decalage, rejeu = false) => JSON.parse(run(`JSON.stringify((() => {
      const date = new Date(Date.parse(${JSON.stringify(affaire.conclu)} + 'T00:00:00Z') + ${decalage} * 86400000).toISOString().slice(0, 10);
      globalThis.nativeRejeuAncienneCloture = ${rejeu};
      try { nativeSystems.domain('clubMail').recevoir(S, date); } finally { globalThis.nativeRejeuAncienneCloture = false; }
      return S.clubMail.mails.filter(m => m.type === 'affaire_signature_libre' && m.affaire === ${id}).map(m => m.id);
    })())`));
    recevoir(1);
    const originaux = recevoir(2);
    assert.equal(originaux.length, 1, 'première annonce reçue');
    // Boîte de l'ancien moteur : la lettre est encore là, sa clé d'envoi a été élaguée, pas de mémoire des signatures.
    run(`delete S.clubMail.sent[${cle}]; delete S.clubMail.memo.signatures;`);
    const rejouees = recevoir(3, true);
    assert.equal(rejouees.length, 2, 'ancienne journée : la signature est réannoncée');
    assert.equal(run('S.clubMail.memo.signatures === undefined'), true, 'boîte laissée au format de l’ancien moteur');
  } finally { jeu.fermer(); }
});
