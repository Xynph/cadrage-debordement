'use strict';
// 1er juillet, budget de saison (carrière Monde) : un club géré ne prolonge qu'avec l'argent que la clôture des
// comptes lui versera vraiment (prime de classement, apport du propriétaire, amende), pas avec l'ancienne
// dotation forfaitaire de 2,5 M€ que la bascule ne verse plus.
const {test} = require('node:test'), assert = require('node:assert/strict');
const {ouvrir, creer} = require('./helpers/carriere-monde.cjs');

// Deux clubs gérés, un seul contrat finissant chacun, placés au 1er juillet de la saison en cours. Le premier a
// 2 M€ de découvert et personne pour les combler ; le second est à court mais son propriétaire couvrira ses pertes.
const SCENARIO = `(()=>{
 const [sec,soutenu]=S.clubs.filter(c=>c.id!==S.club&&c.players.length>30);
 const preparer=(c,cash,compte)=>{
  const k=S.clubBudget.clubs[c.id];
  k.rang=k.taille=k.taille||14;
  for(const p of c.players)p.contractEnd=S.season+3;
  const p=c.players[0];p.contractEnd=S.season;p.age=25;p.dev.retireAge=36;
  c.cash=cash;Object.assign(k,compte(k));
  return {club:c,p,avant:cash,indemnite:Math.round(p.salary*2/1000)*1000};
 };
 const cas=[
  preparer(sec,-2000000,()=>({type:'association',enveloppe:0,rallonge:0,depart:0,reserve:1000000})),
  preparer(soutenu,100000,()=>({type:'mecene',enveloppe:8000000,rallonge:0,depart:5000000,reserve:2000000})),
 ];
 calContratsIAJuillet();
 const apres=cas.map(x=>({id:x.club.id,prolonge:x.p.contractEnd>S.season&&x.club.players.includes(x.p),
  indemnite:x.indemnite,depense:x.avant-x.club.cash}));
 budgetCloturer(true);
 return JSON.stringify(apres.map(x=>({...x,apresCloture:S.clubs[x.id].cash})));
})()`;

test('July 1: a managed club only renews with money the season closing will really pay', () => {
  const jeu = ouvrir({testVm: true, hebdomadaire: true, rapide: true});
  try {
    creer(jeu);
    const [sec, soutenu] = JSON.parse(jeu.bridge.vm.run(SCENARIO));
    assert.equal(sec.prolonge, false, 'no renewal fee paid with money that never arrives');
    assert.equal(sec.depense, 0);
    assert.equal(soutenu.prolonge, true, 'the owner contribution due at closing still counts');
    assert.equal(soutenu.depense, soutenu.indemnite, 'only the fee leaves the treasury: the provision cancels out');
    assert.ok(soutenu.apresCloture >= 0, 'treasury after closing: ' + soutenu.apresCloture);
  } finally { jeu.fermer(); }
});
