'use strict';
// Sonde temporaire (mesure) : postes du budget et toute sortie de caisse de chaque club, sur une saison.
const POSE = `(()=>{globalThis.__sd={p:{},c:{},f:{}};Error.stackTraceLimit=9;
 const N=nativeClubBudget,plus=(o,id,k,v)=>{const x=o[id]||={};x[k]=(x[k]||0)+v;};globalThis.__plus=plus;
 const idDe=k=>S.clubBudget?.clubs?.indexOf(k)??-1;
 nativeClubBudget={...N,
  compter(k,e,m,cl){const id=idDe(k);if(id>=0)for(const x of e)plus(__sd.p,id,x.title.slice(x.title.lastIndexOf(' · ')+(x.title.includes(' · ')?3:1)),x.amount);return N.compter(k,e,m,cl);},
  cloture(a){const r=N.cloture(a),id=idDe(a.compte);if(id>=0&&!a.compte.clos&&/budgetCloturer/.test(new Error().stack))__sd.f[id]={saison:S.season,depart:a.compte.depart,tresorerie:a.tresorerie,rang:a.rang,taille:a.taille,division:a.division,type:a.compte.type,enveloppe:a.compte.enveloppe,reserve:a.compte.reserve,rembourse:a.compte.rembourse||0,masse:a.compte.masse,prime:r.prime,amende:r.amende,apport:r.apport,resultat:r.resultat,decouvert:r.decouvert,recettes:a.compte.recettes,charges:a.compte.charges};return r;}};
 return 0;})()`;
const INST = `(()=>{let n=0;for(const c of S.clubs){const d=Object.getOwnPropertyDescriptor(c,'cash');if(d.get)continue;n++;let v=d.value;const id=c.id;
 Object.defineProperty(c,'cash',{enumerable:true,configurable:true,get(){return v;},set(x){const e=x-v;v=x;if(e&&Number.isFinite(e)){const s=(new Error().stack||'').split('\\n').slice(2).map(l=>(/at (?:async )?(?:Object\\.)?([\\w$.]+) /.exec(l)||[])[1]).filter(f=>f&&!/^(Array|Map|Set)\\./.test(f)).slice(0,3).join('<');__plus(__sd.c,id,S.phase+'|'+s+(e>0?'|+':'|-'),e);}}});}return n;})()`;
const LIRE = `(()=>{const o={essai:globalThis.__essai?JSON.parse(JSON.stringify(__essai)):null,postes:__sd.p,caisse:__sd.c,cloture:__sd.f};__sd.p={};__sd.c={};__sd.f={};return o;})()`;
module.exports = { POSE, INST, LIRE };
