'use strict';
// Affaires de transfert, « un écran par offre » (native/engine/affaires-transferts.cjs, décision de Léo du 29/11/2026) :
// achat complet (devis, offre, contre-proposition, contrat avec l'agent, réaction en trois niveaux, signature), refus
// insultant, trois propositions au plus, abandon, vente (affaire créée depuis une offre reçue), budget, rallonge et période,
// et non-divulgation (ni le minimum du vendeur ni une probabilité chiffrée avant d'agir). Mode Monde (club 102), vitesse max.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const A = require('../native/engine/affaires-transferts.cjs');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const CLUB = 102;
const outils = jeu => {
 const lire = s => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + s + ')'));
 const run = s => { const r = jeu.bridge.vm.run(s); jeu.call('save'); return r; };
 const refus = (commande, payload) => { const r = jeu.brut(commande, payload); assert.equal(r.ok, false, commande + ' devait être refusée'); return String(r.error); };
 // Joueurs achetables chez un autre club (demande publique et fiche du vendeur), dans le budget de transferts.
 // Club à l'aise (enveloppe et caisse confortables) : le budget de transferts de départ est trop mince pour acheter.
 // Depuis l'écart de 5 points (20/12/2026), les joueurs de 300 k€ et plus refusent tous le club 102 (vedettes-petits-clubs.cjs
 // le vérifie) : ce refus est hors du sujet des affaires et neutralisé ici, comme pour les joueurs libres plus bas.
 const riche = () => run("vedetteRefus=()=>'';S.budgetTransferts.enveloppe=8e6;club().cash=3e7");
 const candidats = n => (riche(), lire(`(()=>{const m=nativeSystems.domain('interclubMarket'),v=typeof budgetTransfertsVue==='function'?budgetTransfertsVue():{actif:false};
  return m.project().candidates.filter(c=>!c.releaseReason&&c.reason!=='Il vise un club plus ambitieux'&&!c.clause&&c.fee<=(v.actif?v.disponible:1e9)*0.8&&c.fee>=300000&&c.fee<=2e6).slice(0,${n}).map(c=>({id:c.id,sellerId:c.clubId,fee:c.fee}));})()`));
 return { lire, run, refus, candidats };
};
const arrondiHaut = (x, pas) => Math.ceil(x / pas) * pas;
const ACCUEIL = ['bon', 'incertain', 'mal'], INDEMNITE = ['prudent', 'equitable', 'genereux'];
// Aucune de ces notions chiffrées ne doit sortir d'un devis ni d'une affaire avant la contre-proposition.
const INTERDIT = /plancher|minimum|seuil|proba|chance|pourcent|patience|humeur|resa|reservation/i;

test('Règles pures : fichier de réglages, réponses du domaine, réaction en trois niveaux', () => {
 assert.equal(A.REGLAGES.propositionsMax, 3);
 assert.equal(A.REGLAGES.vendeur.paliers.length, 5);
 assert.equal(A.REGLAGES.agent.paliers.length, 5);
 assert.deepEqual([...A.commands], ['affaire_devis', 'affaire_offre', 'affaire_accepter_demande', 'affaire_devis_contrat', 'affaire_contrat', 'affaire_signer', 'affaire_abandonner', 'affaire_surencherir']);
 // Sans carrière : projection neutre, état absent valide.
 const d = A.factory();
 assert.deepEqual(d.project(), { available: false, affaires: [] });
 assert.equal(d.validate({}), true);
 assert.throws(() => d.validate({ affairesTransferts: { version: 2, suivant: 1, affaires: {} } }), /invalides/);
});

