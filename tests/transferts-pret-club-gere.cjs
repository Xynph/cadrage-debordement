'use strict';
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

test('Un club hôte ne peut ni proposer ni vendre le joueur prêté par un autre club géré', async t => {
 const jeu = ouvrir({ testVm: true, hebdomadaire: true, rapide: true });
 try {
  creer(jeu);
  const vm = jeu.bridge.vm;
  const res = JSON.parse(vm.run(`JSON.stringify((()=>{
   const marche = nativeSystems.domain('interclubMarket');
   const affaires = nativeSystems.domain('affairesTransferts');
   club().cash = 30e6;
   S.budgetTransferts.enveloppe = 8e6;
   const cible = marche.project().candidates.find(p => p.age <= 21 && p.available && !p.clause);
   if (!cible) throw Error('Aucun jeune achetable pour le scénario.');
   const args = { playerId: cible.id, sellerId: cible.clubId };
   const home = S.clubs.find(c => c.id !== S.club && c.id !== cible.clubId);
   const { affaire } = affaires.execute('affaire_offre', {...args, fee: cible.fee});
   const contrat = affaires.execute('affaire_devis_contrat', {id: affaire.id}).devis;
   const accord = affaires.execute('affaire_contrat', {
    id: affaire.id, salaire: contrat.paliers.at(-1).salaire, saisons: contrat.saisons[0]
   }).affaire;
   if (accord.etape !== 4) throw Error('Accord de principe attendu avant le prêt.');
   // Reproduit la représentation d'un prêt : joueur dans l'effectif de l'hôte,
   // et propriété conservée par un autre club dans le registre des directions.
   S.clubDirections.loans.push({ playerId: cible.id, from: home.id, to: cible.clubId, until: S.season });
   const caisse = () => [club().cash, S.clubs[cible.clubId].cash, home.cash];
   const avant = caisse(), projection = marche.project().candidates.find(p => p.id === cible.id);
   const refus = (command, payload) => {
    try { affaires.execute(command, payload); return ''; }
    catch (e) { return e.message; }
   };
   const devis = refus('affaire_devis', args);
   const signature = refus('affaire_signer', { id: accord.id });
   return { projection, devis, signature, avant, apres: caisse(), pending: !!calAccordAchat(cible.id) };
  })())`));
  await t.test('devis bloqué dès le marché', () => {
   assert.equal(res.projection.available, false);
   assert.match(res.projection.releaseReason, /prêt/u);
   assert.match(res.devis, /prêt/u);
  });
  await t.test('signature revérifiée sans débit ni accord', () => {
   assert.match(res.signature, /prêt/u);
   assert.deepEqual(res.apres, res.avant);
   assert.equal(res.pending, false);
  });
 } finally { jeu.fermer(); }
});
