'use strict';
// Pyramide d'une carrière Monde sur plusieurs saisons (cadence hebdomadaire, mode rapide) : relevé au début de chaque saison.
// Meilleurs joueurs (part des joueurs créés par le jeu, salaires, notes), niveau des 23 meilleurs par championnat, libres.
// Usage : node --max-old-space-size=3000 scripts/mesure-pyramide.cjs --graine 7 --saisons 8 --sortie m.json
const fs = require('node:fs');
const { ouvrirSaison, jouerSaison, saisonSuivante } = require('../tests/helpers/carriere-reprise.cjs');
const args = process.argv.slice(2), opt = (n, d) => { const i = args.indexOf(n); return i >= 0 ? args[i + 1] : d; };
const GRAINE = Number(opt('--graine', 7)), SAISONS = Number(opt('--saisons', 8)), CLUB = Number(opt('--club', 29)), SORTIE = opt('--sortie', null);

let { jeu, model } = ouvrirSaison({ graine: GRAINE, carriere: { club: CLUB } });
const run = src => jeu.bridge.vm.run(src);
run('globalThis.__depart=new Set(S.clubs.flatMap(c=>c.players.map(p=>p.id)))');
const RELEVE = `JSON.stringify((()=>{
 const moy=v=>v.length?Math.round(v.reduce((a,b)=>a+b,0)/v.length*100)/100:null,med=v=>v.length?[...v].sort((a,b)=>a-b)[v.length>>1]:null;
 const P=[],ligues={};
 for(const c of S.clubs){const l=CDWorldCareer.leagueId(S,c.id),n=c.players.map(p=>roleNote(p));(ligues[l]||=[]).push(moy([...n].sort((a,b)=>b-a).slice(0,23)));
  c.players.forEach((p,i)=>P.push({p,l,n:n[i],g:!__depart.has(p.id),s:p.salary,club:c.name}));}
 for(const p of S.economy.freeAgents)P.push({p,l:'libre',n:roleNote(p),g:!__depart.has(p.id),s:null,club:''});
 P.sort((a,b)=>b.n-a.n);
 const T=P.slice(0,30),C=P.filter(x=>x.l!=='libre'),F=P.filter(x=>x.l==='libre');
 const BAS=new Set(['accession','nationale','champ','jlo-d2']);
 return {saison:S.season,
  crees30:T.filter(x=>x.g).length,crees100:P.slice(0,100).filter(x=>x.g).length,salaireMed30:med(T.filter(x=>x.s!=null).map(x=>x.s)),
  max:P.slice(0,4).map(x=>[x.p.name,x.p.age,Math.round(x.n*10)/10,x.p.dev?.potential??null,x.s,x.l,x.g?1:0]),note30:moy(T.map(x=>x.n)),
  n85:P.filter(x=>x.n>=85).length,n90:P.filter(x=>x.n>=90).length,bas88:C.filter(x=>x.n>=88&&BAS.has(x.l)).length,
  jeunes90:P.filter(x=>x.p.age<=21&&x.n>=90).length,pot93:P.filter(x=>x.g&&x.p.age<=21&&x.p.dev?.potential>=93).length,
  monde:moy(C.map(x=>x.n)),joueurs:C.length,libres:F.length,libres75:F.filter(x=>x.n>=75).length,
  ligues:Object.fromEntries(Object.entries(ligues).map(([l,v])=>[l,moy(v)]))};
})())`;

const releves = [];
const relever = () => {
  const r = JSON.parse(run(RELEVE)); releves.push(r);
  if (SORTIE) fs.writeFileSync(SORTIE, JSON.stringify({ graine: GRAINE, club: CLUB, releves }));
  const { ligues, max, ...reste } = r;
  console.log(JSON.stringify({ ...reste, max: max[0], elite: ligues.elite, accession: ligues.accession, nationale: ligues.nationale, champ: ligues.champ, jlo2: ligues['jlo-d2'] }));
};
relever();
for (let n = 1; n < SAISONS; n++) {
  model = jouerSaison(jeu, model);
  model = saisonSuivante(jeu);
  relever();
}
jeu.fermer?.();