test('Achat complet : devis, offre, contre-proposition, contrat, réaction, signature', { timeout: 600000 }, () => {
 const jeu = ouvrir({ testVm: true, hebdomadaire: true });
 try {
  creer(jeu, CLUB);
  const { lire, run, refus, candidats } = outils(jeu);
  const [c] = candidats(1);
  assert.ok(c, 'un joueur achetable dans le budget');
  const args = { playerId: c.id, sellerId: c.sellerId };

  // 1. Devis : cinq paliers, pastilles seulement, budget exact, rien de caché ; déterministe (graine, joueur, jour).
  const m1 = jeu.call('affaire_devis', args), devis = m1.meta.devis;
  assert.equal(devis.paliers.length, 5);
  for (const p of devis.paliers) {
   assert.ok(INDEMNITE.includes(p.indemnite) && ACCUEIL.includes(p.accueil), JSON.stringify(p));
   assert.ok(Number.isInteger(p.fee) && p.fee >= 10000 && p.fee % 5000 === 0);
  }
  assert.deepEqual(devis.paliers.map(p => p.fee), [...devis.paliers.map(p => p.fee)].sort((a, b) => a - b), 'paliers croissants');
  assert.ok(['bonne_affaire', 'prix_juste', 'chere'].includes(devis.valeur.pastille));
  assert.ok(devis.budget && typeof devis.budget.actif === 'boolean' && Number.isInteger(devis.budget.caisse));
  assert.ok(['immediate', '1er mai', '1er juillet'].includes(devis.periode.arrivee));
  assert.deepEqual(devis.propositions, { n: 0, max: 3 });
  const texte = JSON.stringify(devis);
  assert.doesNotMatch(texte.replace(/"horsBudget"/g, ''), INTERDIT, 'ni minimum ni probabilité dans le devis');
  assert.doesNotMatch(texte, /%/, 'aucun pourcentage');
  const minimum = lire(`nativeSystems.domain('interclubMarket').devisVendeur(${JSON.stringify(c.id)},${c.sellerId}).plancher`);
  assert.deepEqual(jeu.call('affaire_devis', args).meta.devis, devis, 'même jour, même devis');
  assert.equal(lire('S.affairesTransferts===undefined'), true, 'un devis n’écrit rien');
  // Le bruit des estimations dépend du recruteur : maximal sans recruteur, réduit par un excellent recruteur.
  const [fort, faible, sansRec] = lire(`(()=>{const sc=S.staffCareer.people.flat().filter(p=>p.role==='scout'&&p.clubId===S.club),o=sc.map(p=>p.level),f=nativeSystems.domain('affairesTransferts'),mes=n=>{sc.forEach(p=>{p.level=n;});return f.ampleur(S);};
   const r=[mes(85),mes(30),sc.length];sc.forEach((p,k)=>{p.level=o[k];});return r;})()`);
  if (sansRec) assert.ok(fort < faible, 'un bon recruteur estime mieux');

  // 2. Offre au club sous sa demande : contre-proposition, le minimum se découvre APRÈS seulement.
  const bas = arrondiHaut(c.fee * 0.86, 10000);
  assert.ok(bas < minimum && bas > minimum * 0.7, 'offre dans la zone de contre-proposition');
  const m2 = jeu.call('affaire_offre', { ...args, fee: bas });
  const a2 = m2.meta.affaire;
  assert.equal(a2.sens, 'achat'); assert.equal(a2.etape, 2); assert.equal(a2.statut, 'a_traiter');
  assert.equal(a2.club.demandeMin, minimum, 'minimum révélé par la contre-proposition');
  assert.equal(a2.propositions.n, 1); assert.equal(a2.propositions.max, 3);
  assert.deepEqual(a2.echanges.map(e => [e.de, e.kind, e.verdict]), [['nous', 'offre', 'contre'], ['club', 'contre', null]]);
  assert.ok([null, 'up', 'down'].includes(a2.echanges[0].delta));
  assert.equal(a2.joueur.nom.length > 0, true); assert.equal(a2.club.id, c.sellerId); assert.equal(a2.etapeLibelle, 'Réponse du club');
  assert.ok(m2.meta.affaires.some(x => x.id === a2.id));
  assert.equal(m2.clubLife.affairesTransferts.affaires[0].id, a2.id, 'vue dans le modèle');
  assert.doesNotMatch(JSON.stringify(m2.clubLife.affairesTransferts).replace(/demandeMin/g, ''), INTERDIT);
  // « Revoir l'offre » : le club a dit son minimum, le staff le sait — tout palier en dessous est « mal parti », les autres gardent leur accueil.
  const revu = jeu.call('affaire_devis', args).meta.devis;
  assert.ok(revu.paliers.some(p => p.fee < minimum), 'au moins un palier sous la demande du club');
  for (const p of revu.paliers) {
   if (p.fee < minimum) assert.equal(p.accueil, 'mal', 'palier sous la demande connue : mal parti · ' + p.fee);
   else assert.equal(p.accueil, devis.paliers.find(q => q.fee === p.fee)?.accueil ?? p.accueil, 'palier au-dessus : accueil inchangé');
  }

  // 3. Le club accepte sa demande : étape 3.
  const m3 = jeu.call('affaire_accepter_demande', { id: a2.id }), a3 = m3.meta.affaire;
  assert.equal(a3.etape, 3); assert.equal(a3.indemnite, minimum); assert.deepEqual(a3.propositions, { n: 0, max: 3 });
  assert.equal(a3.echanges.at(-1).kind, 'accord');
  assert.match(refus('affaire_accepter_demande', { id: a2.id }), /aucune demande/);

  // 4. Devis de contrat : cinq salaires × durées, demande de l'agent, accueil par pastille.
  const dc = jeu.call('affaire_devis_contrat', { id: a2.id }).meta.devis;
  assert.ok(["immediate", "1er mai", "1er juillet"].includes(dc.arrivee), "le devis du contrat dit quand le joueur arrive : " + dc.arrivee);
  assert.equal(dc.paliers.length, 5);
  assert.ok(dc.agent.demande.salaire > 0 && dc.agent.demande.saisons >= 1);
  for (const p of dc.paliers) for (const y of dc.saisons) assert.ok(ACCUEIL.includes(p.accueil[y]));
  assert.doesNotMatch(JSON.stringify(dc), INTERDIT);
  assert.doesNotMatch(JSON.stringify(dc), /%/);
  // Salaire libre (écran à montants libres, 07/12/2026) : chaque palier repris donne son accueil, le reste du devis est
  // inchangé, rien de caché ; saisie hors bornes ou clé inconnue refusée.
  // Maximum du club (championnat sans plafond) : sous 100 000 € et au-dessus de chaque palier proposé.
  assert.ok(dc.salaireMax < 100000 && dc.paliers.every(p => p.salaire <= dc.salaireMax), 'paliers sous le maximum du club : ' + dc.salaireMax);
  for (const p of dc.paliers) {
   const { salaireLibre, ...reste } = jeu.call('affaire_devis_contrat', { id: a2.id, salaire: p.salaire }).meta.devis;
   assert.deepEqual(reste, dc, 'devis identique hors salaireLibre');
   assert.deepEqual(salaireLibre, { ...p, bornes: { min: 1000, max: dc.salaireMax, pas: 100 } });
   assert.doesNotMatch(JSON.stringify(salaireLibre), INTERDIT);
  }
  for (const salaire of [999, 100001, 2500.5]) assert.equal(refus('affaire_devis_contrat', { id: a2.id, salaire }), 'Affaires de transfert : salaire invalide');
  assert.equal(refus('affaire_devis_contrat', { id: a2.id, salaire: 5000, saisons: 2 }), 'Affaires de transfert : affaire invalide');
  const saisons = dc.saisons.at(-1), ask = dc.agent.demande.salaire;

  // 5. Trois niveaux de réaction : écart au minimum et humeur de l'agent.
  assert.deepEqual([[1, 'calme'], [0.9, 'calme'], [0.8, 'calme'], [1, 'tendu'], [1, 'agace'], [0.9, 'agace']].map(([r, h]) => lire(`nativeSystems.domain('affairesTransferts').niveauReaction(${r},'${h}')`)),
   ['satisfait', 'reserve', 'agace', 'agace', 'reserve', 'reserve']);

  // 6. Contrat : une offre trop basse (mais pas insultante) déclenche une contre-demande avec réaction, puis accord.
  let salaire = Math.max(1000, arrondiHaut(ask * 0.76, 100)), a = null, essais = 0, contres = 0;
  while (essais < 3) {
   essais++;
   a = jeu.call('affaire_contrat', { id: a2.id, salaire, saisons }).meta.affaire;
   if (a.etape === 4 || a.statut !== 'a_traiter') break;
   contres++;
   assert.ok(['satisfait', 'reserve', 'agace'].includes(a.reaction));
   assert.ok(a.agent.demande.salaire > salaire && a.agent.demande.saisons === saisons, 'contre-demande de l’agent');
   assert.equal(a.echanges.at(-1).de, 'agent'); assert.equal(a.echanges.at(-1).unite, 'eur_sem');
   salaire = arrondiHaut(a.agent.demande.salaire, 100);
  }
  assert.ok(contres >= 1, 'une contre-demande de l’agent avant l’accord');
  assert.equal(a.etape, 4, 'accord de principe en moins de trois propositions : ' + JSON.stringify(a.echanges.map(e => [e.de, e.kind, e.montant])));
  assert.equal(a.statut, 'a_traiter'); assert.equal(a.reaction, 'satisfait'); assert.ok(a.propositions.n <= 3);
  assert.equal(a.accord.indemnite, minimum); assert.equal(a.accord.salaire, salaire); assert.equal(a.accord.saisons, saisons);
  assert.ok(['immediate', '1er mai', '1er juillet'].includes(a.accord.arrivee));
  assert.ok(Number.isFinite(a.accord.budgetApres) && a.accord.masseApres > 0);

  // 7. Signature : le transfert est exécuté (immédiat ou accord différé), la durée négociée est appliquée.
  const caisse = lire('club().cash');
  const m7 = jeu.call('affaire_signer', { id: a2.id }), s7 = m7.meta.affaire;
  assert.equal(s7.statut, 'conclu'); assert.equal(s7.echanges.at(-1).kind, 'signature');
  assert.ok(m7.meta.interclubTransfer && m7.meta.interclubTransfer.fee === minimum);
  if (m7.meta.interclubTransfer.deferred) {
   const accord = lire(`S.venteJoueurs.accords.find(x=>x.playerId===${JSON.stringify(c.id)}&&x.sens==='achat')`);
   assert.equal(accord.fee, minimum); assert.equal(accord.salary, salaire); assert.equal(accord.fin, accord.bascule ? lire('S.season') + saisons : lire('S.season') + saisons - 1);
  } else {
   assert.equal(lire(`club().players.find(p=>p.id===${JSON.stringify(c.id)}).contractEnd`), lire('S.season') + saisons - 1);
   assert.equal(lire(`club().players.find(p=>p.id===${JSON.stringify(c.id)}).salary`), salaire);
  }
  assert.ok(lire('club().cash') < caisse, 'indemnité payée');
  assert.equal(lire('(validateCareer(S),true)'), true);
  assert.match(refus('affaire_signer', { id: a2.id }), /pas ouverte/);
  // Courrier « a signé » : une entrée, avec l'identifiant de l'affaire.
  const courrier = lire('affairesTransfertsCourriers(S)');
  assert.equal(courrier.length, 1); assert.equal(courrier[0].affaire, a2.id); assert.equal(courrier[0].key, 'sig:' + a2.id);
  run('0');
 } finally { jeu.fermer(); }
});

