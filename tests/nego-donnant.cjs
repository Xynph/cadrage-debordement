'use strict';
// Négociation salariale « donnant-donnant » (native/engine/nego-donnant.cjs, maquette B choisie par Léo le 10/12/2026) :
// prolongation (échanges, contre-proposition, question, rupture, signature), joueur libre et recrue d'un autre club
// (étape du contrat avec l'agent) ; effets réels des clauses signées (logement dans la masse et le plafond, prime de match,
// hausse par saison, départ si relégation) ; aucun minimum exact dans la projection ; sauvegarde et anciennes carrières.
// Mode Monde : club 29 (championnat avec relégation, clause de départ à la française) et 102 (achats), vitesse max.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const N = require('../native/engine/nego-donnant.cjs');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const outils = jeu => ({
 lire: s => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + s + ')')),
 run: s => { const r = jeu.bridge.vm.run(s); jeu.call('save'); return r; },
 refus: (c, p) => { const r = jeu.brut(c, p); assert.equal(r.ok, false, c + ' devait être refusée'); return String(r.error); },
});
const vue = (m, cle) => m.clubLife.negoDonnant.dossiers[cle];
// Ni minimum, ni étoiles cachées, ni patience dans la projection.
const INTERDIT = /"B"|minimum|plancherAgent|patience|"marge"|reservation|"etoiles":[123][^}]*"connu/i;

test('Règles : réglages, commandes, validation', () => {
 assert.deepEqual([...N.commands], ['nego_ouvrir', 'nego_echange', 'nego_question', 'nego_signer', 'nego_rompre']);
 assert.equal(N.REGLAGES.toursMax, 8);
 const d = N.factory();
 assert.equal(d.validate({}), true);
 assert.throws(() => d.validate({ negoDonnant: { version: 2, dossiers: {}, attente: {} } }), /invalides/);
 assert.throws(() => d.validate({ clubs: [{ players: [{ avantagesContrat: { club: 1, fin: 3, saison: 1, logement: -5 } }] }] }), /invalides/);
});

