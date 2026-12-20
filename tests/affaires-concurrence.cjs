'use strict';
// Concurrence dans l'affaire de transfert (native/engine/affaires-transferts.cjs, option A du directeur, 30/11/2026) :
// un club rival surgit quand le vendeur accepte notre indemnité ou quand l'agent accepte notre contrat ; surenchère
// (gagnée : étape suivante ; perdue : le rival prend le joueur, courrier), retrait face au rival = perte, joueur pris
// ailleurs par un club géré = perdue, aucune fuite de l'offre cachée du rival, ancienne sauvegarde chargeable.
// Mode Monde (club 102), vitesse max (cadence hebdomadaire).
const assert = require('node:assert/strict');
const { test } = require('node:test');
const A = require('../native/engine/affaires-transferts.cjs');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const CLUB = 102;
const DEFAUT = JSON.parse(JSON.stringify(A.REGLAGES.concurrence));

test('Réglages de la concurrence et ancienne sauvegarde (sans rival ni surprises) toujours valide', () => {
 const C = A.REGLAGES.concurrence;
 assert.equal(C.surprisesMax, 2);
 assert.ok(C.paliers.fort > C.paliers.leger && C.paliers.leger > 1);
 assert.ok(C.ecartMin >= 0 && C.ecartMax > C.ecartMin);
 assert.ok(A.commands.includes('affaire_surencherir'));
 const d = A.factory();
 // Affaire telle qu'écrite avant la concurrence (aucun champ rival, surprises).
 const ancienne = { version: 1, suivant: 3, affaires: {
  a1: { id: 'a1', sens: 'achat', playerId: 'lnr:1', clubId: 4, etape: 3, statut: 'a_traiter', ouverteJour: '2026-08-01', echeanceJour: null, reponseJour: null,
   echanges: [{ jour: '2026-08-01', de: 'nous', kind: 'offre', montant: 500000, unite: 'eur', verdict: 'ok', delta: null }, { jour: '2026-08-01', de: 'club', kind: 'accord', montant: 500000, unite: 'eur', verdict: null }],
   propositions: { n: 0, max: 3 }, reaction: null, club: { demandeMin: null }, agent: { demande: null }, accord: null, nom: 'X', poste: 'Pilier', age: 25, indemnite: 500000, contrat: null },
  a2: { id: 'a2', sens: 'achat', playerId: 'lnr:2', clubId: 5, etape: 2, statut: 'refuse', ouverteJour: '2026-08-01', echeanceJour: null, reponseJour: null, echanges: [],
   propositions: { n: 3, max: 3 }, reaction: null, club: { demandeMin: 400000 }, agent: { demande: null }, accord: null } } };
 assert.equal(d.validate({ affairesTransferts: ancienne }), true);
 assert.equal(d.etatValide(ancienne), true);
 // Champ rival mal formé : refusé.
 const abime = JSON.parse(JSON.stringify(ancienne)); abime.affaires.a1.rival = { clubId: 3, nom: 'Y', etape: 'club', statut: 'gagnant' };
 assert.equal(d.etatValide(abime), false);
});

