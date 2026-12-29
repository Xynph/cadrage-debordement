'use strict';
// Quota de joueurs formés et feuille composée par le staff (d29-quota, 29/12/2026, marque de journal quotaFeuille) :
//   1. le staff suit la moyenne de la saison : retard rattrapé, avance utilisable, réserve gardée ;
//      un international au repos ne coûte plus un formé sur la feuille ;
//   2. la feuille obtenue porte ce nombre de formés, sans que le XV perde plus que le niveau accepté ;
//   3. la veille du match, Gabi prévient quand l'effectif ne suffit pas, avec les points en jeu ;
//   4. une ligne de journal sans la marque garde la feuille et le silence d'avant.
const assert = require('node:assert/strict');
const test = require('node:test');
const { context } = require('./monde-harness.cjs');

let shared = null;
test.after(() => shared?.close());
function world() {
  if (!shared) {
    shared = context(827381, { selections: true });
    shared.toMatch(); shared.week(8);
    shared.run(`globalThis.essai={
     // Journées jouées avec \`marge\` formés de plus (ou de moins) que l'exigé au total.
     marge(m){const st=CDJiff.standing(S,S.club);S.jiff.counts[S.club]=[8,8*st.target+m];},
     // Effectif où seuls \`n\` joueurs sont formés : les moins forts, pour que le quota coûte (\`mele\` : un sur deux, à tous les niveaux).
     formes(n,mele=false){const c=S.clubs[S.club],l=c.players.slice().sort((a,b)=>a.rating-b.rating||(a.id<b.id?-1:1));l.forEach((p,i)=>CDJiff.setStatus(S,p.id,(mele?i%2===0&&i<2*n:i<n)?[1,0,5]:[0,0,0]));},
     feuille(){const c=S.clubs[S.club],f=buildSheet(c),ids=[...f.lineup,...f.bench],by=new Map(c.players.map(p=>[p.id,p]));
      const note=l=>l.reduce((t,id,k)=>t+nativePositionAptitudes.rating(by.get(id),k)*(.5+by.get(id).condition*.005),0)/15;
      return {f,n:ids.filter(id=>CDJiff.isJiff(S,by.get(id))).length,places:new Set(ids.filter(Boolean)).size,xv:note(f.lineup)};},
     ancien(fn){globalThis.nativeAncienQuotaFeuille=true;try{return fn();}finally{delete globalThis.nativeAncienQuotaFeuille;}},
     sansQuota(){const v=S.jiff.version;S.jiff.version=0;try{const f=buildSheet(S.clubs[S.club]);return f;}finally{S.jiff.version=v;}}};`);
    shared.base = shared.checkpoint();
  }
  shared.restore(shared.base);
  return shared;
}
const json = (h, source) => JSON.parse(h.run(`JSON.stringify((()=>{${source}})())`));

test('Objectif du staff : retard rattrapé, avance utilisable, rien pour un autre club ni une ligne d’avant', () => {
  const h = world();
  const r = json(h, `const c=S.clubs[S.club],lire=m=>{essai.marge(m);return {o:CDJiff.objectifStaff(S,c),st:CDJiff.standing(S,S.club)};};
   const autre=S.clubs[S.worldMode.leagues.elite.members.find(x=>x!==S.club)];
   return {juste:lire(0),retard:lire(-6),avance:lire(40),ancien:essai.ancien(()=>CDJiff.objectifStaff(S,c)),autre:CDJiff.objectifStaff(S,autre),derniere:(()=>{
    const f=S.worldMode.fixtures.filter(x=>x.phase==='league'&&x.competitionId==='elite'&&(x.homeId===S.club||x.awayId===S.club)).sort((a,b)=>a.week-b.week);
    S.worldMode.week=f.at(-1).week;S.jiff.counts[S.club]=[f.length-1,16*(f.length-1)];return {o:CDJiff.objectifStaff(S,c),st:CDJiff.standing(S,S.club)};})()};`);
  assert.equal(r.juste.st.nextIsLeague, true);
  assert.equal(r.juste.o.oblige, r.juste.st.target + 1, 'pile à l’exigé : un de plus, pour se faire une réserve');
  assert.ok(r.retard.o.oblige >= r.retard.st.need);
  assert.equal(r.derniere.o.oblige, r.derniere.st.target, 'dernière journée : plus de réserve à garder');
  assert.ok(r.retard.o.oblige > r.retard.st.target, 'en retard : plus que l’exigé');
  assert.ok(r.avance.o.oblige < r.avance.st.target && r.avance.o.oblige >= r.avance.st.need, 'en avance : moins, jamais sous le nécessaire');
  assert.equal(r.avance.o.confort, r.avance.st.target);
  assert.equal(r.ancien, null);
  assert.equal(r.autre, null, 'les clubs gérés gardent leur règle');
});