test('Prolongation : échanges, contre-proposition, effets des clauses signées', { timeout: 900000 }, () => {
 const jeu = ouvrir({ testVm: true, hebdomadaire: true });
 try {
  let m = creer(jeu, 29);
  const { lire, run, refus } = outils(jeu);
  const p = m.squad.filter(x => x.renewal?.available).sort((a, b) => b.salary - a.salary)[0];
  assert.ok(p && p.salary >= 2000, 'un cadre à prolonger');
  m = jeu.call('nego_ouvrir', { playerId: p.id, kind: 'renew' });
  const cle = 'renew:' + p.id;
  let d = vue(m, cle);
  assert.equal(d.statut, 'ouvert'); assert.equal(d.tour, 0); assert.equal(d.humeur, 'ouvert');
  assert.ok(d.agent?.nom && d.agent.caractere, 'agent et caractère');
  assert.ok(d.accord.salaire >= p.renewal.salary - 100, 'il ouvre à sa demande publique au moins');
  assert.equal(d.ouverture, p.renewal.ouverture, 'la fiche annonce le salaire auquel l’agent ouvre');
  assert.ok(d.jetons.length >= 3, 'des jetons à donner : ' + JSON.stringify(d.jetons));
  assert.doesNotMatch(JSON.stringify(m.clubLife.negoDonnant), INTERDIT, 'rien de caché dans la projection');
  const B = lire(`S.negoDonnant.dossiers[${JSON.stringify(cle)}].B`);
  assert.ok(!JSON.stringify(m.clubLife.negoDonnant).includes(':' + B + ','), 'minimum absent');
  // Top 14 : relégation possible, clause de départ en fin de saison seulement.
  assert.equal(lire(`nativeSystems.domain('negoDonnant').relegable(S)`), true, 'Top 14 : relégation');
  assert.equal(d.clauseFinSaison, true);
  // Question : une priorité dévoilée, deux au plus.
  const sujet = d.jetons.find(j => j.sujet !== 'role')?.sujet;
  m = jeu.call('nego_question', { cle, sujet });
  d = vue(m, cle);
  assert.equal(d.questions, 1); assert.ok(d.echanges.at(-1).replique.length > 3);
  // Échange accepté : il reçoit une prime de match, le salaire baisse un peu.
  const avant = d.accord.salaire;
  m = jeu.call('nego_echange', { cle, donne: ['primeMatch'], demande: { salaire: 100 } });
  d = vue(m, cle);
  assert.equal(d.echanges.at(-1).issue, 'accepte', JSON.stringify(d.echanges.at(-1)));
  assert.equal(d.accord.salaire, avant - 100); assert.ok(d.accord.primeMatch > 0);
  assert.equal(d.tour, 1);
  // Grosse demande : refus ou contre-proposition, jamais sous son minimum.
  m = jeu.call('nego_echange', { cle, donne: ['logement'], demande: { salaire: Math.ceil(d.accord.salaire * 0.3 / 100) * 100 } });
  d = vue(m, cle);
  const e = d.echanges.at(-1);
  assert.ok(['contre', 'refuse', 'insulte', 'rupture'].includes(e.issue), JSON.stringify(e));
  if (e.issue === 'contre') {
   assert.ok(d.accord.salaire - e.contre.salaire > B * 0.9 - 1000, 'contre-proposition au-dessus du minimum');
   m = jeu.call('nego_echange', { cle, donne: ['logement'], demande: { salaire: e.contre.salaire } });
   d = vue(m, cle);
   assert.equal(d.echanges.at(-1).issue, 'accepte', 'reprendre sa contre-proposition vaut accord');
  }
  if (d.statut === 'ouvert' && !d.accord.logement) {
   m = jeu.call('nego_echange', { cle, donne: ['logement'], demande: {} });
   d = vue(m, cle);
  }
  assert.ok(d.accord.salaire >= lire(`(()=>{const d=S.negoDonnant.dossiers[${JSON.stringify(cle)}];return Math.floor(d.B*0.85);})()`), 'jamais en dessous de ce qu’il vaut');
  // Échanges invalides refusés sans rien écrire.
  const etat = lire('JSON.stringify(S.negoDonnant)');
  assert.match(refus('nego_echange', { cle, donne: [], demande: {} }), /Propose/);
  assert.match(refus('nego_echange', { cle, donne: ['inconnu'], demande: {} }), /invalide/);
  assert.match(refus('nego_echange', { cle, donne: [], demande: { salaire: 150 } }), /centaines/);
  assert.equal(lire('JSON.stringify(S.negoDonnant)'), etat);
  // Signature : contrat prolongé, clauses posées et visibles sur le contrat.
  if (!d.accord.departDescente && d.jetons.some(j => j.sujet === 'departDescente') && d.statut === 'ouvert') {
   m = jeu.call('nego_echange', { cle, donne: ['departDescente'], demande: {} }); d = vue(m, cle);
  }
  assert.equal(d.statut, 'ouvert', 'négociation encore ouverte');
  const accord = d.accord, fin0 = p.contractEnd;
  m = jeu.call('nego_signer', { cle });
  const q = m.squad.find(x => x.id === p.id);
  assert.equal(q.salary, accord.salaire); assert.ok(q.contractEnd > fin0);
  assert.equal(vue(m, cle).statut, 'signe');
  assert.equal(q.avantagesContrat.primeMatch, accord.primeMatch);
  if (accord.logement) {
   assert.equal(q.avantagesContrat.logement, accord.logement);
   assert.equal(lire('budgetMasse(club())'), lire('club().players.reduce((s,p)=>s+p.salary,0)') + accord.logement, 'logement payé avec la masse (plafond compris)');
  }
  assert.match(refus('nego_echange', { cle, donne: ['hausse'], demande: {} }), /close/);
  // Prime de match : payée après un match où il a joué.
  const paye = lire(`(()=>{const l={pair:[S.club,S.club?0:1],sheets:[{minutes:{${JSON.stringify(p.id)}:80}},{minutes:{}}],devBaseline:[{},{}]},avant=club().cash;
   const n=nativeSystems.domain('negoDonnant').primesMatch(l),l2={...l,sheets:[{minutes:{}},{minutes:{}}]};return [n,avant-club().cash,nativeSystems.domain('negoDonnant').primesMatch(l2)];})()`);
  assert.deepEqual(paye, [accord.primeMatch, accord.primeMatch, 0], 'prime payée s’il a joué, rien sinon');
  // Hausse par saison et départ si relégation : effets de fin de saison.
  run(`(()=>{const p=club().players.find(x=>x.id===${JSON.stringify(p.id)});p.avantagesContrat.hausse=5;p.avantagesContrat.departDescente=true;})()`);
  const s0 = lire('S.season'), sal0 = lire(`club().players.find(x=>x.id===${JSON.stringify(p.id)}).salary`);
  run(`(()=>{S.season++;nativeSystems.domain('negoDonnant').apresSaison(S);S.season--;})()`);
  const sal1 = lire(`club().players.find(x=>x.id===${JSON.stringify(p.id)}).salary`);
  assert.ok(sal1 >= sal0 * 1.05 - 10 && sal1 <= sal0 * 1.05 + 10, 'hausse de 5 % : ' + sal0 + ' → ' + sal1);
  const fin = lire(`(()=>{const w=S.worldMode,id=CDWorldCareer.leagueId(S);w.movement={promoted:[],relegated:[S.club],elite:[],accession:[S.club]};
   const n=nativeSystems.domain('negoDonnant').avantSaison(S);w.movement=null;return [n,club().players.find(x=>x.id===${JSON.stringify(p.id)}).contractEnd];})()`);
  assert.deepEqual(fin, [1, s0], 'relégation : il part libre en fin de saison');
 } finally { jeu.fermer?.(); }
});

