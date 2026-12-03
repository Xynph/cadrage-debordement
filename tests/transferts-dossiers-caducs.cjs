'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

function outils(jeu) {
 const { run } = jeu.bridge.vm;
 const lire = expression => JSON.parse(run(`JSON.stringify(${expression})`));
 const commande = (nom, charge) => lire(`nativeSystems.domain('affairesTransferts').execute(${JSON.stringify(nom)},${JSON.stringify(charge)})`);
 const candidats = n => lire(`(()=>{const d=nativeSystems.domain('interclubMarket');return d.project().candidates
  .filter(c=>c.available&&!c.releaseReason&&!c.clause&&c.salary>=2000).slice(0,${n})
  .map(c=>({playerId:c.id,sellerId:c.clubId,fee:d.devisVendeur(c.id,c.clubId).fee}));})()`);
 const accord = p => {
  const { affaire } = commande('affaire_offre', p);
  assert.equal(affaire.etape, 3);
  const { salaire, saisons } = commande('affaire_devis_contrat', { id: affaire.id }).devis.agent.demande;
  const signature = commande('affaire_contrat', { id: affaire.id, salaire, saisons }).affaire;
  assert.equal(signature.etape, 4);
  return signature.id;
 };
 return { run, lire, candidats, accord };
}

test('Monde : dossiers clos après une retraite, une fin de contrat et un départ libre', () => {
 const jeu = ouvrir({ testVm: true, hebdomadaire: true, leanModel: true });
 let reprise;
 try {
  creer(jeu);
  const { run, lire, candidats, accord } = outils(jeu);
  run('club().cash=3e7;budgetTransfertsEtat(true).enveloppe=8e6');
  const offres = candidats(4);
  assert.equal(offres.length, 4);
  const dossiers = offres.map(accord);
  const [retraite, echeance, libre, valide] = offres.map(p => `S.clubs[${p.sellerId}].players.find(x=>x.id===${JSON.stringify(p.playerId)})`);
  run(`(()=>{
   const p=${retraite}, q=${echeance}, l=${libre};
   for(const a of Object.values(S.affairesTransferts.affaires))delete a.acheteurId;
   p.dev.annonceRetraite=S.season;p.dev.retireAge=p.age+1;
   q.contractEnd=S.season;
   S.clubs[${offres[2].sellerId}].players=S.clubs[${offres[2].sellerId}].players.filter(x=>x!==l);
   l.contractEnd=null;l.price=Math.round(l.salary*2/1000)*1000;S.economy.freeAgents.push(l);
  })()`);
  assert.ok(lire(`!!calRaisonRetraite(${retraite}) && ${echeance}.contractEnd===S.season && !${libre} && !!${valide}`));
  jeu.call('save');
  jeu.bridge.close();
  reprise = ouvrir({ dataDir: jeu.dataDir, testVm: true, hebdomadaire: true });
  const affaires = () => reprise.call('snapshot').clubLife.affairesTransferts.affaires;
  const trouve = (liste, id) => liste.find(a => a.id === id);
  const vue = affaires();
  assert.deepEqual(dossiers.map(id => trouve(vue, id)?.statut), ['abandonne', 'abandonne', 'abandonne', 'a_traiter'],
   'Les dossiers caducs sont fermés, le dossier encore valide reste à signer');
  for (const id of dossiers.slice(0, 3)) assert.equal(reprise.brut('affaire_signer', { id }).ok, false);
  assert.equal(trouve(vue, dossiers[3])?.statut, 'a_traiter');
  assert.equal(reprise.call('affaire_signer', { id: dossiers[3] }).meta.affaire.statut, 'conclu');
 } finally {
  reprise?.fermer();
  jeu.fermer();
 }
});

test('Monde : une nouvelle approche rend le dossier déjà signé, sans deuxième accord', () => {
 const jeu = ouvrir({ testVm: true, hebdomadaire: true, leanModel: true });
 try {
  creer(jeu);
  const { run, lire, candidats, accord } = outils(jeu);
  run('club().cash=3e7;budgetTransfertsEtat(true).enveloppe=8e6');
  const [offre] = candidats(1);
  assert.ok(offre);
  const id = accord(offre);
  const signe = jeu.call('affaire_signer', { id }).meta.affaire;
  assert.equal(signe.statut, 'conclu');
  assert.equal(signe.bilan.etat, 'attente');
  const finances = () => lire('({cash:club().cash,depense:S.budgetTransferts.depense,n:S.venteJoueurs.accords.length})');
  const avant = finances();
  const { playerId, sellerId } = offre;
  for (const [commande, payload] of [['affaire_devis', { playerId, sellerId }], ['affaire_offre', offre]]) {
   const m = jeu.call(commande, payload);
   assert.equal(m.meta.affaire?.id, signe.id, 'Rend le dossier signé lorsque le manager approche à nouveau le joueur');
   assert.equal(m.meta.affaire.statut, 'conclu');
   assert.equal(m.meta.affaire.accordEnAttente, true);
   assert.equal(m.clubLife.affairesTransferts.affaires.filter(a => a.playerId === playerId).length, 1);
  }
  assert.deepEqual(finances(), avant);
 } finally { jeu.fermer(); }
});
