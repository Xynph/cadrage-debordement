'use strict';
// Corrections de la demande unique d'une recrue (#1570, relecture NO-GO du 05/12/2026), règle vRecrue 1 :
// 1. « Faire une offre » n'est pas grisé par la demande affichée quand un salaire plus bas (au moins le salaire actuel)
//    reste possible sous la marge salariale ; il l'est encore quand même le salaire actuel la dépasse.
// 2. Le seuil de l'agent et ses contre-demandes ne tombent jamais sous le salaire actuel d'un joueur sous contrat.
// 3. Pré-contrat : même chiffre que la liste « Entre clubs » (plafond de 100 000 € compris).
// 4. Libre dans la recherche ciblée : demande courante du devis après une contre-demande, jamais sous 1 000 €.
// 5. Libre sans prime renseignée (ancienne sauvegarde) : la recherche ciblée calcule son salaire sans erreur.
// Carrière Monde, Béziers, vitesse max.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const BEZIERS = 14;
const IM = `nativeSystems.domain('interclubMarket')`;
const POOL = `(typeof managerPool==='function'?managerPool():[...S.market,...S.economy.freeAgents])`;

// Carrière Béziers, trésorerie et enveloppe larges ; fn(jeu, lire).
function cas(nom, fn) {
  test(nom, { timeout: 900000 }, () => {
    const jeu = ouvrir({ testVm: true, hebdomadaire: true });
    try {
      creer(jeu, BEZIERS);
      const lire = s => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + s + ')'));
      jeu.bridge.vm.run('S.budgetTransferts.enveloppe=8e6;club().cash=3e7');
      jeu.call('save');
      fn(jeu, lire);
    } finally { jeu.fermer(); }
  });
}

cas('1. Marge salariale : offre possible tant que le salaire actuel y tient, demande affichée en avertissement', (jeu, lire) => {
  const c1 = lire(`${IM}.project().candidates.filter(x=>x.available&&!x.clause&&x.salary>=Math.ceil(x.sourceSalary/10)*10+200)
    .sort((a,b)=>(b.salary-b.sourceSalary)-(a.salary-a.sourceSalary)||(a.id<b.id?-1:1))[0]`);
  assert.ok(c1, 'un joueur dont la demande dépasse son salaire actuel');
  const avecMarge = marge => lire(`(()=>{const avant=a2rRefusRecrue;a2rRefusRecrue=w=>w>${marge}?'Marge salariale dépassée.':'';
    try{return ${IM}.project().candidates.find(x=>x.id===${JSON.stringify(c1.id)});}finally{a2rRefusRecrue=avant;}})()`);
  const entre = avecMarge(c1.salary - 10);
  assert.equal(entre.salary, c1.salary, 'chiffre affiché inchangé');
  assert.equal(entre.available, true, 'offre possible sous la marge (actuel ' + c1.sourceSalary + ', demande ' + c1.salary + ') : ' + entre.reason);
  assert.match(String(entre.salaryWarning || ''), /Marge salariale/, 'la marge reste signalée');
  const sous = avecMarge(Math.ceil(c1.sourceSalary / 10) * 10 - 10);
  assert.equal(sous.available, false, 'même le salaire actuel dépasse la marge : grisé');
});

cas('2. Seuil et contre-demande de l’agent jamais sous le salaire actuel', (jeu, lire) => {
  const c2 = lire(`(()=>{const V=n=>nativeAffairesReglages.agent.saisonsDemandees.find(x=>n<=x.ageMax).saisons;
    const c=${IM}.project().candidates.filter(x=>x.available&&!x.clause&&!x.clauseRequise);
    for(const x of c.sort((a,b)=>(a.id<b.id?-1:1))){const p=S.clubs[x.clubId].players.find(q=>q.id===x.id);
     const y=Math.max(1,Math.min(3,careerContractYears(p),V(p.age))),min=tonAgentSeuilAffaire(reservationWage(p,'recruit',y),p.id);
     if(min<p.salary-200&&min-100>=Math.max(1000,x.salary*0.72)&&tonAgentPatience(p.id)>=3)return {...x,y,min};}
    return null;})()`);
  assert.ok(c2, 'un joueur dont le minimum de l’agent est sous son salaire actuel');
  const args = { playerId: c2.id, sellerId: c2.clubId };
  jeu.call('affaire_devis', args);
  let a = jeu.call('affaire_offre', { ...args, fee: Math.ceil(c2.fee * 1.08 / 10000) * 10000 }).meta.affaire;
  assert.equal(a.etape, 3, 'le club accepte');
  a = jeu.call('affaire_contrat', { id: a.id, salaire: c2.min - 100, saisons: c2.y }).meta.affaire;
  const contre = a.echanges.filter(e => e.de === 'agent' && e.kind === 'contre').at(-1);
  assert.ok(contre, 'contre-demande de l’agent : ' + JSON.stringify(a.echanges.slice(-2)));
  assert.ok(contre.montant >= c2.sourceSalary, 'contre-demande ' + contre.montant + ' ≥ salaire actuel ' + c2.sourceSalary);
  const devis = jeu.call('affaire_devis_contrat', { id: a.id }).meta.devis;
  assert.ok(devis.agent.demande.salaire >= c2.sourceSalary, 'demande affichée ≥ salaire actuel');
  a = jeu.call('affaire_contrat', { id: a.id, salaire: Math.ceil(c2.sourceSalary / 10) * 10 - 10, saisons: c2.y }).meta.affaire;
  assert.notEqual(a.etape, 4, 'sous le salaire actuel, l’agent n’accepte pas');
});

