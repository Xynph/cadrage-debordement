'use strict';
// Liste « Entre clubs » après un accord conclu (défaut du 11/12/2026) : une négociation de transfert menée à son terme
// (club puis agent, signature) laisse le joueur au vendeur jusqu'au transfert effectif. La ligne ne doit plus le montrer
// disponible ni proposer une nouvelle négociation : elle porte l'accord. Carrière Monde, club 102.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer, jouer } = require('./helpers/carriere-monde.cjs');

test('Entre clubs : un accord conclu n’est plus montré disponible ni renégociable', { timeout: 900000 }, () => {
 const jeu = ouvrir({ testVm: true, hebdomadaire: true });
 try {
  let m = creer(jeu, 102);
  const lire = s => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + s + ')'));
  jeu.bridge.vm.run('S.budgetTransferts.enveloppe=8e6;club().cash=3e7');
  m = jeu.call('save');
  const choisis = lire(`(()=>{const v=budgetTransfertsVue();return nativeSystems.domain('interclubMarket').project().candidates
   .filter(c=>c.available&&!c.clause&&c.fee<=v.disponible*0.8&&c.fee>=100000&&c.fee<=2e6).slice(0,30).map(c=>({id:c.id,sellerId:c.clubId,fee:c.fee}));})()`);
  assert.ok(choisis.length >= 3, 'des joueurs achetables');
  let fait = null;
  for (const c of choisis) {
   let a = jeu.call('affaire_offre', { playerId: c.id, sellerId: c.sellerId, fee: Math.ceil(c.fee * 1.3 / 10000) * 10000 }).meta.affaire;
   if (a.etape === 2) a = jeu.call('affaire_accepter_demande', { id: a.id }).meta.affaire;
   if (a.etape !== 3) continue;
   m = jeu.call('nego_ouvrir', { playerId: c.id, kind: 'recruit', id: a.id });
   m = jeu.call('nego_signer', { cle: 'recruit:' + c.id });
   const af = m.clubLife.affairesTransferts.affaires.find(x => x.id === a.id);
   if (af && af.statut === 'conclu') { fait = c; break; }
  }
  assert.ok(fait, 'un accord conclu');
  assert.ok(lire(`S.clubs[${fait.sellerId}].players.some(p=>p.id===${JSON.stringify(fait.id)})`), 'transfert pas encore effectué');
  // Liste rendue (mémoire de projection comprise) puis liste recalculée : même état.
  const rendue = m.clubLife.interclubMarket.candidates.find(c => c.id === fait.id);
  const neuve = lire(`nativeSystems.domain('interclubMarket').project().candidates.find(c=>c.id===${JSON.stringify(fait.id)})`);
  for (const [nom, ligne] of [['rendue', rendue], ['recalculée', neuve]]) {
   assert.ok(ligne, nom + ' : ligne présente');
   assert.equal(ligne.available, false, nom + ' : plus disponible (' + ligne.reason + ')');
   assert.ok(ligne.pending && ligne.pending.date, nom + ' : l’accord est porté par la ligne (mot « Accord » à l’écran)');
  }
  // Nouvelle négociation refusée dès l'offre au club (avant : acceptée, puis nego_signer « accord déjà conclu »).
  const avant = lire('Object.keys(S.affairesTransferts.affaires).length');
  assert.throws(() => jeu.call('affaire_offre', { playerId: fait.id, sellerId: fait.sellerId, fee: fait.fee * 2 }), /accord déjà conclu pour ce joueur/);
  assert.equal(lire('Object.keys(S.affairesTransferts.affaires).length'), avant, 'aucune nouvelle affaire ouverte');
  // Semaine suivante (liste mémorisée) : toujours l'accord.
  m = jouer(jeu, m, 1);
  const apres = m.clubLife.interclubMarket.candidates.find(c => c.id === fait.id);
  assert.ok(apres && apres.available === false && apres.pending, 'semaine suivante : accord toujours affiché');
 } finally { jeu.fermer(); }
});