test('Feuille : le retard est rattrapé quand l’effectif le permet ; avant, le staff s’arrêtait à l’exigé', () => {
  const h = world();
  const r = json(h, `essai.formes(30,true);essai.marge(-6);const o=CDJiff.objectifStaff(S,S.clubs[S.club]);
   const avant=essai.ancien(()=>essai.feuille()),apres=essai.feuille();
   return {o,avant:avant.n,apres:apres.n,places:apres.places,cible:CDJiff.standing(S,S.club).target};`);
  assert.equal(r.places, 23, 'feuille complète, sans doublon');
  assert.ok(r.avant <= r.cible, 'avant : jamais plus que l’exigé ' + JSON.stringify(r));
  assert.ok(r.apres >= r.o.oblige && r.apres > r.avant, JSON.stringify(r));
});

test('Internationaux à faire souffler : leur relais ne fait plus passer la feuille sous le nombre visé', () => {
  const h = world();
  // Les joueurs à reposer sont tous formés ; à leur poste, le meilleur relais ne l'est pas toujours.
  const r = json(h, `const D=nativeSystems.domain('doublons'),repos=new Set(D.project().players.filter(p=>p.mustRest).map(p=>p.id));
   essai.formes(30,true);const c=S.clubs[S.club];for(const p of c.players)if(repos.has(p.id))CDJiff.setStatus(S,p.id,[1,0,5]);essai.marge(0);
   const o=CDJiff.objectifStaff(S,c),x=essai.feuille(),ids=[...x.f.lineup,...x.f.bench];
   return {repos:repos.size,o,n:x.n,places:x.places,alignes:ids.filter(id=>repos.has(id)).length,avant:essai.ancien(()=>essai.feuille()).n};`);
  assert.ok(r.repos > 0, 'la carrière du test a des internationaux à faire souffler');
  assert.equal(r.alignes, 0, 'ils soufflent toujours');
  assert.equal(r.places, 23);
  assert.ok(r.n >= r.o.oblige, JSON.stringify(r));
});

test('Feuille : le XV ne perd jamais plus que le niveau accepté pour le quota', () => {
  const h = world();
  for (const [formes, marge] of [[17, -6], [20, -6], [20, 0], [24, 0], [24, 20]]) {
    const r = json(h, `essai.formes(${formes});essai.marge(${marge});const c=S.clubs[S.club],o=CDJiff.objectifStaff(S,c),x=essai.feuille();
     const by=new Map(c.players.map(p=>[p.id,p])),libre=essai.sansQuota().lineup.reduce((t,id,k)=>t+nativePositionAptitudes.rating(by.get(id),k)*(.5+by.get(id).condition*.005),0)/15;
     return {niveau:o.niveau,perte:libre-x.xv,places:x.places,n:x.n};`);
    assert.equal(r.places, 23);
    assert.ok(r.perte <= r.niveau + 1e-6, `${formes} formés, marge ${marge} : ${JSON.stringify(r)}`);
  }
});

// Lettres de Gabi, la veille du prochain match de championnat.
const lettres = (h, formes, marge, { mode = 'staff', ancien = false } = {}) => json(h, `
 S.courrierSansLimite={version:2};S.manager.delegation.feuille='${mode}';S.manager.delegation.lineup=${mode === 'staff'};
 essai.formes(${formes});essai.marge(${marge});
 const st=CDJiff.standing(S,S.club),veille=new Date(Date.parse(st.nextDate+'T00:00:00Z')-86400000).toISOString().slice(0,10);
 const M=nativeSystems.domain('clubMail'),avant=new Date(Date.parse(veille+'T00:00:00Z')-86400000).toISOString().slice(0,10);
 // Toute première réception : mémoire seule.
 const lire=()=>{M.recevoir(S,avant);M.recevoir(S,veille);return S.clubMail.mails.filter(x=>x.type==='quota_feuille').map(x=>x.vars);};
 return ${ancien ? 'essai.ancien(lire)' : 'lire()'};`);

test('Veille du match : Gabi prévient quand l’effectif ne suffit pas, et seulement alors', () => {
  const [v] = lettres(world(), 12, 0);
  assert.ok(v, 'lettre attendue');
  assert.ok(v.alignes < v.besoin && v.points > 0 && /L’effectif n’en compte que 12/u.test(v.cause), JSON.stringify(v));
  assert.equal(lettres(world(), 34, 0).length, 0, 'assez de formés : rien');
  assert.equal(lettres(world(), 12, 0, { mode: 'manuel' }).length, 0, 'le manager compose : l’alerte de Composition suffit');
  assert.equal(lettres(world(), 12, 0, { ancien: true }).length, 0, 'ligne sans la marque : aucune lettre');
});
