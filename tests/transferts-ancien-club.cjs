'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

test('Un accord de principe d’une ancienne sauvegarde reste au club qui l’a négocié', async t => {
 const dataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-transferts-mobilite-'));
 const options = { testVm: true, leanModel: true, hebdomadaire: true, dataDir };
 let jeu = ouvrir(options);
 try {
  creer(jeu);
  const { id, acheteurId, club, sellerId } = JSON.parse(jeu.bridge.vm.run(`JSON.stringify((()=>{
   if (!managerMobilityEnable()) throw Error('Mobilité indisponible.');
   club().cash = 30e6;
   S.budgetTransferts.enveloppe = 8e6;
   const marche = nativeSystems.domain('interclubMarket'), affaires = nativeSystems.domain('affairesTransferts');
   const cible = marche.project().candidates.find(p => p.available && !p.clause && p.contractEnd > S.season + 1);
   const { affaire } = affaires.execute('affaire_offre', {
    playerId: cible.id, sellerId: cible.clubId, fee: cible.fee
   });
   const contrat = affaires.execute('affaire_devis_contrat', { id: affaire.id }).devis;
   const accord = affaires.execute('affaire_contrat', {
    id: affaire.id, salaire: contrat.paliers.at(-1).salaire, saisons: contrat.saisons[0]
   }).affaire;
   if (accord.etape !== 4) throw Error('Accord de principe attendu.');
   const acheteurId = S.affairesTransferts.affaires[accord.id].acheteurId;
   delete S.affairesTransferts.affaires[accord.id].acheteurId;
   return { id: accord.id, acheteurId, club: S.club, sellerId: cible.clubId };
  })())`));
  jeu.call('save');
  jeu.fermer();
  jeu = ouvrir(options);
  const reprise = jeu.call('snapshot');
  assert.equal(reprise.meta.profileError, '');
  const affaireReprise = reprise.clubLife.affairesTransferts.affaires.find(a => a.id === id);
  assert.equal(affaireReprise.statut, 'a_traiter');
  assert.equal(affaireReprise.etape, 4);

  const apres = JSON.parse(jeu.bridge.vm.run(`JSON.stringify((()=>{
   const id = ${JSON.stringify(id)}, sellerId = ${sellerId}, affaires = nativeSystems.domain('affairesTransferts');
   // Amène l’état à l’appel de la prise de poste, sans rejouer les rencontres de l’ancienne saison.
   const cible = S.clubs.find(c => c.id !== S.club && c.id !== sellerId
    && CDWorldCareer.leagueId(S, c.id) !== 'guest' && calIASuivante(c).places > 1);
   if (!cible) throw Error('Aucun nouveau club pour le scénario.');
   const offerId = 'job-' + S.season + '-' + cible.id, coachChanges = worldClub(cible.id).coachChanges;
   S.managerMobility.applications.push({ id: offerId });
   S.managerMobility.pending = { offerId, fromClub: S.club, toClub: cible.id, season: S.season, coachChanges };
   S.season++; S.round = 0;
   if (!managerMobilityOnSeasonStart()) throw Error('Prise de poste non effectuée.');
   if (S.club !== cible.id) throw Error('Le manager n’a pas changé de club.');
   club().cash = 30e6;
   budgetTransfertsEtat(true).enveloppe = 8e6;
   const a = S.affairesTransferts.affaires[id];
   const avant = club().cash, statut = affaires.project().affaires.find(x => x.id === id)?.statut;
   let erreur = '';
   try { affaires.execute('affaire_signer', { id }); }
   catch (e) { erreur = e.message; }
   return { statut, erreur, avant, caisse: club().cash, accord: !!calAccordAchat(a.playerId) };
  })())`));
  await t.test('l’achat est lié au club qui a ouvert le dossier', () => {
   assert.equal(acheteurId, club);
  });
  await t.test('le dossier ancien chargé est fermé après la prise de poste', () => {
   assert.equal(apres.statut, 'abandonne');
  });
  await t.test('signer ce dossier ne dépense aucune somme du nouveau club', () => {
   assert.match(apres.erreur, /dossier ouvert dans un autre club/u);
   assert.equal(apres.caisse, apres.avant);
   assert.equal(apres.accord, false);
  });
 } finally {
  jeu.fermer();
  fs.rmSync(dataDir, { recursive: true, force: true });
 }
});
