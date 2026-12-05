'use strict';
// Demande unique d'une recrue (#1570), 2e relecture NO-GO du 05/12/2026, règle vRecrue 1 :
// 1. Achat direct (interclub_transfer) : le salaire réellement signé passe la marge A2R avant tout débit.
// 2. Contre-demande sauvegardée par main sous le salaire actuel : revalidée à la reprise (chiffre affiché = accepté).
// 3. Contre-demande d'une affaire perdue (joueur parti dans un club IA) : la ligne du nouveau vendeur l'ignore.
// 4. Minimum de l'agent au-dessus du plafond de 100 000 € pour toutes les durées : offre fermée, aucune contre-demande
//    impossible à soumettre.
// 5. Libre à petit salaire : contre-demande de l'agent au plancher de 1 000 €, comme le rapport de recherche ciblée.
// 6. Libre sans prime renseignée (ancienne sauvegarde) : devis, contrat et signature sans « Prime invalide ».
// Carrière Monde, Béziers, vitesse max ; états contrôlés par sondes en mémoire (stubs restaurés à chaque cas).
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const BEZIERS = 14;
const IM = `nativeSystems.domain('interclubMarket')`;
const POOL = `(typeof managerPool==='function'?managerPool():[...S.market,...S.economy.freeAgents])`;
const J = JSON.stringify;

function cas(nom, fn) {
  test(nom, { timeout: 900000 }, () => {
    const jeu = ouvrir({ testVm: true, hebdomadaire: true });
    try {
      creer(jeu, BEZIERS);
      const lire = s => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + s + ')'));
      jeu.bridge.vm.run('S.budgetTransferts.enveloppe=8e6;club().cash=3e7');
      jeu.call('save');
      fn(jeu, lire, s => jeu.bridge.vm.run(s));
    } finally { jeu.fermer(); }
  });
}
// Joueur achetable d'un autre club (sans clause, sans pré-contrat), le premier par identifiant qui passe `filtre`.
const achetable = (lire, filtre = 'true') => lire(`(()=>{const V=n=>nativeAffairesReglages.agent.saisonsDemandees.find(x=>n<=x.ageMax).saisons;
  for(const x of ${IM}.project().candidates.filter(x=>x.available&&!x.clause&&!x.clauseRequise&&!x.preContract&&x.salary<=90000).sort((a,b)=>(a.id<b.id?-1:1))){
   const p=S.clubs[x.clubId].players.find(q=>q.id===x.id),y=Math.max(1,Math.min(3,careerContractYears(p),V(p.age)));
   if(careerContractYears(p)>=1&&tonAgentPatience(p.id)>=3&&(${filtre}))return {...x,y};}
  return null;})()`);
const ligneListe = (lire, id) => lire(`${IM}.project().candidates.find(x=>x.id===${J(id)})`);
// Offre généreuse au club : l'affaire passe à l'étape 3 (contrat avec l'agent).
function etape3(jeu, c) {
  const args = { playerId: c.id, sellerId: c.clubId };
  jeu.call('affaire_devis', args);
  const a = jeu.call('affaire_offre', { ...args, fee: Math.ceil(c.fee * 1.08 / 10000) * 10000 }).meta.affaire;
  assert.equal(a.etape, 3, 'le club accepte : ' + J(a.echanges));
  return a;
}

cas('1. Achat direct : salaire signé au-delà de la marge A2R refusé, aucune indemnité débitée', (jeu, lire, run) => {
  const c = achetable(lire);
  assert.ok(c, 'un joueur achetable');
  const marge = Math.max(c.salary, Math.ceil(c.sourceSalary / 10) * 10) + 100;
  run(`globalThis.__a2r=a2rRefusRecrue;a2rRefusRecrue=w=>w>${marge}?'Marge salariale dépassée.':''`);
  try {
    const q = ligneListe(lire, c.id);
    assert.equal(q.available, true, 'offre possible au salaire demandé : ' + q.reason);
    const avant = lire('[club().cash,S.clubs[' + c.clubId + '].players.some(p=>p.id===' + J(c.id) + ')]');
    const r = jeu.brut('interclub_transfer', { playerId: c.id, sellerId: c.clubId, fee: q.fee, salary: marge + 900, sourceSalary: q.sourceSalary,
      contractEnd: q.contractEnd, context: lire(`${IM}.project().context`), confirmed: true });
    assert.equal(r.ok, false, 'salaire signé hors marge accepté');
    assert.match(String(r.error), /Marge salariale/);
    assert.deepEqual(lire('[club().cash,S.clubs[' + c.clubId + '].players.some(p=>p.id===' + J(c.id) + ')]'), avant, 'rien débité, joueur resté chez son club');
  } finally { run('a2rRefusRecrue=globalThis.__a2r'); }
});

