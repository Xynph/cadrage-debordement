'use strict';
// Masse salariale des clubs gérés sur plusieurs saisons Monde : par club, masse, limite du club (aiRosterWageLimit), plafond de
// la ligue, caisse, dette, effectif, niveau moyen des 23 meilleurs, à la rentrée et en fin de saison ; et, à chaque intersaison,
// la même mesure après chaque étape (qui fait passer un club au-dessus de sa limite).
// Usage : node scripts/mesure-masses-clubs.cjs --graine 7 --saisons 5 [--club 29] [--depuis 2] --sortie m.json
const vm = require('node:vm'), runInContext = vm.runInContext;
vm.runInContext = (code, ctx, options) => runInContext(code, ctx, { ...options, timeout: Math.max(options?.timeout ?? 0, 600000) });
const fs = require('node:fs');
const { ouvrirSaison, jouerSaison, saisonSuivante } = require('../tests/helpers/carriere-reprise.cjs');
const args = process.argv.slice(2), opt = (n, d) => { const i = args.indexOf(n); return i >= 0 ? args[i + 1] : d; };
const GRAINE = Number(opt('--graine', 7)), SAISONS = Number(opt('--saisons', 5)), CLUB = Number(opt('--club', 29)), SORTIE = opt('--sortie', null), DEPUIS = Number(opt('--depuis', 1));
const { jeu, model: depart, garder } = ouvrirSaison({ graine: GRAINE, saison: DEPUIS, carriere: { club: CLUB } });
const run = src => jeu.bridge.vm.run(src);
const CLUBS = `JSON.stringify(S.clubs.filter(c=>c.id!==S.club&&nativeClubBudget.DIVISIONS[budgetLigue(c.id)]).map(c=>{
 const n=c.players.map(p=>p.rating).sort((a,b)=>b-a).slice(0,23),w=worldClub(c.id),cap=aiRosterLeagueCap(c);
 return {id:c.id,d:budgetLigue(c.id),masse:aiRosterPayroll(c),limite:aiRosterWageLimit(c),plafond:Number.isFinite(cap)?cap:null,cash:Math.round(c.cash),dette:Math.round(w?.debt||0),
  n:c.players.length,niv:Math.round(n.reduce((a,b)=>a+b,0)/Math.max(1,n.length)*100)/100,plancher:c.players.filter(p=>p.salary<=aiRosterFloorWage(c)).length};}))`;
const ETAPES = `(()=>{globalThis.__etapes=[];if(globalThis.__posees)return;globalThis.__posees=true;
 const releve=etape=>{const o={};for(const c of S.clubs)if(c.id!==S.club)o[c.id]=[aiRosterPayroll(c),aiRosterWageLimit(c),c.players.length];__etapes.push({etape,o});};
 globalThis.__releve=releve;
 for(const nom of ['worldEndSeason','careerSeasonEnd','rollDevelopmentYear','worldPrepareRenewalLiquidity','settleContracts','aiRosterContracts','calIAExecuter','calIAMasseBascule','newSeason','worldNewSeason','beginDevelopmentSeason','careerSeasonStart','promoteCover','refreshMarket','budgetAvantProfondeur','budgetProfondeur']){
  let f;try{f=eval(nom)}catch(e){continue}if(typeof f!=='function')continue;
  const w=function(){const r=f.apply(this,arguments);try{releve(nom)}catch(e){}return r;};try{eval(nom+'=w')}catch(e){}}
})()`;
// Relevé hebdomadaire (fin de semaine de championnat) : [journée, clubs au-dessus de leur limite, pire écart en %, identifiants].
const SEMAINES = `(()=>{globalThis.__semaines=[];const f=refreshMarket;refreshMarket=function(){const r=f.apply(this,arguments);
 try{let n=0,m=0;const ids=[];for(const c of S.clubs)if(c.id!==S.club){const e=aiRosterPayroll(c)/aiRosterWageLimit(c)-1;if(e>1e-9){n++;m=Math.max(m,e);ids.push(c.id);}}__semaines.push([S.season,S.round,n,Math.round(m*1000)/10,ids]);}catch(e){}return r;};})()`;
const lire = () => JSON.parse(run(CLUBS));
const rapport = { graine: GRAINE, saisons: [] };
run(SEMAINES);
let model = depart;
const ligne = (nom, L) => {
  const par = {};
  for (const c of L) { const x = (par[c.d] ||= { clubs: 0, au: 0, au3: 0, max: 0, plaf: 0, rouge: 0, dette: 0, n: 0, niv: 0 }); const r = c.masse / c.limite - 1; x.clubs++; if (r > 0) x.au++; if (r > .03) x.au3++; x.max = Math.max(x.max, r); if (c.plafond && c.masse > c.plafond) x.plaf++; if (c.cash < 0) x.rouge++; if (c.dette > 0) x.dette++; x.n += c.n; x.niv += c.niv; }
  console.log(nom);
  for (const [d, x] of Object.entries(par)) console.log('  ' + d.padEnd(10), `clubs ${x.clubs} >limite ${x.au} >3% ${x.au3} max ${(x.max * 100).toFixed(1)}% >plafond ${x.plaf} caisse<0 ${x.rouge} dette ${x.dette} effectif ${(x.n / x.clubs).toFixed(1)} niveau ${(x.niv / x.clubs).toFixed(2)}`);
};
for (let saison = DEPUIS; saison <= SAISONS; saison++) {
  const debut = lire(); ligne(`S${saison} rentrée`, debut);
  model = jouerSaison(jeu, model);
  const fin = lire(); ligne(`S${saison} fin`, fin);
  const x = { saison, debut, fin, semaines: JSON.parse(run('JSON.stringify(__semaines)')) };
  run('__semaines=[]');
  console.log('  semaines avec un club au-dessus : ' + x.semaines.filter(s => s[2]).length + '/' + x.semaines.length + ', au pire ' + Math.max(0, ...x.semaines.map(s => s[2])) + ' clubs, ' + Math.max(0, ...x.semaines.map(s => s[3])) + ' %');
  if (saison < SAISONS) { run(ETAPES); model = saisonSuivante(jeu); run('__releve("ouverture")'); x.etapes = JSON.parse(run('JSON.stringify(__etapes)')); garder(saison + 1); }
  rapport.saisons.push(x);
  if (SORTIE) fs.writeFileSync(SORTIE, JSON.stringify(rapport));
}
jeu.fermer();
