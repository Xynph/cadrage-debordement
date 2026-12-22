'use strict';
const assert = require('node:assert/strict');
const { test } = require('node:test');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { ouvrir, creer, jusquAuMatch, jouerLeMatch } = require('./helpers/carriere-monde.cjs');

const lire = (jeu, expression) => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + expression + ')'));
const affaire = (model, id) => model.clubLife.affairesTransferts.affaires.find(a => a.id === id);
const vue = (jeu, id) => affaire(jeu.call('snapshot'), id).bilan;

function signerLibre(jeu, model) {
 const liste = model.market.filter(p => p.contract?.recruitable !== false);
 for (const joueur of liste) {
  const demande = { playerId: joueur.id, role: 'rotation' };
  const devis = jeu.brut('affaire_devis_contrat', demande).model?.meta?.devis;
  if (!devis || devis.refus.length) continue;
  const { salaire, saisons } = devis.agent.demande;
  const offre = jeu.call('affaire_contrat', { ...demande, salaire, saisons }).meta.affaire;
  return jeu.call('affaire_signer', { id: offre.id }).meta.affaire;
 }
 assert.fail('Le marché Monde doit proposer un joueur libre recruté en rotation.');
}

function signerInterclub(jeu) {
 // Depuis l'écart de 5 points (20/12/2026), les joueurs de 300 k€ et plus refusent un petit club (vedettes-petits-clubs.cjs) :
 // refus hors du sujet du bilan, neutralisé.
 jeu.bridge.vm.run("vedetteRefus=()=>'';S.budgetTransferts.enveloppe=8e6;club().cash=3e7");
 const c = lire(jeu, `nativeSystems.domain('interclubMarket').project().candidates
  .find(x=>!x.releaseReason&&x.reason!=='Il vise un club plus ambitieux'&&!x.clause&&x.fee>=300000&&x.fee<=2000000)`);
 assert.ok(c, 'candidat entre clubs');
 const fee = lire(jeu, `nativeSystems.domain('interclubMarket').devisVendeur(${JSON.stringify(c.id)},${c.clubId}).plancher`);
 const offre = jeu.call('affaire_offre', { playerId: c.id, sellerId: c.clubId, fee }).meta.affaire;
 assert.equal(offre.etape, 3);
 // Montant et durée seuls, comme l'écran : la demande du devis porte aussi l'indication « hors » (#1570), refusée par la commande.
 const { salaire, saisons } = jeu.call('affaire_devis_contrat', { id: offre.id }).meta.devis.agent.demande;
 assert.equal(jeu.call('affaire_contrat', { id: offre.id, salaire, saisons }).meta.affaire.etape, 4);
 return jeu.call('affaire_signer', { id: offre.id }).meta.affaire;
}

test('Monde : signature libre, usage vérifié, indisponibilité, sauvegarde ancienne et reprise', { timeout: 180000 }, () => {
 const dataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-bilan-recrue-'));
 const ouvrirProfil = () => ouvrir({ testVm: true, hebdomadaire: true, dataDir });
 let jeu = ouvrirProfil();
 try {
  const signee = signerLibre(jeu, creer(jeu));
  const { id, playerId } = signee, p = JSON.stringify(playerId);
  const premier = vue(jeu, id);
  assert.equal(premier.etat, 'recul');
  assert.equal(premier.role, 'rotation');
  assert.equal(premier.poste, signee.joueur.poste);
  assert.equal(premier.indemnite, signee.accord.indemnite);
  assert.equal(premier.salaire, signee.accord.salaire);
  assert.equal(premier.minutes, null, 'aucune feuille terminée à la signature');
  assert.match(premier.arrivee, /^\d{4}-\d{2}-\d{2}$/);

  jusquAuMatch(jeu, jeu.call('snapshot'));
  jeu.bridge.vm.run(`(()=>{const p=player(${p});p.injury=0;S.trained=true;S.manager.delegation.matchLineup=false;
   const souhaits=POS.map((_,i)=>i===POS.findIndex((_,j)=>slotEligible(p,j))?p.id:null);
   const feuille=buildSheet(club(),souhaits);S.lineup=feuille.lineup;S.reserves=feuille.bench;})()`);
  const model = jouerLeMatch(jeu, jeu.call('snapshot'));
  const suivi = affaire(model, id).bilan;
  assert.equal(suivi.rencontres, 1);
  const feuille = lire(jeu, `S.matchNotes?.detail?.[${p}]?.at(-1)??null`);
  assert.ok(feuille?.[3] > 0, 'la recrue figure dans la feuille réellement jouée');
  assert.equal(suivi.minutes, feuille[3]);
  assert.equal(suivi.titularisations, 1);
  assert.equal(suivi.faitsMatchs, 1);
  const indices = { essais: 5, plaquages: 6, metres: 7, passes: 10, franchissements: 11, offloads: 14, recuperations: 15, points: 17 };
  assert.equal(Object.keys(suivi.faits).length, 2);
  for (const [fait, valeur] of Object.entries(suivi.faits)) assert.equal(valeur, feuille[indices[fait]]);

  jusquAuMatch(jeu, model);
  jeu.bridge.vm.run(`player(${p}).injury=4;S.trained=true`);
  const matchSansRecrue = jouerLeMatch(jeu, jeu.call('snapshot'));
  const joueSansElle = affaire(matchSansRecrue, id).bilan;
  assert.equal(joueSansElle.rencontres, 2);
  assert.equal(joueSansElle.apparitions, 1);
  assert.equal(joueSansElle.titularisations, 1);
  assert.equal(joueSansElle.minutes, suivi.minutes);
  const blesse = vue(jeu, id);
  assert.equal(blesse.indisponibilite, 'blesse');
  assert.equal(blesse.minutes, suivi.minutes);
  jeu.call('save');
  jeu.fermer();
  jeu = ouvrirProfil();
  assert.deepEqual(vue(jeu, id), blesse);
  jeu.bridge.vm.run(`delete S.affairesTransferts.affaires[${JSON.stringify(id)}].suiviRecrue`);
  jeu.call('save');
  jeu.fermer();
  jeu = ouvrirProfil();
  const historique = vue(jeu, id);
  assert.equal(historique.etat, 'historique');
  assert.equal(historique.minutes, null);
  assert.equal(historique.indemnite, signee.accord.indemnite);
 } finally { jeu.fermer(); fs.rmSync(dataDir, { recursive: true, force: true }); }
});

test('Monde : achat différé, arrivée réellement exécutée et rôle non renseigné', { timeout: 180000 }, () => {
 const jeu = ouvrir({ testVm: true, hebdomadaire: true });
 try {
  creer(jeu);
  const a = signerInterclub(jeu);
  const attente = vue(jeu, a.id);
  assert.equal(attente.etat, 'attente');
  assert.match(attente.prevue, /^\d{4}-07-01$/);
  assert.equal(attente.arrivee, null);
  assert.equal(attente.minutes, null);
  assert.equal(attente.role, null);
  assert.equal(jeu.bridge.vm.run('venteExecuterAccords("achats")'), 1, 'exécution par le mécanisme de changement de saison');
  const arrivee = vue(jeu, a.id);
  assert.equal(arrivee.etat, 'recul');
  assert.equal(arrivee.arrivee, attente.prevue);
  assert.equal(arrivee.minutes, null);
 } finally { jeu.fermer(); }
});
