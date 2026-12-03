'use strict';
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

test('Le plafond d’indemnité s’applique aux achats et aux ventes en mode Monde', async t => {
 const jeu = ouvrir({ testVm: true, hebdomadaire: true, rapide: true });
 try {
  creer(jeu);
  const res = JSON.parse(jeu.bridge.vm.run(`JSON.stringify((()=>{
   const marche = nativeSystems.domain('interclubMarket'), affaires = nativeSystems.domain('affairesTransferts');
   club().cash = 30e6;
   S.budgetTransferts.enveloppe = 8e6;
   const [cible, sousClause] = marche.project().candidates.filter(p => p.available && !p.clause && p.age <= 25);
   const joueur = S.clubs[cible.clubId].players.find(p => p.id === cible.id);
   joueur.salary = 1000;
   joueur.contractEnd = S.season + 1;
   const args = { playerId: joueur.id, sellerId: cible.clubId }, plafondAchat = calIndemnite(joueur, 1e9);
   const devis = affaires.execute('affaire_devis', args).devis;
   const resultat = fn => {
    try { return { valeur: fn(), erreur: '' }; }
    catch (e) { return { erreur: e.message }; }
   };
   const tropHaut = affaires.execute('affaire_devis', args).devis.paliers.at(-1).fee;
   const excessif = Math.max(plafondAchat + 1, tropHaut);
   const offreTropHaute = resultat(() => affaires.execute('affaire_offre', {...args, fee: excessif})).erreur;
   if (!offreTropHaute) { delete S.affairesTransferts; }
   const { affaire } = affaires.execute('affaire_offre', {...args, fee: plafondAchat});
   const contrat = affaires.execute('affaire_devis_contrat', {id: affaire.id}).devis;
   const accord = affaires.execute('affaire_contrat', {
    id: affaire.id, salaire: contrat.paliers.at(-1).salaire, saisons: contrat.saisons[0]
   }).affaire;
   if (accord.etape !== 4) throw Error('Accord de principe attendu.');
   // Accord non signé d'une ancienne sauvegarde, au prix excessif d'un ancien palier.
   S.affairesTransferts.affaires[accord.id].indemnite = excessif;
   delete S.affairesTransferts.affaires[accord.id].acheteurId;
   const caisseAvant = club().cash;
   const signature = resultat(() => affaires.execute('affaire_signer', {id: accord.id})).erreur;
   const caisseApres = club().cash;
   const contratClause = S.clubs[sousClause.clubId].players.find(p => p.id === sousClause.id);
   const montantClause = calIndemnite(contratClause, 1e9) + 40000;
   contratClause.clauseLiberatoire = {niveau: 'haute', montant: montantClause, saison: S.season,
    fin: contratClause.contractEnd, club: sousClause.clubId};
   const clause = resultat(() => marche.conclure({playerId: sousClause.id, sellerId: sousClause.clubId,
    fee: montantClause, salary: sousClause.salary, years: 1}));

   const p = club().players.find(p => !venteGarde(p) && !calRaisonRetraite(p) && p.contractEnd > S.season);
   p.salary = 2000;
   p.contractEnd = S.season + 1;
   const acheteur = S.clubs.find(c => c.id !== S.club && professionalPlaces(c) > 0 && calIASuivante(c).places > 0);
   acheteur.cash = 30e6;
   const plafondVente = calIndemnite(p, 1e9), offerId = 'test-plafond-indemnite';
   S.economy.offers = [{id: offerId, playerId: p.id, buyer: acheteur.id, fee: plafondVente, expires: S.economy.week + 1}];
   const relance = venteRepondre({offerId, action: 'counter', percent: 5}).saleAnswer;
   S.economy.offers = [{id: offerId, playerId: p.id, buyer: acheteur.id,
    fee: nativeVenteJoueurs.relance(plafondVente, 5), expires: S.economy.week + 1, countered: 5}];
   const acceptation = resultat(() => venteRepondre({offerId, action: 'accept', confirmed: true})).erreur;
   return { devis, plafondAchat, offreTropHaute, signature, caisseAvant, caisseApres, montantClause, clause,
    relance, acceptation };
  })())`));
  await t.test('devis d’achat borné par le salaire repris', () => {
   assert.equal(res.plafondAchat, 52000);
   assert.ok(res.devis.paliers.every(p => p.fee <= res.plafondAchat), JSON.stringify(res.devis.paliers));
  });
  await t.test('offre et signature d’achat trop hautes refusées sans débit', () => {
   assert.match(res.offreTropHaute, /plafond.*indemnit/iu);
   assert.match(res.signature, /plafond.*indemnit/iu);
   assert.equal(res.caisseApres, res.caisseAvant);
  });
  await t.test('la clause explicite reste payable à son montant', () => {
   assert.equal(res.clause.erreur, '');
   assert.equal(res.clause.valeur.interclubTransfer.fee, res.montantClause);
  });
  await t.test('la relance excessive retire l’offre et une ancienne offre trop haute est refusée', () => {
   assert.equal(res.relance.raised, false);
   assert.match(res.acceptation, /plafond.*indemnit/iu);
  });
 } finally { jeu.fermer(); }
});