test('Rupture : un agent poussé à bout ferme la porte pour la journée', { timeout: 900000 }, () => {
 const jeu = ouvrir({ testVm: true, hebdomadaire: true });
 try {
  let m = creer(jeu, 29);
  const { refus } = outils(jeu);
  const p = m.squad.filter(x => x.renewal?.available).sort((a, b) => b.salary - a.salary)[1];
  const cle = 'renew:' + p.id;
  m = jeu.call('nego_ouvrir', { playerId: p.id, kind: 'renew' });
  let d = vue(m, cle);
  for (let i = 0; i < 8 && d.statut === 'ouvert'; i++) {
   m = jeu.call('nego_echange', { cle, donne: [], demande: { salaire: Math.ceil(d.accord.salaire * 0.4 / 100) * 100 } });
   d = vue(m, cle);
  }
  assert.equal(d.statut, 'rompu'); assert.equal(d.humeur, 'rompu');
  assert.equal(d.echanges.at(-1).issue, 'rupture');
  assert.match(refus('nego_signer', { cle }), /mis fin/);
  assert.equal(vue(jeu.call('nego_ouvrir', { playerId: p.id, kind: 'renew' }), cle).statut, 'rompu', 'pas de reprise la même journée');
 } finally { jeu.fermer?.(); }
});

test('Recrues : joueur libre et achat entre clubs signés à l’accord trouvé', { timeout: 900000 }, () => {
 const jeu = ouvrir({ testVm: true, hebdomadaire: true });
 try {
  let m = creer(jeu, 102);
  const { lire, run } = outils(jeu);
  run('S.budgetTransferts.enveloppe=8e6;club().cash=3e7');
  // 1. Joueur libre.
  const plancher = lire("typeof budgetActif==='function'&&budgetActif()?budgetPlancherHebdo():1000");
  const libre = m.market.filter(x => x.available && x.agent).sort((a, b) => b.salary - a.salary)[0];
  assert.ok(libre && libre.salary >= plancher + 500, 'un joueur libre · plancher ' + plancher);
  const cle = 'recruit:' + libre.id;
  // La demande annoncée est le salaire auquel l’agent ouvre, plancher compris (petits salaires : 300 € affichés pour 1 000 €).
  const petit = m.market.filter(x => x.available && x.agent && x.id !== libre.id).sort((a, b) => a.salary - b.salary)[0];
  const annonce = x => x.salaireOuverture ?? x.salary;
  assert.ok(m.market.every(x => !x.available || annonce(x) >= 1000), 'aucune demande sous le plancher de l’agent');
  assert.equal(vue(jeu.call('nego_ouvrir', { playerId: petit.id, kind: 'recruit' }), 'recruit:' + petit.id).ouverture, annonce(petit));
  m = jeu.call('nego_ouvrir', { playerId: libre.id, kind: 'recruit' });
  assert.equal(vue(m, 'recruit:' + libre.id).ouverture, annonce(libre), 'la liste annonce l’ouverture');
  let d = vue(m, cle);
  assert.equal(d.libre, true); assert.equal(d.statut, 'ouvert');
  assert.ok(d.jetons.some(j => j.sujet === 'logement'), 'logement proposé à une recrue');
  m = jeu.call('nego_echange', { cle, donne: ['logement'], demande: { salaire: 100 } });
  d = vue(m, cle);
  const accord = d.accord;
  m = jeu.call('nego_signer', { cle });
  const q = m.squad.find(x => x.id === libre.id);
  assert.ok(q, 'il a signé'); assert.equal(q.salary, accord.salaire);
  if (accord.logement) assert.equal(q.avantagesContrat.logement, accord.logement);
  assert.equal(lire(`Object.values(S.affairesTransferts.affaires).find(a=>a.playerId===${JSON.stringify(libre.id)}).statut`), 'conclu');
  // 2. Achat entre clubs : indemnité acceptée par le club, contrat avec l'agent ici.
  // Club 102 : depuis l'écart de 5 points (20/12/2026), les joueurs de 300 k€ et plus refusent tous de venir (vedettes-petits-clubs.cjs) ;
  // ce refus est hors du sujet de la négociation et neutralisé pour l'achat.
  lire("(vedetteRefus=()=>'',true)");
  const [c] = lire(`(()=>{const mk=nativeSystems.domain('interclubMarket'),v=budgetTransfertsVue();
   return mk.project().candidates.filter(c=>!c.releaseReason&&c.reason!=='Il vise un club plus ambitieux'&&!c.clause&&c.fee<=v.disponible*0.8&&c.fee>=300000&&c.fee<=2e6).slice(0,1).map(c=>({id:c.id,sellerId:c.clubId,fee:c.fee}));})()`);
  assert.ok(c, 'un joueur achetable');
  let a = jeu.call('affaire_offre', { playerId: c.id, sellerId: c.sellerId, fee: Math.ceil(c.fee * 1.3 / 10000) * 10000 }).meta.affaire;
  if (a.etape === 2) a = jeu.call('affaire_accepter_demande', { id: a.id }).meta.affaire;
  assert.equal(a.etape, 3, 'étape du contrat');
  const cle2 = 'recruit:' + c.id;
  m = jeu.call('nego_ouvrir', { playerId: c.id, kind: 'recruit', id: a.id });
  d = vue(m, cle2);
  assert.equal(d.affaireId, a.id); assert.equal(d.libre, false);
  assert.ok(!d.jetons.some(j => j.sujet === 'prime'), 'pas de prime de signature dans un achat');
  m = jeu.call('nego_signer', { cle: cle2 });
  const af = m.clubLife.affairesTransferts.affaires.find(x => x.id === a.id);
  assert.equal(af.statut, 'conclu');
  assert.equal(lire(`S.affairesTransferts.affaires[${JSON.stringify(a.id)}].contrat.salaire`), d.accord.salaire);
 } finally { jeu.fermer?.(); }
});