test('Refus insultant, trois propositions au plus, abandon, budget et rallonge', { timeout: 600000 }, () => {
 const jeu = ouvrir({ testVm: true, hebdomadaire: true });
 try {
  creer(jeu, CLUB);
  const { lire, run, refus, candidats } = outils(jeu);
  const [c1, c2, c3] = candidats(3);
  assert.ok(c1 && c2 && c3, 'trois joueurs achetables');
  // Offre insultante : le club refuse, l'affaire est close, rien n'est révélé.
  const ins = arrondiHaut(c1.fee * 0.4, 10000);
  const r1 = jeu.call('affaire_offre', { playerId: c1.id, sellerId: c1.sellerId, fee: ins }).meta.affaire;
  assert.equal(r1.statut, 'refuse'); assert.equal(r1.etape, 2); assert.equal(r1.club.demandeMin, null);
  assert.deepEqual(r1.echanges.map(e => [e.de, e.kind, e.verdict]), [['nous', 'offre', 'non'], ['club', 'refus', null]]);
  assert.match(refus('affaire_accepter_demande', { id: r1.id }), /aucune demande/);
  // Nouvelle approche possible pour ce joueur (nouvelle affaire).
  const r1b = jeu.call('affaire_offre', { playerId: c1.id, sellerId: c1.sellerId, fee: arrondiHaut(c1.fee * 0.86, 10000) }).meta.affaire;
  assert.notEqual(r1b.id, r1.id); assert.equal(r1b.statut, 'a_traiter');
  // Trois propositions au plus : la 3e sans accord = refus ; une 4e est refusée par la commande.
  const bas = arrondiHaut(c2.fee * 0.86, 10000);
  let a = null;
  for (let i = 1; i <= 3; i++) {
   a = jeu.call('affaire_offre', { playerId: c2.id, sellerId: c2.sellerId, fee: bas }).meta.affaire;
   assert.equal(a.propositions.n, i);
  }
  assert.equal(a.statut, 'refuse'); assert.equal(a.etape, 2); assert.equal(a.echanges.at(-1).kind, 'refus');
  assert.equal(a.echanges.filter(e => e.de === 'nous' && e.kind === 'offre').length, 3);
  // Abandon : statut abandonné, plus aucune étape possible.
  const b = jeu.call('affaire_offre', { playerId: c3.id, sellerId: c3.sellerId, fee: arrondiHaut(c3.fee * 0.86, 10000) }).meta.affaire;
  const ab = jeu.call('affaire_abandonner', { id: b.id }).meta.affaire;
  assert.equal(ab.statut, 'abandonne');
  assert.match(refus('affaire_abandonner', { id: b.id }), /déjà close/);
  assert.match(refus('affaire_accepter_demande', { id: b.id }), /aucune demande/);
  // Ordre de la vue : les affaires à traiter d'abord.
  const vue = jeu.call('snapshot').clubLife.affairesTransferts;
  assert.equal(vue.available, true);
  const rangs = vue.affaires.map(x => ['a_traiter', 'en_attente', 'reserve', 'conclu', 'refuse', 'abandonne'].indexOf(x.statut));
  assert.deepEqual(rangs, [...rangs].sort((x, y) => x - y));
  // Budget : l'enveloppe épuisée refuse l'offre (raison du conseil) ; le devis le dit et chiffre la rallonge possible.
  const actif = lire('typeof budgetTransfertsVue==="function"&&budgetTransfertsVue().actif');
  if (actif) {
   const [c4] = candidats(1).filter(x => ![c1.id, c2.id, c3.id].includes(x.id));
   if (c4) {
    const avant = lire('S.budgetTransferts.depense');
    run('S.budgetTransferts.depense=S.budgetTransferts.enveloppe+S.budgetTransferts.report+(S.budgetTransferts.rallonge||0)+S.budgetTransferts.reconstitue');
    const dv = jeu.call('affaire_devis', { playerId: c4.id, sellerId: c4.sellerId }).meta.devis;
    assert.equal(dv.budget.reste, 0);
    assert.ok(dv.paliers.every(p => p.horsBudget), 'tous les paliers hors budget');
    assert.ok(dv.paliers.some(p => p.rallonge > 0), 'rallonge chiffrée quand la caisse le permet');
    assert.match(refus('affaire_offre', { playerId: c4.id, sellerId: c4.sellerId, fee: dv.paliers[0].fee }), /budget/i);
    run(`S.budgetTransferts.depense=${avant}`);
   }
  }
  // Période : accord immédiat ou différé, jamais autre chose.
  const per = jeu.call('affaire_devis', { playerId: c3.id, sellerId: c3.sellerId }).meta.devis.periode;
  assert.equal(per.immediate, per.arrivee === 'immediate');
  assert.equal(lire('(validateCareer(S),true)'), true);
 } finally { jeu.fermer(); }
});