cas('3. Pré-contrat : même chiffre que la liste « Entre clubs »', (jeu, lire) => {
  const pre = lire(`(()=>{const avant=calRaisonPreContrat;calRaisonPreContrat=()=>'';
    try{return ${IM}.project().candidates.filter(x=>x.preContract&&x.preContract.available).map(x=>[x.id,x.salary,x.preContract.salary]);}
    finally{calRaisonPreContrat=avant;}})()`);
  assert.ok(pre.length > 0, 'joueurs en fin de contrat');
  const ecarts = pre.filter(([, l, p]) => l !== p);
  assert.deepEqual(ecarts.slice(0, 5), [], 'liste = pré-contrat (' + ecarts.length + ' écarts sur ' + pre.length + ')');
  assert.ok(pre.every(([, l]) => l >= 1000 && l <= 100000), 'chiffre entre 1 000 et 100 000 €');
});

cas('4 et 5. Libres de la recherche ciblée : demande courante, 1 000 € au moins, ancienne sauvegarde sans prime', (jeu, lire) => {
  const libre = lire(`(()=>{const L=${POOL}.filter(p=>p&&p.age<=33&&careerContractYears(p)>=1&&Number.isSafeInteger(p.price)&&askingWage(p,'recruit')>=3000);
    const p=L.sort((a,b)=>(a.id<b.id?-1:1))[0];return {id:p.id,pos:p.pos};})()`);
  const cible = `(()=>{const p=${POOL}.find(q=>q.id===${JSON.stringify(libre.id)}),n=POS.indexOf(p.pos)+1;
    const job={cible:{position:n,role:null,minNote:0,minPotential:0,minAge:16},maxAge:60,budget:1e12,maxWage:1e9};
    const x=nativeSystems.domain('rechercheCiblee')._tests.candidats(S,job).find(r=>r.p.id===p.id);return x?x.salaire:null;})()`;
  // Tous les libres du vivier : au moins 1 000 €.
  const bas = lire(`(()=>{const out=[];for(let n=1;n<=15;n++){const job={cible:{position:n,role:null,minNote:0,minPotential:0,minAge:16},maxAge:60,budget:1e12,maxWage:1e9};
    for(const x of nativeSystems.domain('rechercheCiblee')._tests.candidats(S,job))if(!x.club&&x.salaire<1000)out.push([x.p.id,x.salaire]);}return out;})()`);
  assert.deepEqual(bas.slice(0, 5), [], 'libres sous 1 000 € : ' + bas.length);
  const dl = jeu.call('affaire_devis_contrat', { playerId: libre.id }).meta.devis;
  assert.equal(lire(cible), Math.max(1000, dl.agent.demande.salaire), 'recherche ciblée = ouverture du devis libre');
  const offre = Math.max(1000, Math.ceil(dl.agent.demande.salaire * 0.8 / 10) * 10);
  const al = jeu.call('affaire_contrat', { playerId: libre.id, salaire: offre, saisons: dl.agent.demande.saisons }).meta.affaire;
  assert.ok(al.agent?.demande, 'contre-demande de l’agent du libre : ' + JSON.stringify(al.echanges.slice(-2)));
  assert.notEqual(al.agent.demande.salaire, dl.agent.demande.salaire, 'la contre-demande change le chiffre');
  assert.equal(lire(cible), Math.max(1000, al.agent.demande.salaire), 'recherche ciblée = demande courante du devis libre');
  // Ancienne sauvegarde : libre sans prime (price absent).
  const sansPrime = lire(`(()=>{const L=${POOL}.filter(p=>p&&p.id!==${JSON.stringify(libre.id)});
    const p=L.sort((a,b)=>(a.id<b.id?-1:1))[0];delete p.price;const n=POS.indexOf(p.pos)+1;
    const job={cible:{position:n,role:null,minNote:0,minPotential:0,minAge:16},maxAge:60,budget:1e12,maxWage:1e9};
    try{const x=nativeSystems.domain('rechercheCiblee')._tests.candidats(S,job).find(r=>r.p.id===p.id);return {ok:true,salaire:x?x.salaire:null};}
    catch(e){return {ok:false,erreur:e.message};}})()`);
  assert.equal(sansPrime.ok, true, 'libre sans prime : ' + sansPrime.erreur);
  assert.ok(sansPrime.salaire >= 1000, 'libre sans prime : salaire calculé (' + sansPrime.salaire + ')');
});