test('Ancienne carrière : sans négociation donnant-donnant, rien ne change', { timeout: 900000 }, () => {
 const jeu = ouvrir({ testVm: true, hebdomadaire: true });
 try {
  const m = creer(jeu, 29);
  const { lire } = outils(jeu);
  assert.equal(lire('S.negoDonnant===undefined'), true, 'rien écrit tant qu’on ne négocie pas');
  assert.equal(lire('budgetMasse(club())'), lire('club().players.reduce((s,p)=>s+p.salary,0)'));
  assert.deepEqual(m.clubLife.negoDonnant.dossiers, {});
  // Discussion de l'ancien écran en cours : elle reste lisible et l'ouverture ne la casse pas.
  const p = m.squad.find(x => x.renewal?.available && x.salary >= 1500);
  const r = jeu.call('extend_contract', { playerId: p.id, salary: 1000, years: p.renewal.minYears, confirmed: true });
  const n0 = r.squad.find(x => x.id === p.id).renewal.negotiation;
  assert.ok(n0, 'discussion de l’ancien écran');
  const m2 = jeu.call('nego_ouvrir', { playerId: p.id, kind: 'renew' });
  assert.ok(vue(m2, 'renew:' + p.id));
  jeu.call('save');
  assert.equal(lire('nativeSystems.domain(\'negoDonnant\').validate(S)'), true);
 } finally { jeu.fermer?.(); }
});