const REACTIONS_OK = r => ['satisfait', 'reserve', 'agace'].includes(r);
// Pistes du marché (joueurs libres avec un agent), signables : prime dans la caisse et le budget, au moins deux saisons.
const pistesLibres = (jeu, lire, n) => {
 const plancher = lire("typeof budgetActif==='function'&&budgetActif()?budgetPlancherHebdo():1000");
 const ids = jeu.call('snapshot').market.filter(p => p.available && p.agent && p.salary >= plancher * 3).map(p => p.id);
 return lire(`${JSON.stringify(ids)}.filter(id=>{const p=S.market.find(x=>x.id===id),f=p&&contractFee(p,'recruit');
  return p&&careerContractYears(p)>=2&&club().cash>=f&&!(typeof budgetTransfertsRefus==='function'&&budgetTransfertsRefus(f));}).slice(0,${n})`);
};

test('Joueur libre : devis par joueur, affaire à la première proposition, signature identique à recruit, blocages', { timeout: 900000 }, () => {
 const jeu = ouvrir({ testVm: true, hebdomadaire: true }), temoin = ouvrir({ testVm: true, hebdomadaire: true });
 try {
  creer(jeu, CLUB); creer(temoin, CLUB);
  const { lire, run, refus } = outils(jeu), T = outils(temoin);
  const riche = 'S.budgetTransferts.enveloppe=8e6;club().cash=3e7';
  // Négociation avec des joueurs libres chers : au club 102 ils refusent tous de venir (vedettes-petits-clubs.cjs le
  // vérifie) ; ce refus est hors du sujet ici et neutralisé dans les deux carrières.
  jeu.bridge.vm.run("vedetteRefus=()=>''"); temoin.bridge.vm.run("vedetteRefus=()=>''");
  run(riche); T.run(riche);
  const [p1, p2, p3, p4] = pistesLibres(jeu, lire, 4);
  assert.ok(p4, 'quatre joueurs libres signables');
  const marche = id => `S.market.find(p=>p.id===${JSON.stringify(id)})`;

  // 1. Devis par joueur : consultation pure (rien d'écrit), prime = contractFee, aucun refus, pastilles seulement.
  const etatAvant = lire('JSON.stringify(S)');
  const devis = jeu.call('affaire_devis_contrat', { playerId: p1 }).meta.devis;
  assert.equal(lire('JSON.stringify(S)'), etatAvant, 'le devis par joueur n’écrit rien');
  assert.equal(lire('S.affairesTransferts===undefined'), true);
  assert.equal(devis.id, null); assert.equal(devis.libre, true); assert.equal(devis.playerId, p1);
  // Piste A (21/12/2026) : la prime d'un libre est la règle du jeu (au moins une part de sa valeur), plus seulement son prix.
  assert.equal(devis.prime, lire(`contractFee(${marche(p1)},'recruit')`), 'prime à la signature = règle du jeu (contractFee recruit)');
  assert.equal(devis.indemnite, devis.prime);
  // Piste A (21/12/2026) : pour un libre noté 75 ou plus, prime = max(prix, 15 % de la valeur sous contrat) au millier ; sans plancher (marque primeLibreValeur), le prix seul.
  assert.deepEqual(lire(`(()=>{const p=S.market.find(x=>x.dev&&x.rating>=75);if(!p)return null;
   const attendu=Math.max(p.price,Math.round(0.15*transferValue(p)/1000)*1000),regle=contractFee(p,'recruit');
   globalThis.nativeAncienPrimeLibreValeur=true;try{var ancienne=contractFee(p,'recruit');}finally{delete globalThis.nativeAncienPrimeLibreValeur;}
   return {regle:regle===attendu,plancher:attendu>p.price,ancienne:ancienne===p.price};})()`), { regle: true, plancher: true, ancienne: true }, 'libre noté 75 ou plus : prime = max(prix, 15 % de la valeur)');
  // Piste B (21/12/2026) : un libre ou un joueur en fin de contrat qui serait titulaire chez nous (rang 1 à 15 par roleNote)
  // demande +25 % (rang 1) à +15 % (rang 15) ; au-delà du 15e, sous contrat plus long ou sans la marque surcoutTitulaire : inchangé.
  assert.deepEqual(lire(`(()=>{const nos=club().players,rang=p=>1+nos.filter(q=>roleNote(q)>roleNote(p)).length;
   const ancien=p=>{globalThis.nativeAncienSurcoutTitulaire=true;try{return salaryDemandBreakdown(p,'recruit').asked;}finally{delete globalThis.nativeAncienSurcoutTitulaire;}};
   const tri=S.market.filter(p=>p.contractEnd==null).sort((a,b)=>roleNote(b)-roleNote(a)),haut=tri.find(p=>rang(p)===1),bas=tri.find(p=>rang(p)>15);
   const autre=S.clubs.find(c=>c.id!==S.club&&c.players.length).players.slice().sort((a,b)=>roleNote(b)-roleNote(a))[0],fin=autre.contractEnd;
   autre.contractEnd=S.season;const pre=salaryDemandBreakdown(autre,'recruit').asked,preAncien=ancien(autre);
   autre.contractEnd=S.season+1;const sousContrat=salaryDemandBreakdown(autre,'recruit').asked===ancien(autre);autre.contractEnd=fin;
   return {haut:!!haut&&salaryDemandBreakdown(haut,'recruit').asked===Math.round(ancien(haut)*1.25/10)*10,
    bas:!!bas&&salaryDemandBreakdown(bas,'recruit').asked===ancien(bas),preContrat:rang(autre)===1&&pre===Math.round(preAncien*1.25/10)*10,sousContrat};})()`),
   { haut: true, bas: true, preContrat: true, sousContrat: true }, 'futur titulaire libre ou en fin de contrat : +25 % au rang 1, rien au-delà du 15e');
  assert.deepEqual(devis.refus, []); assert.deepEqual(devis.propositions, { n: 0, max: 3 });
  assert.equal(devis.paliers.length, 5);
  for (const p of devis.paliers) for (const y of devis.saisons) assert.ok(ACCUEIL.includes(p.accueil[y]), JSON.stringify(p));
  assert.equal(devis.agent.demande.salaire, lire(`askingWage(${marche(p1)},'recruit')`), 'demande publique du marché');
  assert.doesNotMatch(JSON.stringify(devis), INTERDIT, 'ni minimum ni probabilité dans le devis libre');
  assert.doesNotMatch(JSON.stringify(devis), /%/);
  assert.deepEqual(jeu.call('affaire_devis_contrat', { playerId: p1 }).meta.devis, devis, 'même jour, même devis');
  // Rôle promis facultatif : accepté par le devis ; un rôle inconnu est refusé.
  assert.equal(jeu.call('affaire_devis_contrat', { playerId: p1, role: 'rotation' }).meta.devis.options.role, 'rotation');
  assert.match(refus('affaire_devis_contrat', { playerId: p1, role: 'star' }), /rôle/);

  // 2. Première proposition sous la demande : l'affaire naît (libre, sans club, étape 3), contre-demande de l'agent.
  const saisons = 2, ask = devis.agent.demande.salaire;
  let salaire = Math.max(devis.paliers[0].salaire, arrondiHaut(ask * 0.76, 100));
  const m1 = jeu.call('affaire_contrat', { playerId: p1, salaire, saisons }), a1 = m1.meta.affaire;
  assert.equal(a1.libre, true); assert.equal(a1.clubId, -1); assert.equal(a1.sens, 'achat'); assert.equal(a1.club.nom, '');
  assert.equal(a1.indemnite, devis.prime); assert.equal(a1.propositions.n, 1);
  assert.ok(m1.meta.affaires.some(x => x.id === a1.id) && m1.clubLife.affairesTransferts.affaires.some(x => x.id === a1.id), 'affaire listée');
  assert.equal(a1.etape, 3, 'contre-demande à la première proposition : ' + JSON.stringify(a1.echanges));
  assert.equal(a1.etapeLibelle, 'Contrat du joueur');
  assert.ok(REACTIONS_OK(a1.reaction));
  assert.ok(a1.agent.demande.salaire > salaire && a1.agent.demande.saisons === saisons);
  assert.deepEqual(a1.echanges.map(e => [e.de, e.kind]), [['nous', 'offre'], ['agent', 'contre']]);
  assert.doesNotMatch(JSON.stringify(m1.clubLife.affairesTransferts), INTERDIT);
  // Le devis par l'affaire garde la contre-demande ; par joueur, il retrouve l'affaire ouverte.
  assert.equal(jeu.call('affaire_devis_contrat', { playerId: p1 }).meta.devis.id, a1.id);
  assert.deepEqual(jeu.call('affaire_devis_contrat', { id: a1.id }).meta.devis.agent.demande, a1.agent.demande);

  // 3. Contre-proposition au minimum révélé (par joueur : même affaire) : accord de principe, prime et arrivée immédiate.
  salaire = a1.agent.demande.salaire;
  const a2 = jeu.call('affaire_contrat', { playerId: p1, salaire, saisons }).meta.affaire;
  assert.equal(a2.id, a1.id, 'même affaire');
  assert.equal(a2.etape, 4); assert.equal(a2.statut, 'a_traiter'); assert.equal(a2.reaction, 'satisfait'); assert.equal(a2.etapeLibelle, 'Accord de principe');
  assert.deepEqual(Object.keys(a2.accord).sort(), ['arrivee', 'budgetApres', 'indemnite', 'masseApres', 'saisons', 'salaire']);
  assert.equal(a2.accord.indemnite, devis.prime); assert.equal(a2.accord.salaire, salaire); assert.equal(a2.accord.saisons, saisons); assert.equal(a2.accord.arrivee, 'immediate');
  assert.match(refus('affaire_contrat', { playerId: p1, salaire, saisons }), /accord est déjà trouvé/);

  // 4. Signature par la logique de recruit : mêmes effets que la commande recruit directe (carrière témoin, même graine).
  const effets = L => L.lire(`(()=>{const p=club().players.find(x=>x.id===${JSON.stringify(p1)});return {cash:club().cash,ledger:S.ledger.slice(0,3),
   joueur:p?{salary:p.salary,contractEnd:p.contractEnd,joinedSeason:p.joinedSeason,joinedRound:p.joinedRound,clause:p.clauseLiberatoire??null}:null,effectif:club().players.length,
   marche:S.market.some(x=>x.id===${JSON.stringify(p1)}),budget:S.budgetTransferts.depense,talk:S.economy.talks[talkKey(${JSON.stringify(p1)},'recruit')]?.status};})()`);
  assert.equal(effets({ lire }).joueur, null, 'pas encore signé');
  const m4 = jeu.call('affaire_signer', { id: a1.id }), s4 = m4.meta.affaire;
  assert.equal(s4.statut, 'conclu'); assert.equal(s4.echanges.at(-1).kind, 'signature'); assert.equal(s4.echanges.at(-1).montant, devis.prime);
  assert.equal(m4.meta.negotiation.status, 'signed', 'negotiateContract accepte le minimum de l’affaire');
  const direct = temoin.call('recruit', { playerId: p1, salary: salaire, years: saisons, confirmed: true });
  assert.equal(direct.meta.negotiation.status, 'signed');
  const ea = effets({ lire }), eb = effets(T);
  assert.deepEqual(ea, eb, 'affaire_signer libre = recruit direct (solde, grand livre, effectif, budget)');
  assert.equal(ea.marche, false); assert.equal(ea.joueur.salary, salaire); assert.equal(ea.joueur.contractEnd, lire('S.season') + saisons - 1);
  assert.equal(s4.accord.budgetApres >= 0 && s4.accord.masseApres > 0, true);
  // Relation avec l'agent : comptée une fois (+1 à l'accord), pas une seconde fois à la signature.
  const rel = L => L.lire(`(()=>{const v=tonAgentVue(${JSON.stringify(p1)});return S.tonAgent?.relations?.[v.agent]??0;})()`);
  assert.equal(rel({ lire }), rel(T), 'relation : +1 à l’accord, comme recruit, sans doublon');
  assert.match(refus('affaire_signer', { id: a1.id }), /pas ouverte/);
  const lettres = lire('affairesTransfertsCourriersLibres(S)');
  assert.equal(lettres.length, 1); assert.equal(lettres[0].affaire, a1.id); assert.equal(lettres[0].vars.montant.length > 0, true);
  assert.equal(lire('affairesTransfertsCourriers(S)').length, 0, 'pas de courrier « indemnité réglée à un vendeur » pour un libre');
  assert.equal(lire('(validateCareer(S),true)'), true);

  // 5. Rupture : proposition insultante, l'agent coupe court ; joueur fermé jusqu'à la journée suivante.
  const ask2 = jeu.call('affaire_devis_contrat', { playerId: p2 }).meta.devis.agent.demande.salaire;
  const r2 = jeu.call('affaire_contrat', { playerId: p2, salaire: Math.max(lire("typeof budgetActif==='function'&&budgetActif()?budgetPlancherHebdo():1000"), arrondiHaut(ask2 * 0.4, 100)), saisons: 1 }).meta.affaire;
  assert.equal(r2.statut, 'refuse'); assert.equal(r2.reaction, 'agace'); assert.equal(r2.echanges.at(-1).kind, 'refus');
  assert.match(refus('affaire_contrat', { playerId: p2, salaire: ask2, saisons: 1 }), /prochaine journée/);
  assert.deepEqual(jeu.call('affaire_devis_contrat', { playerId: p2 }).meta.devis.refus.map(x => x.code), ['ferme']);
  // Affaire ouverte puis laissée : abandonnée à la journée suivante ; le joueur fermé se rouvre.
  const o3 = jeu.call('affaire_contrat', { playerId: p3, salaire: arrondiHaut(jeu.call('affaire_devis_contrat', { playerId: p3 }).meta.devis.agent.demande.salaire * 0.76, 100), saisons: 1 }).meta.affaire;
  assert.equal(o3.statut, 'a_traiter');
  const semaine = lire('S.economy.week');
  run('S.economy.week++');
  try {
   assert.equal(jeu.call('snapshot').clubLife.affairesTransferts.affaires.find(x => x.id === o3.id).statut, 'abandonne', 'affaire de la veille abandonnée');
   assert.deepEqual(jeu.call('affaire_devis_contrat', { playerId: p2 }).meta.devis.refus, [], 'journée suivante : le joueur négocie de nouveau');
   assert.match(refus('affaire_contrat', { id: o3.id, salaire: 5000, saisons: 1 }), /pas ouverte/);
  } finally { run(`S.economy.week=${semaine}`); }

  // 6. Refus du marché en pastilles (devis.refus) et à la proposition : calendrier, places, budget, A2R.
  const sous = (code, fn) => { jeu.bridge.vm.run(`globalThis.__sauve=${code.split('=')[0]};${code}`); try { fn(); } finally { jeu.bridge.vm.run(`${code.split('=')[0]}=globalThis.__sauve`); } };
  const offre4 = { playerId: p4, salaire: arrondiHaut(ask2, 100), saisons: 1 };
  sous("calendrierRefusRecrue=()=>'Marché des joueurs libres fermé.'", () => {
   assert.deepEqual(jeu.call('affaire_devis_contrat', { playerId: p4 }).meta.devis.refus, [{ code: 'calendrier', raison: 'Marché des joueurs libres fermé.' }]);
   assert.match(refus('affaire_contrat', offre4), /fermé/);
  });
  sous('professionalPlaces=()=>0', () => {
   assert.deepEqual(jeu.call('affaire_devis_contrat', { playerId: p4 }).meta.devis.refus.map(x => x.code), ['places']);
   assert.match(refus('affaire_contrat', offre4), /complet/);
  });
  sous("a2rRefusRecrue=w=>w>=2000?'L’A2R n’homologue pas ce contrat.':''", () => {
   assert.ok(jeu.call('affaire_devis_contrat', { playerId: p4 }).meta.devis.paliers.every(p => p.a2r === p.salaire >= 2000));
   assert.match(refus('affaire_contrat', { ...offre4, salaire: Math.max(2000, offre4.salaire) }), /A2R/);
  });
  assert.equal(lire('budgetTransfertsVue().actif'), true, 'budget de transferts actif');
  const depense = lire('S.budgetTransferts.depense');
  run('S.budgetTransferts.depense=S.budgetTransferts.enveloppe+S.budgetTransferts.report+(S.budgetTransferts.rallonge||0)+S.budgetTransferts.reconstitue');
  const hb = jeu.call('affaire_devis_contrat', { playerId: p4 }).meta.devis.refus;
  assert.deepEqual(hb.map(x => x.code), ['budget']); assert.ok(Number.isFinite(hb[0].rallonge));
  assert.match(refus('affaire_contrat', offre4), /budget/i);
  run(`S.budgetTransferts.depense=${depense}`);
  assert.equal(lire('S.affairesTransferts.affaires').constructor, Object);
  assert.equal(Object.values(lire('S.affairesTransferts.affaires')).filter(a => a.playerId === p4).length, 0, 'aucune affaire créée par une proposition refusée');
  assert.equal(lire('(validateCareer(S),true)'), true);
 } finally { jeu.fermer(); temoin.fermer(); }
});