test('Concurrence : surprise déterministe, surenchère gagnante puis perdante, retrait, joueur pris ailleurs, pas de fuite', { timeout: 900000 }, () => {
 const jeu = ouvrir({ testVm: true, hebdomadaire: true });
 try {
  creer(jeu, CLUB);
  const lire = s => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + s + ')'));
  const run = s => { const r = jeu.bridge.vm.run(s); jeu.call('save'); return r; };
  const refus = (commande, payload) => { const r = jeu.brut(commande, payload); assert.equal(r.ok, false, commande + ' devait être refusée'); return String(r.error); };
  const concurrence = o => run('Object.assign(nativeAffairesReglages.concurrence,' + JSON.stringify(o) + ')');
  // Période des mutations ouverte (mai-juin) : les clubs gérés enchérissent. Club à l'aise pour acheter.
  // Joueurs de 300 k€ et plus : depuis l'écart de 5 points (20/12/2026), ils refusent tous un petit club (vedettes-petits-clubs.cjs
  // le vérifie) ; ce refus est hors du sujet de la concurrence et neutralisé.
  run(`vedetteRefus=()=>'';calInterclub=()=>({ouverte:true,reouverture:null,raison:'',note:''});S.budgetTransferts.enveloppe=8e6;club().cash=3e7`);
  const cibles = lire(`(()=>{const m=nativeSystems.domain('interclubMarket');return m.project().candidates.filter(c=>!c.releaseReason&&c.reason!=='Il vise un club plus ambitieux'&&!c.clause&&c.fee>=300000&&c.fee<=2e6)
   .map(c=>{const dv=m.devisVendeur(c.id,c.clubId),r=m.rivauxDetail(dv);return {id:c.id,sellerId:c.clubId,plancher:dv.plancher,n:r.length};}).filter(c=>c.n>0).slice(0,4);})()`);
  assert.ok(cibles.length >= 4, 'au moins quatre joueurs convoités par des clubs gérés : ' + cibles.length);
  const offreAcceptee = c => Math.ceil(c.plancher / 5000) * 5000;
  const D = 'nativeSystems.domain(\'affairesTransferts\')';

  // 1. Tirage déterministe (graine, affaire, étape, joueur) ; neutralisé avec surprisesMax = 0.
  const fausses = Array.from({ length: 60 }, (_, k) => ({ id: 'z' + k, playerId: cibles[0].id, clubId: cibles[0].sellerId, sens: 'achat' }));
  const tirer = () => lire(`${JSON.stringify(fausses)}.map(a=>${D}.surpriseTirage(a,'club'))`);
  const t1 = tirer(), t2 = tirer();
  assert.deepEqual(t1, t2, 'même graine, mêmes surprises');
  const surpris = t1.filter(x => x !== null).length;
  assert.ok(surpris > 0 && surpris < 60, 'probabilité intermédiaire : ' + surpris + '/60');
  concurrence({ probaBase: { club: 1, contrat: 1 }, probaMax: 1 });
  assert.ok(tirer().every(x => Number.isInteger(x)), 'probabilité forcée : toujours un rival');
  concurrence({ surprisesMax: 0 });
  assert.ok(tirer().every(x => x === null), 'surprisesMax = 0 : jamais de rival');
  concurrence({ surprisesMax: 2 });

  // 2. Étape CLUB : le vendeur accepte, un rival surgit ; l'affaire reste à l'étape 2.
  const c0 = cibles[0], args0 = { playerId: c0.id, sellerId: c0.sellerId };
  const devis = jeu.call('affaire_devis', args0).meta.devis;
  assert.equal(devis.embuscade, true); assert.ok(devis.rivaux.length > 0 && devis.rivaux.every(r => Object.keys(r).sort().join() === 'club,clubId'));
  const m1 = jeu.call('affaire_offre', { ...args0, fee: offreAcceptee(c0) }), a1 = m1.meta.affaire;
  assert.equal(a1.etape, 2); assert.equal(a1.statut, 'a_traiter');
  assert.equal(a1.rival.statut, 'en_lice'); assert.equal(a1.rival.etape, 'club'); assert.ok(a1.rival.nom.length > 0);
  assert.deepEqual(Object.keys(a1.rival).sort(), ['clubId', 'estimation', 'etape', 'montants', 'nom', 'refus', 'statut']);
  for (const p of ['leger', 'fort']) {
   assert.ok(['bon', 'incertain', 'mal'].includes(a1.rival.estimation[p]));
   assert.ok(Number.isInteger(a1.rival.montants[p]) && a1.rival.montants[p] > offreAcceptee(c0));
  }
  assert.equal(a1.echanges.at(-1).kind, 'rival');
  // Aucune fuite : ni l'offre du rival ni l'exécution prévue dans la réponse, la projection, le devis.
  const cache = lire(`S.affairesTransferts.affaires[${JSON.stringify(a1.id)}].rival`);
  assert.ok(Number.isInteger(cache.offre) && cache.offre > offreAcceptee(c0), 'offre cachée gardée dans la sauvegarde');
  const secrets = [cache.offre, cache.transfert.fee, cache.transfert.salary].map(String);
  const fuites = texte => secrets.filter(x => new RegExp('(^|[^0-9])' + x + '([^0-9]|$)').test(texte));
  const devisApres = jeu.call('affaire_devis', args0);
  for (const [nom, v] of [['réponse', m1.meta], ['projection', m1.clubLife.affairesTransferts], ['devis', devisApres.meta], ['projection (devis)', devisApres.clubLife.affairesTransferts]])
   assert.deepEqual(fuites(JSON.stringify(v)), [], 'offre du rival absente de : ' + nom);
  assert.doesNotMatch(JSON.stringify(m1.clubLife.affairesTransferts), /"offre":|"transfert":/);
  // Offre de nouveau, demande acceptée, contrat : refusés tant que le rival est en lice.
  assert.match(refus('affaire_offre', { ...args0, fee: offreAcceptee(c0) + 50000 }), /rival est en lice/);
  assert.match(refus('affaire_contrat', { id: a1.id, salaire: 5000, saisons: 1 }), /n’est pas ouverte|rival/);
  assert.match(refus('affaire_surencherir', { id: a1.id, palier: 'enorme' }), /surenchère invalide/);

  // 3. Surenchère gagnante (palier fort élargi pour le test) : rival écarté, étape 3 à notre nouveau montant.
  concurrence({ paliers: { leger: DEFAUT.paliers.leger, fort: 2 } });
  const montantFort = jeu.call('affaire_devis', args0).meta.affaires.find(x => x.id === a1.id).rival.montants.fort;
  const m2 = jeu.call('affaire_surencherir', { id: a1.id, palier: 'fort' }), a2 = m2.meta.affaire;
  assert.equal(a2.etape, 3); assert.equal(a2.statut, 'a_traiter'); assert.equal(a2.indemnite, montantFort);
  assert.equal(a2.rival.statut, 'ecarte'); assert.equal(a2.rival.montants, null); assert.equal(a2.rival.estimation, null);
  const surenchere = a2.echanges.find(e => e.kind === 'rival' && e.de === 'nous');
  assert.equal(surenchere.verdict, 'ok'); assert.ok([null, 'up', 'down'].includes(surenchere.delta));
  concurrence({ paliers: DEFAUT.paliers });

  // 4. Étape CONTRAT : l'agent accepte, un autre club surgit ; surenchère perdante : affaire perdue, joueur au rival, courrier.
  const dc = jeu.call('affaire_devis_contrat', { id: a1.id }).meta.devis;
  let a3 = null, salaire = dc.paliers.at(-1).salaire;
  for (let k = 0; k < 3; k++) {
   a3 = jeu.call('affaire_contrat', { id: a1.id, salaire, saisons: dc.saisons[0] }).meta.affaire;
   if (a3.rival?.statut === 'en_lice' || a3.statut !== 'a_traiter') break;
   salaire = a3.agent.demande.salaire;
  }
  assert.equal(a3.etape, 3, 'reste à l’étape du contrat'); assert.equal(a3.rival.statut, 'en_lice'); assert.equal(a3.rival.etape, 'contrat');
  assert.equal(lire(`S.affairesTransferts.affaires[${JSON.stringify(a1.id)}].surprises`), 2);
  const rivalContrat = a3.rival.clubId;
  // Offre du rival rendue imbattable (donnée de test) : la surenchère « léger » perd.
  run(`S.affairesTransferts.affaires[${JSON.stringify(a1.id)}].rival.offre=100000*9`);
  const m4 = jeu.call('affaire_surencherir', { id: a1.id, palier: 'leger' }), a4 = m4.meta.affaire;
  assert.equal(a4.statut, 'perdu'); assert.equal(a4.rival.statut, 'gagne'); assert.equal(a4.rival.clubId, rivalContrat);
  assert.equal(a4.echanges.find(e => e.kind === 'rival' && e.de === 'nous' && e.unite === 'eur_sem').verdict, 'non');
  const chez = lire(`(()=>{const id=${JSON.stringify(c0.id)},acc=typeof calIAAccord==='function'?calIAAccord(id):null;return {accord:acc?acc.acheteurId:null,club:(S.clubs.find(c=>c.players.some(p=>p.id===id))||{}).id};})()`);
  assert.ok(chez.accord === rivalContrat || chez.club === rivalContrat, 'le joueur part chez le rival : ' + JSON.stringify(chez));
  const lettres = lire('affairesTransfertsCourriersPerdus(S)');
  const lettre = lettres.find(l => l.affaire === a1.id);
  assert.ok(lettre, 'courrier de perte'); assert.equal(lettre.key, 'perdu:' + a1.id); assert.equal(lettre.vars.rival, a4.rival.nom);
  assert.deepEqual(Object.keys(lettre.vars).sort(), ['joueur', 'rival'], 'pas de montant du rival dans le courrier');
  assert.match(refus('affaire_signer', { id: a1.id }), /rejoint/);
  assert.match(refus('affaire_surencherir', { id: a1.id, palier: 'fort' }), /aucun club rival/);

  // 5. Se retirer face au rival en lice : perte (le rival prend le joueur).
  const c1 = cibles[1];
  const b1 = jeu.call('affaire_offre', { playerId: c1.id, sellerId: c1.sellerId, fee: offreAcceptee(c1) }).meta.affaire;
  assert.equal(b1.rival.statut, 'en_lice');
  const b2 = jeu.call('affaire_abandonner', { id: b1.id }).meta.affaire;
  assert.equal(b2.statut, 'perdu'); assert.equal(b2.rival.statut, 'gagne'); assert.equal(b2.rival.clubId, b1.rival.clubId);
  assert.ok(lire('affairesTransfertsCourriersPerdus(S)').some(l => l.affaire === b1.id));

  // 6. Joueur d'une affaire ouverte acheté ailleurs par un club géré : perdue (club acheteur gagnant), signature refusée.
  concurrence({ probaBase: DEFAUT.probaBase, probaMax: DEFAUT.probaMax, surprisesMax: 0 });
  const c2 = cibles[2];
  const d1 = jeu.call('affaire_offre', { playerId: c2.id, sellerId: c2.sellerId, fee: offreAcceptee(c2) }).meta.affaire;
  assert.equal(d1.etape, 3); assert.equal(d1.rival, null);
  const acheteur = lire(`(()=>{const id=${JSON.stringify(c2.id)},s=S.clubs[${c2.sellerId}],b=S.clubs.find(c=>c.id!==S.club&&c.id!==s.id),p=s.players.find(x=>x.id===id);s.players=s.players.filter(x=>x!==p);b.players.push(p);return b.id;})()`);
  jeu.call('save');
  const vue = jeu.call('snapshot').clubLife.affairesTransferts.affaires.find(x => x.id === d1.id);
  assert.equal(vue.statut, 'perdu', 'perdue à l’affichage'); assert.equal(vue.rival.clubId, acheteur);
  // Une commande acceptée l'écrit (une commande refusée est annulée par le worker).
  const c3 = cibles[3];
  jeu.call('affaire_offre', { playerId: c3.id, sellerId: c3.sellerId, fee: offreAcceptee(c3) });
  assert.equal(lire(`S.affairesTransferts.affaires[${JSON.stringify(d1.id)}].statut`), 'perdu', 'écrite à la commande suivante');
  assert.match(refus('affaire_signer', { id: d1.id }), /rejoint/);
  assert.ok(lire('affairesTransfertsCourriersPerdus(S)').some(l => l.affaire === d1.id));
 } finally { jeu.fermer(); }
});
