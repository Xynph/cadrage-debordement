'use strict';
const files=Object.freeze([]),commands=Object.freeze(['manager_plan_lineup','manager_plan_scenario','manager_plan_goal']);
// Intentions only. No call to a lineup setter, transfer, growth or RNG function.
// Écran « Préparer la suite » retiré (31/12/2026) : seul manager_plan_scenario est encore envoyé par le jeu (« Tester un
// contrat », Planificateur). manager_plan_lineup et manager_plan_goal restent acceptées pour rejouer les anciens journaux et
// garder les anciennes sauvegardes ; leurs données restent dans la carrière mais ne sont plus projetées.
function factory(){
 const copy=x=>JSON.parse(JSON.stringify(x));
 const obj=x=>x!==null&&typeof x==='object'&&!Array.isArray(x);
 const shape=(x,keys)=>obj(x)&&Object.keys(x).length===keys.length&&Object.keys(x).every(k=>keys.includes(k));
 const int=(x,a,b)=>Number.isSafeInteger(x)&&x>=a&&x<=b;
 const id=x=>typeof x==='string'&&/^[A-Za-z0-9:_-]{1,240}$/.test(x)&&!['__proto__','constructor','prototype'].includes(x);
 const check=(x,m)=>{if(!x)throw Error('Préparation du manager : '+m+'.');};
 const week=()=>S.worldMode?.week??S.franceMode?.week??S.round;
 const context=()=>({season:S.season,week:week(),club:S.club});
 const current=()=>S.managerPlanning?.season===S.season&&S.managerPlanning.club===S.club?S.managerPlanning:null;
 function validate(s){
  if(!s||s.managerPlanning===undefined)return true;
  const p=s.managerPlanning;
  check(shape(p,['version','season','club','lineups','scenario','goal'])&&p.version===1&&int(p.season,1,s.season)&&int(p.club,0,s.clubs.length-1),'en-tête invalide');
  check(Array.isArray(p.lineups)&&p.lineups.length<=3,'trois compositions au maximum');
  const fixtures=new Set();for(const l of p.lineups){check(shape(l,['fixtureId','slots'])&&id(l.fixtureId)&&!fixtures.has(l.fixtureId)&&Array.isArray(l.slots)&&l.slots.length===23&&l.slots.every(p=>p===null||id(p)),'composition invalide');const ids=l.slots.filter(p=>p!==null);check(new Set(ids).size===ids.length,'joueur répété');fixtures.add(l.fixtureId);
   for(let slot=0;slot<23;slot++){const player=s.clubs[p.club].players.find(x=>x.id===l.slots[slot]);if(player)check(slot<15?slotEligible(player,slot):benchEligible(player,slot-15),'composition importée : poste non qualifié');}
  }
  check(Array.isArray(p.scenario)&&p.scenario.length<=8,'huit opérations au maximum');
  const people=new Set();for(const o of p.scenario){check(shape(o,['kind','playerId','years','salary','fee'])&&['renew','recruit','promote'].includes(o.kind)&&id(o.playerId)&&!people.has(o.playerId)&&int(o.years,1,3)&&int(o.salary,0,1000000)&&int(o.fee,0,1000000000),'hypothèse contractuelle invalide');people.add(o.playerId);}
  check(p.goal===null||shape(p.goal,['metric','target','startedAt'])&&['lineouts','scrums','penalties'].includes(p.goal.metric)&&Number.isFinite(p.goal.target)&&p.goal.target>=0&&p.goal.target<=100&&int(p.goal.startedAt,0,10000000),'objectif invalide');return true;
 }
 function project(){
  if(typeof S==='undefined'||!S)return {context:null,settings:null};
  const p=current();
  const loans=[S.v78to81,...Object.values(S.nativeAcademy?.offices||{}).map(o=>o.v78to81)].flatMap(o=>o?.loans||[]).filter(l=>l.season===S.season&&(l.from===S.club||l.to===S.club)).filter((l,i,a)=>a.findIndex(x=>x.id===l.id)===i).map(l=>{
   const player=S.clubs[l.to]?.players.find(p=>p.id===l.id);
   return {id:l.id,from:l.from,to:l.to,returnSeason:S.season+1,player:player?{id:player.id,name:player.name,pos:player.pos,age:player.age,salary:player.salary,contractEnd:player.contractEnd??null}:null};
  });
  return {context:context(),settings:p?copy(p):null,loans};
 }
 function execute(command,payload){
  check(typeof S!=='undefined'&&!!S,'aucune carrière');
  const fields={manager_plan_lineup:['context','fixtureId','slot','playerId'],manager_plan_scenario:['context','operations'],manager_plan_goal:['context','metric','target']}[command];
  check(fields&&shape(payload,fields)&&shape(payload.context,['season','week','club'])&&Object.entries(context()).every(([k,v])=>payload.context[k]===v),'contexte périmé ou champs invalides');
  check(!S.live&&S.phase!=='ended','planning indisponible pendant le match ou après la saison');
  const p=current()?copy(current()):{version:1,season:S.season,club:S.club,lineups:[],scenario:[],goal:null};
  if(command==='manager_plan_lineup'){
   check(id(payload.fixtureId)&&(int(payload.slot,0,22)||payload.slot===null&&payload.playerId===null)&&(payload.playerId===null||id(payload.playerId)),'case invalide');
   if(payload.playerId!==null){const player=S.clubs[S.club].players.find(x=>x.id===payload.playerId);check(player&&(payload.slot<15?slotEligible(player,payload.slot):benchEligible(player,payload.slot-15)),'poste non qualifié ou joueur absent');}
   let row=p.lineups.find(l=>l.fixtureId===payload.fixtureId);
   if(!row){check(p.lineups.length<3,'retire une ancienne composition avant d’en préparer une autre');row={fixtureId:payload.fixtureId,slots:Array(23).fill(null)};p.lineups.push(row);}
   if(payload.slot===null)row.slots.fill(null);else row.slots[payload.slot]=payload.playerId;
   if(row.slots.every(x=>x===null))p.lineups=p.lineups.filter(l=>l!==row);
  }else if(command==='manager_plan_scenario')p.scenario=copy(payload.operations);
  else p.goal=payload.metric===null&&payload.target===null?null:{metric:payload.metric,target:payload.target,startedAt:(S.history||[]).length};
  validate({...S,managerPlanning:p});S.managerPlanning=p;return {managerPlanningReceipt:{command}};
 }
 return {project,execute,validate,installHooks:()=>true};
}
const finite=x=>typeof x==='number'&&Number.isFinite(x);
const copy=x=>JSON.parse(JSON.stringify(x));
const publicPlayer=p=>Object.fromEntries(['id','name','pos','age','salary','fee','contractEnd','condition','injury','suspension','rating','ratingRange','potential','potentialRange','knowledge'].filter(k=>p[k]!==undefined).map(k=>[k,copy(p[k])]));
// Première occurrence de chaque identifiant (même résultat que findIndex, en temps linéaire :
// le vivier mondial compte plusieurs milliers de joueurs et la projection tourne à chaque commande).
const candidatesOf=model=>{const seen=new Set();return [...(model.market||[]),...(model.clubLife?.interclubMarket?.candidates||[])].filter(p=>{const id=p.id;if(seen.has(id))return false;seen.add(id);return true;});};
function project(model){
 const domain=model.clubLife?.managerPlanning||{},settings=domain.settings||{},own=model.squad||[],club=model.club?.id;
 const candidates=candidatesOf(model);
 const academy=(model.decisions?.development?.academy||[]).filter(p=>!p.sansContrat).map(publicPlayer);
 const finance=model.clubLife?.clubStrategy?.finance||{};
 const weeks=finite(finance.weeksPerSeason)&&finance.weeksPerSeason>0?finance.weeksPerSeason:null;
 let upFront=0,weeklyWages=own.every(p=>finite(p.salary))?own.reduce((n,p)=>n+p.salary,0):null,totalCommitment=weeks===null?null:0;
 const operations=(settings.scenario||[]).map(o=>{
  const source=(o.kind==='renew'?own:o.kind==='promote'?academy:candidates).find(p=>p.id===o.playerId);
  const borrowed=o.kind==='renew'&&(domain.loans||[]).some(l=>l.id===o.playerId&&l.to===club&&l.from!==club),available=!!source&&!borrowed;
  if(available){upFront+=o.fee;if(weeklyWages!==null)weeklyWages+=o.salary-(o.kind==='renew'?source.salary:0);if(totalCommitment!==null)totalCommitment+=o.fee+o.salary*weeks*o.years;}
  return {...o,contractStart:model.meta?.season,contractEnd:model.meta?.season+o.years-1,player:source?publicPlayer(source):null,available,reason:borrowed?'Prêt entrant : aucune prolongation du contrat propriétaire établie.':source?'':'Source absente : hypothèse exclue des totaux.'};
 });
 const season=model.meta?.season;
 const horizons=[{id:'now',label:'Maintenant',season},{id:'end',label:'Fin de saison',season},{id:'next',label:'Saison suivante',season:season+1}].map((h,i)=>{
  const loans=domain.loans||[];
  const roster=own.filter(p=>i<2||(!finite(p.contractEnd)||p.contractEnd>season)&&!loans.some(l=>l.id===p.id&&l.to===club&&l.from!==club));
  const planned=roster.map(publicPlayer);
  if(i===2)for(const loan of loans.filter(l=>l.from===club&&l.to!==club&&l.returnSeason===season+1&&l.player)){
   if(!planned.some(p=>p.id===loan.id)&&(!finite(loan.player.contractEnd)||loan.player.contractEnd>season))planned.push({...publicPlayer(loan.player),loanReturn:true});
  }
  if(i>0)for(const o of operations.filter(o=>o.available)){
   const pi=planned.findIndex(p=>p.id===o.playerId);if(pi>=0)planned.splice(pi,1);
   if(i<2||o.contractEnd>=season+1)planned.push({...copy(o.player),salary:o.salary,contractEnd:o.contractEnd,scenario:true});
  }
  const positions=[...new Set(own.map(p=>p.pos))].map(pos=>({pos,count:planned.filter(p=>p.pos===pos).length}));
  return {...h,players:planned,positions,expiring:planned.filter(p=>p.contractEnd===season).length,unknownContracts:planned.filter(p=>!finite(p.contractEnd)).length,weeklyWages:planned.every(p=>finite(p.salary))?planned.reduce((n,p)=>n+p.salary,0):null};
 });
 return {available:!!model.meta?.hasCareer||!!model.club,editable:!!model.club&&!model.live&&model.meta?.phase!=='ended',context:domain.context??null,academy,settings:copy(settings),scenario:{operations,upFront,weeklyWages,totalCommitment,weeksPerSeason:weeks,incomplete:operations.some(o=>!o.available)||weeklyWages===null||weeks===null},horizons};
}
// Trois prochaines rencontres publiées : seules acceptées par manager_plan_lineup (calculées à la commande, jamais au rendu).
const nextFixtureIds=model=>{const club=model.club?.id;return (model.calendar||[]).filter(f=>!f.played&&f.id&&(f.home?.id===club||f.away?.id===club)&&(typeof f.date!=='string'||!model.meta?.today||f.date>=model.meta.today)).sort((a,b)=>String(a.date||'').localeCompare(String(b.date||''))||(a.week??0)-(b.week??0)||String(a.id).localeCompare(String(b.id))).slice(0,3).map(f=>f.id);};
function validateRequest(model,command,payload){
 const p=project(model);
 if(command==='manager_plan_lineup'&&!nextFixtureIds(model).includes(payload.fixtureId)&&!(payload.playerId===null&&p.settings.lineups?.some(f=>f.fixtureId===payload.fixtureId)))throw Error('Rencontre absente des trois prochaines rencontres publiées.');
 if(command==='manager_plan_scenario'){
  if(!Array.isArray(payload.operations))throw Error('Hypothèses invalides.');
  for(const o of payload.operations){
   const unchanged=p.settings.scenario?.some(old=>['kind','playerId','years','salary','fee'].every(k=>old[k]===o[k]));
   if(unchanged)continue;
   const source=(o.kind==='renew'?model.squad||[]:o.kind==='promote'?p.academy:candidatesOf(model)).find(p=>p.id===o.playerId);if(!source)throw Error('Joueur absent du dossier de préparation.');
   if(o.kind==='renew'&&(model.clubLife?.managerPlanning?.loans||[]).some(l=>l.id===o.playerId&&l.to===model.club.id&&l.from!==model.club.id))throw Error('Prêt entrant : le contrat propriétaire ne peut pas être prolongé dans ce scénario.');
  }
 }
}
module.exports={files,commands,factory,project,validateRequest};