test('Vente : l’affaire naît de l’offre reçue ; sale_answer reste la vérité', { timeout: 600000 }, () => {
 const jeu = ouvrir({ testVm: true, hebdomadaire: true });
 try {
  creer(jeu, CLUB);
  const { lire, run } = outils(jeu);
  const acheteur = lire('S.clubs.find(c=>c.id!==S.club&&professionalPlaces(c)>0&&c.cash>=2e6).id');
   // accord du directeur, 04/12
   const [p1, p2] = lire(`(()=>{const vendables=club().players.filter(p=>!venteRaisonListe(p)&&!venteGarde(p)),
     a=vendables.find(p=>calIndemnite(p,165000)===165000);
     return [a?.id,vendables.find(p=>p!==a&&calIndemnite(p,120000)===120000)?.id];})()`);
  assert.ok(p1 && p2, 'deux joueurs vendables');
   const excessif = lire(`calIndemnite(player('${p1}'),1e9)`) + 1;
   run(`S.clubs[${acheteur}].cash=5e7;S.economy.offers.push({id:'t-hors-plafond',playerId:'${p1}',buyer:${acheteur},fee:${excessif},expires:S.economy.week+1})`);
   const refuse = jeu.brut('sale_answer', { offerId: 't-hors-plafond', action: 'accept', confirmed: true });
   assert.equal(refuse.ok, false, 'une offre hors plafond doit être refusée');
   assert.match(refuse.error, /plafond.*indemnit/iu);
   run("S.economy.offers=S.economy.offers.filter(o=>o.id!=='t-hors-plafond')");
  run(`S.clubs[${acheteur}].cash=5e7;S.economy.offers.push({id:'t-1',playerId:'${p1}',buyer:${acheteur},fee:150000,expires:S.economy.week+1},{id:'t-2',playerId:'${p2}',buyer:${acheteur},fee:120000,expires:S.economy.week+1})`);
  // Offre reçue : affaire de vente visible, à traiter, avec l'offre pour premier échange.
  let m = jeu.call('snapshot');
  const v1 = m.clubLife.affairesTransferts.affaires.find(x => x.id === 'v:t-1');
  assert.ok(v1, 'affaire de vente créée depuis l’offre'); assert.equal(v1.sens, 'vente'); assert.equal(v1.statut, 'a_traiter'); assert.equal(v1.offerId, 't-1');
  assert.deepEqual(v1.echanges.map(e => [e.de, e.kind, e.montant]), [['club', 'offre', 150000]]);
  assert.equal(v1.club.id, acheteur); assert.equal(v1.joueur.id, p1);
  // « Demander plus » : l'échange est inscrit (relevé ou retiré selon le plafond de l'acheteur).
  m = jeu.call('sale_answer', { offerId: 't-1', action: 'counter', percent: 10 });
  const c = m.meta.affaire;
  assert.ok(c && m.meta.saleAnswer, 'meta.affaire à côté de meta.saleAnswer');
  assert.deepEqual(c.echanges.slice(0, 2).map(e => [e.de, e.kind]), [['club', 'offre'], ['nous', 'demande']]);
  assert.equal(c.echanges[1].montant, m.meta.saleAnswer.fee);
  assert.equal(c.statut, m.meta.saleAnswer.raised ? 'a_traiter' : 'refuse');
  // Refus de la 2e offre.
  const d = jeu.call('sale_answer', { offerId: 't-2', action: 'decline' }).meta.affaire;
  assert.equal(d.statut, 'refuse'); assert.equal(d.echanges.at(-1).kind, 'refus');
  // Acceptation de la première (si elle tient encore) : vente conclue, accord rempli.
  if (m.meta.saleAnswer.raised) {
   const x = jeu.call('sale_answer', { offerId: 't-1', action: 'accept', confirmed: true }).meta.affaire;
   assert.equal(x.statut, 'conclu'); assert.equal(x.etape, 4); assert.equal(x.accord.indemnite, m.meta.saleAnswer.fee);
   assert.ok(['immediate', '1er mai', '1er juillet'].includes(x.accord.arrivee));
   assert.equal(x.echanges.at(-1).kind, 'accord');
  }
  assert.equal(lire('(validateCareer(S),true)'), true);
  // Le courrier d'offre porte l'identifiant de l'affaire.
  const courriers = lire(`venteCourriers(S)`);
  assert.ok(courriers.every(x => x.affaire === 'v:' + x.key));
 } finally { jeu.fermer(); }
});
