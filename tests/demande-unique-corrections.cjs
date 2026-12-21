'use strict';
// Corrections de la demande unique d'une recrue (#1570, relecture NO-GO du 05/12/2026), règle vRecrue 1. Périmètre réduit
// (05/12 soir) : marge, seuil, contre-demandes et crans de l'agent restent ceux de main (tests/demande-unique-garde-fous.cjs).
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

cas('3. Pré-contrat : même chiffre que la liste « Entre clubs »', (jeu, lire) => {
  const pre = lire(`(()=>{const avant=calRaisonPreContrat;calRaisonPreContrat=()=>'';
    try{return ${IM}.project().candidates.filter(x=>x.preContract&&x.preContract.available).map(x=>[x.id,x.salary,x.preContract.salary]);}
    finally{calRaisonPreContrat=avant;}})()`);
  assert.ok(pre.length > 0, 'joueurs en fin de contrat');
  // Au-delà de 100 000 € (plafond des propositions), le pré-contrat garde le plafond.
  const ecarts = pre.filter(([, l, p]) => Math.min(100000, l) !== p);
  assert.deepEqual(ecarts.slice(0, 5), [], 'liste = pré-contrat (' + ecarts.length + ' écarts sur ' + pre.length + ')');
  assert.ok(pre.every(([, , p]) => p >= 1000 && p <= 100000), 'chiffre entre 1 000 et 100 000 €');
});

cas('4 et 5. Libres de la recherche ciblée : demande courante, 1 000 € au moins, ancienne sauvegarde sans prime', (jeu, lire) => {
  // Un libre qui négocie avec Béziers : une vedette refuse un club dont elle dépasse de 5 points les 15 meilleurs (#1947) ;
  // avec un XV plus fort de 5 points, la liste garde des libres qui demandent 3 000 € et plus.
  jeu.bridge.vm.run('for (const p of club().players.slice().sort((a, b) => b.rating - a.rating).slice(0, 15)) { p.rating += 5; if (p.dev) p.dev.potential = Math.max(p.dev.potential, p.rating); }');
  jeu.call('save');
  const libre = lire(`(()=>{const L=${POOL}.filter(p=>p&&p.age<=33&&careerContractYears(p)>=1&&Number.isSafeInteger(p.price)&&askingWage(p,'recruit')>=3000&&vedetteRefus(p)==='');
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
