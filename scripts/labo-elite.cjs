'use strict';
// Banc rapide de la tenue de l'élite (≈ 30 s la saison) : semaines d'entraînement, vieillissement, retraites et centres réels ; ni match ni
// marché réels (temps de jeu et signatures forfaitaires). Pour dégrossir seulement : après la saison 7, il sous-estime beaucoup la montée des
// jeunes (30/12/2026 : 33 joueurs à 90 et plus en saison 11 contre plus de 50 en carrière simulée) et ses clubs se vident. Un réglage se décide avec
// scripts/mesure-elite.cjs --vite (≈ 4 min la saison).
// Usage : node --max-old-space-size=3000 scripts/labo-elite.cjs . <graine> <saisons> [ancien]
const {ouvrirSaison}=require(require('node:path').resolve(process.argv[2])+'/tests/helpers/carriere-reprise.cjs');const N=+process.argv[4]||19,ancien=process.argv[5]==='ancien';
const {jeu}=ouvrirSaison({graine:+process.argv[3],carriere:{club:29,detailedLeagues:[]},options:{projectionMinimale:true}});const run=s=>jeu.bridge.vm.run(s);
const rel=()=>JSON.parse(run(`JSON.stringify((()=>{const P=[...S.clubs.flatMap(c=>c.players),...S.economy.freeAgents];const n=P.map(p=>[roleNote(p),p.age,p.dev.potential,/^(youth|small|depth)-/.test(p.id)]);const c=(a,b)=>n.filter(x=>x[0]>=a&&x[0]<b).length;const pa={};for(const x of n)if(x[2]>=90&&x[1]<=30)pa[x[1]]=(pa[x[1]]||0)+1;return {n90:c(90,200),n85:c(85,90),n80:c(80,85),n75:c(75,80),n70:c(70,75),crees:n.filter(x=>x[0]>=90&&x[3]).length,tot:n.length,pa}})())`));
run('save=()=>{};'+(ancien?'globalThis.nativeAncienEliteStable=true;':''));
for(let s=1;s<=N;s++){const r=rel(),t=Date.now();console.log('S'+s,r.n90+'/'+r.n85+'/'+r.n80+'/'+r.n75+'/'+r.n70,'créés',r.crees,'tot',r.tot,JSON.stringify(r.pa));
 if(s===N)break;
 run(`(()=>{const equipes=S.clubs.map(c=>{const v=c.players.slice().sort((a,b)=>roleNote(b)-roleNote(a)),f={};return v.filter(p=>{f[p.pos]=(f[p.pos]||0)+1;return f[p.pos]<=2}).map((p,i)=>[p,f[p.pos]])});
 for(let w=1;w<=46;w++){S.trained=false;for(const c of S.clubs)for(const p of c.players){p.condition=88;p.injury=0;if(p.physicalLoad)p.physicalLoad.fatigue=15}trainWeek();
  if(w<=30)for(const c of S.clubs){const vu={};for(const p of c.players.slice().sort((a,b)=>b.rating-a.rating)){const k=vu[p.pos]=(vu[p.pos]||0)+1;const m=k===1?52:k===2?22:0;if(m){p.dev.minutes+=m;p.dev.appearances++;growPlayer(p,m/80*.12*ageGrowth(p)*.88*growthFitnessFactor(p),false)}}}}
 rollDevelopmentYear();S.season++;S.history=[];S.trained=false;beginDevelopmentSeason();S.development.academy=S.development.academy.slice(-60);delete S.academyReport;
 for(const c of S.clubs)if(c.id!==S.club)aiRosterMeritPromotions(c);

 // marché simplifié : chaque libre, du meilleur au moins bon, signe dans le club à court dont le 20e joueur est juste sous son niveau
 {const niv=S.clubs.map(c=>[c,c.players.map(p=>p.rating).sort((a,b)=>b-a)[19]||45]);const libres=S.economy.freeAgents.slice().sort((a,b)=>b.rating-a.rating),pris=new Set();
 for(const p of libres){let m=null,e=99;for(const [c,n] of niv){if(c.players.length>=46)continue;const d=Math.abs(p.rating-n-1);if(d<e){e=d;m=c}}if(!m||e>10)continue;pris.add(p.id);p.price=undefined;delete p.price;p.salary=p.salary||2000;p.joinedSeason=S.season;p.joinedRound=0;m.players.push(p)}
 S.economy.freeAgents=S.economy.freeAgents.filter(p=>!pris.has(p.id));}
 for(const c of S.clubs)for(const p of c.players)p.contractEnd=S.season+2;})()`);
 console.error((Date.now()-t)/1000|0,'s');}