test('Prime de match contre salaire : pesée, raison dite, ancienne règle rejouée, même suite après rechargement', { timeout: 900000 }, () => {
 const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
 const dataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-nego-prime-'));
 let jeu = ouvrir({ testVm: true, hebdomadaire: true, dataDir });
 try {
  creer(jeu, 29);
  const { lire } = outils(jeu);
  // Essais dans le moteur, dossier et tournures remis à l'identique ensuite : rien n'est écrit dans la carrière.
  const r = lire(`(()=>{const D=nativeSystems.domain('negoDonnant'),garde=JSON.stringify(S.negoDonnant??null),out=[];
   for(const p of club().players.filter(p=>!p.espoirLoan).sort((a,b)=>b.salary-a.salary).slice(0,24)){
    const cle='renew:'+p.id;try{D.execute('nego_ouvrir',{playerId:p.id,kind:'renew'});}catch{continue;}
    const base=JSON.stringify(S.negoDonnant.dossiers[cle]),d0=JSON.parse(base);if(d0.statut!=='ouvert'||!d0.sujets.primeMatch)continue;
    const juste=D.primeHebdo(d0,{...d0.accord,primeMatch:d0.sujets.primeMatch.valeur}),l={juste,salaire:d0.accord.salaire,car:d0.caractere};
    for(const regle of ['avant','apres'])for(const f of [1,2,4]){globalThis.nativeAncienPrimePesee=regle==='avant';S.negoDonnant.dossiers[cle]=JSON.parse(base);
     const n=Math.max(100,Math.round(juste*f/100)*100);try{D.execute('nego_echange',{cle,donne:['primeMatch'],demande:{salaire:n}});}catch{continue;}
     const d=S.negoDonnant.dossiers[cle],e=d.echanges.at(-1);l[regle+f]={n,issue:e.issue,raison:e.raison||'',replique:e.replique,contre:e.contre?.salaire??null};
     // Reprendre sa contre-proposition vaut accord.
     if(e.contre){D.execute('nego_echange',{cle,donne:['primeMatch'],demande:{salaire:e.contre.salaire}});l[regle+f].repris=d.echanges.at(-1).issue;}}
    out.push(l);}
   delete globalThis.nativeAncienPrimePesee;const G=JSON.parse(garde);if(G)S.negoDonnant=G;else delete S.negoDonnant;return out;})()`);
  assert.ok(r.length >= 12, r.length + ' négociations');
  const tous = k => r.map(x => x[k]).filter(Boolean), part = (k, i) => tous(k).filter(x => x.issue === i).length / tous(k).length;
  assert.ok(part('avant1', 'accepte') >= 0.8, 'règle d’avant : presque toujours accepté');
  const nets = r.filter(x => x.apres2 && x.apres2.n >= x.juste * 1.8);
  assert.ok(nets.length >= 5 && nets.every(x => x.apres2.issue !== 'accepte'), 'deux fois ce que vaut la prime : jamais accepté');
  assert.ok(tous('apres4').every(x => x.issue !== 'accepte' && x.issue !== 'contre'), 'quatre fois : non, sans contre-proposition');
  assert.ok(part('apres1', 'accepte') > 0.2 && part('apres1', 'accepte') < 0.8, 'équitable : ni toujours oui, ni toujours non (' + part('apres1', 'accepte') + ')');
  for (const x of r) for (const k of ['apres1', 'apres2', 'apres4']) if (x[k]) {
   assert.equal(!!x[k].raison, x[k].issue !== 'accepte', 'raison dite quand ce n’est pas oui : ' + JSON.stringify(x[k]));
   assert.doesNotMatch(x[k].raison + x[k].replique, /[{}]|undefined|NaN/);
   if (x[k].repris) assert.equal(x[k].repris, 'accepte');
  }
  for (const x of tous('avant1')) assert.equal(x.raison, '', 'ancienne ligne : aucune raison');
  // Tournures : aucune ne revient avant que les autres aient servi.
  const dits = r.flatMap(x => ['apres1', 'apres2', 'apres4'].map(k => x[k])).filter(x => x?.issue === 'refuse').map(x => x.replique);
  for (let i = 1; i < dits.length; i++) assert.ok(!dits.slice(Math.max(0, i - 9), i).includes(dits[i]), 'tournure répétée : ' + dits[i]);
  // Par les commandes du jeu, puis rechargement : même dossier, même suite.
  const p = jeu.call('snapshot').squad.filter(x => x.renewal?.available).sort((a, b) => b.salary - a.salary)[0], cle = 'renew:' + p.id;
  jeu.call('nego_ouvrir', { playerId: p.id, kind: 'renew' });
  jeu.call('nego_echange', { cle, donne: ['primeMatch'], demande: { salaire: Math.round(p.salary * 0.12 / 100) * 100 } });
  const avant = lire('JSON.stringify(S.negoDonnant)');
  assert.ok(JSON.parse(avant).dossiers[cle].echanges[0].raison, 'refus ou contre-proposition expliqués');
  jeu.fermer(); jeu = ouvrir({ testVm: true, hebdomadaire: true, dataDir });
  jeu.call('snapshot');
  assert.equal(JSON.parse(jeu.bridge.vm.run('JSON.stringify(JSON.stringify(S.negoDonnant))')), avant, 'rechargée à l’identique');
 } finally { jeu.fermer?.(); fs.rmSync(dataDir, { recursive: true, force: true }); }
});