cas('2. Contre-demande de main sous le salaire actuel : revalidée, le chiffre affiché est accepté', (jeu, lire, run) => {
  const c = achetable(lire, 'p.salary>=3000');
  assert.ok(c, 'un joueur payé au moins 3 000 €');
  const a = etape3(jeu, c);
  // Sauvegarde de main : contre-demande de l'agent à 88 % du salaire actuel.
  const bas = Math.round(c.sourceSalary * 0.88 / 10) * 10;
  run(`S.affairesTransferts.affaires[${J(a.id)}].agent.demande={salaire:${bas},saisons:${c.y}}`);
  jeu.call('save');
  const liste = ligneListe(lire, c.id).salary;
  const carte = lire(`nativeSystems.domain('affairesTransferts').project().affaires.find(x=>x.id===${J(a.id)}).agent.demande`);
  const devis = jeu.call('affaire_devis_contrat', { id: a.id }).meta.devis.agent.demande;
  assert.ok(liste >= c.sourceSalary, 'liste ' + liste + ' ≥ salaire actuel ' + c.sourceSalary);
  assert.equal(carte.salaire, liste, 'carte = liste');
  assert.equal(devis.salaire, liste, 'devis = liste');
  const r = jeu.call('affaire_contrat', { id: a.id, salaire: devis.salaire, saisons: devis.saisons }).meta.affaire;
  assert.equal(r.etape, 4, 'l’agent accepte le chiffre affiché : ' + J(r.echanges.slice(-2)));
});

cas('3. Affaire perdue (joueur parti dans un club IA) : la ligne du nouveau vendeur ignore l’ancienne contre-demande', (jeu, lire, run) => {
  const c = achetable(lire);
  assert.ok(c, 'un joueur achetable');
  const a = etape3(jeu, c);
  run(`S.affairesTransferts.affaires[${J(a.id)}].agent.demande={salaire:${Math.min(99000, c.salary + 777)},saisons:${c.y}}`);
  assert.equal(ligneListe(lire, c.id).salary, Math.min(99000, c.salary + 777), 'contre-demande ouverte reprise par la liste');
  // Le joueur rejoint un autre club IA (transfert entre clubs gérés).
  const autre = lire(`S.clubs.find(x=>x.id!==S.club&&x.id!==${c.clubId}).id`);
  run(`(()=>{const v=S.clubs[${c.clubId}],p=v.players.find(q=>q.id===${J(c.id)});v.players=v.players.filter(q=>q!==p);S.clubs[${autre}].players.push(p);})()`);
  assert.equal(lire(`nativeSystems.domain('affairesTransferts').project().affaires.find(x=>x.id===${J(a.id)}).statut`), 'perdu');
  const l1 = ligneListe(lire, c.id);
  assert.equal(l1.clubId, autre);
  run(`S.affairesTransferts.affaires[${J(a.id)}].statut='abandonne'`);
  assert.equal(l1.salary, ligneListe(lire, c.id).salary, 'même chiffre que sans l’affaire perdue');
});

cas('4. Minimum de l’agent au-dessus du plafond : offre fermée, aucune contre-demande impossible', (jeu, lire, run) => {
  const c = achetable(lire);
  assert.ok(c, 'un joueur achetable');
  const stub = id => run(`globalThis.__seuil=tonAgentSeuilAffaire;tonAgentSeuilAffaire=(b,i)=>i===${J(id)}?102000:globalThis.__seuil(b,i)`);
  const fin = () => run('tonAgentSeuilAffaire=globalThis.__seuil');
  stub(c.id);
  try {
    const q = ligneListe(lire, c.id);
    assert.equal(q.available, false, 'liste : offre fermée (salaire affiché ' + q.salary + ')');
    assert.match(q.reason, /plafond de 100 000/);
    const r = jeu.brut('affaire_offre', { playerId: c.id, sellerId: c.clubId, fee: Math.ceil(c.fee * 1.08 / 10000) * 10000 });
    assert.equal(r.ok, false, 'offre au club refusée d’emblée');
    assert.match(String(r.error), /plafond de 100 000/);
  } finally { fin(); }
  // Seuil passé au-dessus du plafond une fois le club d'accord : l'agent ferme, sans contre-demande à 102 000 €.
  const a = etape3(jeu, c);
  stub(c.id);
  try {
    const d = jeu.call('affaire_devis_contrat', { id: a.id }).meta.devis;
    assert.ok(!d.agent.demande || d.agent.demande.salaire <= 100000, 'demande affichée soumettable : ' + J(d.agent.demande));
    const r = jeu.call('affaire_contrat', { id: a.id, salaire: 100000, saisons: c.y }).meta.affaire;
    assert.ok(!r.agent.demande || r.agent.demande.salaire <= 100000, 'contre-demande soumettable : ' + J(r.agent.demande));
    assert.ok(r.echanges.every(e => e.unite !== 'eur_sem' || e.montant <= 100000), 'aucun montant hors plafond : ' + J(r.echanges.slice(-2)));
    assert.equal(r.statut, 'refuse', 'affaire fermée explicitement');
  } finally { fin(); }
});

cas('5. Libre à petit salaire : contre-demande au plancher de 1 000 €, comme la recherche ciblée', (jeu, lire, run) => {
  const libre = lire(`(()=>{const L=${POOL}.filter(p=>p&&p.age<=30&&careerContractYears(p)>=3&&Number.isSafeInteger(p.price));
    const p=L.sort((a,b)=>(a.id<b.id?-1:1))[0];return {id:p.id,pos:p.pos};})()`);
  run(`globalThis.__rw=reservationWage;globalThis.__aw=askingWage
    reservationWage=function(p,k,y){return p&&p.id===${J(libre.id)}&&k==='recruit'?800:globalThis.__rw.apply(this,arguments);};
    askingWage=function(p,k){return p&&p.id===${J(libre.id)}&&k==='recruit'?900:globalThis.__aw.apply(this,arguments);};
`);
  try {
    const rapport = lire(`(()=>{const p=${POOL}.find(q=>q.id===${J(libre.id)}),n=POS.indexOf(p.pos)+1;
      const job={cible:{position:n,role:null,minNote:0,minPotential:0,minAge:16},maxAge:60,budget:1e12,maxWage:1e9};
      const x=nativeSystems.domain('rechercheCiblee')._tests.candidats(S,job).find(r=>r.p.id===p.id);return x?x.salaire:null;})()`);
    assert.equal(rapport, 1000, 'rapport de recherche ciblée au plancher');
    const a = jeu.call('affaire_contrat', { playerId: libre.id, salaire: 700, saisons: 3 }).meta.affaire;
    assert.ok(a.agent?.demande, 'contre-demande : ' + J(a.echanges.slice(-2)));
    assert.equal(a.agent.demande.salaire, rapport, 'contre-demande = rapport');
    const contre = a.echanges.filter(e => e.de === 'agent' && e.kind === 'contre').at(-1);
    assert.equal(contre.montant, rapport, 'échange de l’agent = rapport');
  } finally { run('reservationWage=globalThis.__rw;askingWage=globalThis.__aw'); }
});

cas('6. Libre sans prime renseignée : devis, contrat et signature sans « Prime invalide »', (jeu, lire, run) => {
  const id = lire(`(()=>{const L=${POOL}.filter(p=>p&&p.age<=30&&careerContractYears(p)>=2&&askingWage(p,'recruit')<=20000);
    const p=L.sort((a,b)=>(a.id<b.id?-1:1))[0];delete p.price;return p.id;})()`);
  // La sauvegarde Monde refuse un marché sans prime : commandes du domaine appelées dans la VM (même code que le pont).
  const cmd = (c, p) => lire(`(()=>{try{return {ok:true,r:nativeSystems.domain('affairesTransferts').execute(${J(c)},${J(p)})};}catch(e){return {ok:false,error:e.message};}})()`);
  const r = cmd('affaire_devis_contrat', { playerId: id });
  assert.equal(r.ok, true, 'devis : ' + r.error);
  const d = r.r.devis;
  assert.ok(Number.isSafeInteger(d.prime), 'prime du devis : ' + d.prime);
  const c = cmd('affaire_contrat', { playerId: id, salaire: d.agent.demande.salaire, saisons: d.agent.demande.saisons });
  assert.equal(c.ok, true, 'contrat : ' + c.error);
  assert.equal(c.r.affaire.etape, 4, 'accord : ' + J(c.r.affaire.echanges.slice(-2)));
  const s = cmd('affaire_signer', { id: c.r.affaire.id });
  assert.equal(s.ok, true, 'signature : ' + s.error);
  assert.equal(s.r.affaire.statut, 'conclu');
  assert.equal(s.r.affaire.indemnite, d.prime, 'prime signée = prime du devis');
});
