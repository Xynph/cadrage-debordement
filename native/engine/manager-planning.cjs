'use strict';
// Tactique › Préparation › « Préparer la suite » : équipes préparées pour les trois prochaines rencontres, essais de contrats
// (Effectif › Planificateur) et objectif tactique. Une équipe préparée reste une intention, sauf `manager_plan_apply`.
//  - manager_plan_sheet {context, fixtureId, slots[23]} : l'équipe préparée entière, en une commande (31/12/2026). Les équipes
//    des matchs passés ne comptent plus parmi les trois permises : elles sont retirées ici.
//  - manager_plan_apply {context, fixtureId, ecraser} : l'équipe préparée devient la vraie feuille, avec les contrôles de
//    set_lineup (gestion.cjs) ; un joueur devenu impossible laisse sa place vide et le reçu dit pourquoi. Une feuille déjà
//    faite n'est remplacée qu'avec `ecraser`.
//  - manager_plan_lineup : ancienne commande, une place à la fois ; gardée telle quelle pour rejouer les journaux écrits avant.
const files=Object.freeze([]),commands=Object.freeze(['manager_plan_lineup','manager_plan_scenario','manager_plan_goal','manager_plan_sheet','manager_plan_apply']);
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
 const apte=(player,slot)=>slot<15?slotEligible(player,slot):benchEligible(player,slot-15);
 // Pourquoi set_lineup refuserait ce joueur à cette place aujourd'hui (mêmes contrôles, gestion.cjs) ; null s'il l'accepte.
 function refus(playerId,slot){
  const player=S.clubs[S.club].players.find(p=>p.id===playerId);
  if(!player)return 'parti';
  if(player.injury)return 'blesse';
  if(player.suspension>0)return 'suspendu';
  if(!clubMatchEligible(player))return 'absent';
  if(feuilleMode()!=='historique'&&typeof CDWorldCareer!=='undefined'&&CDWorldCareer.active(S)&&CDWorldCareer.clubReleaseOn(S,player.id))return 'selection';
  return apte(player,slot)?null:'poste';
 }
 // Vraie feuille que donnerait une équipe préparée aujourd'hui : {slots[23], refus:[{slot, id, motif}]}.
 function feuilleDe(row){
  const slots=Array(23).fill(null),ecartes=[];
  row.slots.forEach((playerId,slot)=>{
   if(playerId===null)return;
   let motif=refus(playerId,slot);
   if(!motif){
    slots[slot]=playerId;
    if(typeof CDWorldJapanQuota!=='undefined'&&!CDWorldJapanQuota.nominations(S,S.clubs[S.club],slots.slice(0,15),slots.slice(15),{partial:true})){slots[slot]=null;motif='quota';}
   }
   if(motif)ecartes.push({slot,id:playerId,motif});
  });
  return {slots,refus:ecartes};
 }
 // Joueurs prêtés ailleurs (centre et professionnels) et joueurs préparés qui ne sont plus au club.
 function horsEffectif(p){
  const own=new Set(S.clubs[S.club].players.map(x=>x.id)),vus=new Map();
  const chercher=playerId=>{for(const c of S.clubs){const x=c.players.find(q=>q.id===playerId);if(x)return x;}return null;};
  const ajouter=(playerId,nom,motif,vers)=>{
   if(own.has(playerId)||vus.has(playerId))return;
   const x=chercher(playerId);
   if(x||nom)vus.set(playerId,{id:playerId,name:x?.name??nom,pos:x?.pos??null,motif,club:S.clubs[vers]?.name??null});
  };
  for(const l of S.pretsPros?.prets||[])if(l.statut==='en-cours'&&l.saison===S.season&&l.de===S.club)ajouter(l.joueur,l.nom,'pret',l.vers);
  for(const o of [S.v78to81,...Object.values(S.nativeAcademy?.offices||{}).map(o=>o.v78to81)])for(const l of o?.loans||[])if(l.season===S.season&&l.from===S.club&&l.to!==S.club)ajouter(l.id,null,'pret',l.to);
  for(const l of p?.lineups||[])for(const playerId of l.slots)if(playerId!==null&&!own.has(playerId)&&!vus.has(playerId))vus.set(playerId,{id:playerId,name:chercher(playerId)?.name??null,pos:null,motif:'parti',club:null});
  return [...vus.values()];
 }
 function project(){
  if(typeof S==='undefined'||!S)return {context:null,settings:null,slots:[],goalRows:[]};
  const p=current(),players=S.clubs[S.club].players;
  const goalRows=p?.goal?(S.history||[]).slice(p.goal.startedAt).filter(r=>r.pair?.includes(S.club)&&(r.season===undefined||r.season===S.season)).slice(-40).map(r=>{
   const side=r.pair.indexOf(S.club),opponent=r.pair[1-side];
   return {fixtureId:r.fixtureId??null,week:r.week??r.round??null,phase:r.phase??null,opponent,opponentName:S.clubs[opponent]?.name??'Adversaire',home:side===0,neutral:r.neutral??null,score:r.score??null,stats:copy(r.stats?.[side]||{}),events:(r.events||[]).filter(e=>['lineout','scrum','penalty'].includes(e.scene?.kind??e.kind)).slice(-30).map(e=>({minute:e.minute??null,kind:e.scene?.kind??e.kind,text:e.text??''}))};
  }):[];
  const loans=[S.v78to81,...Object.values(S.nativeAcademy?.offices||{}).map(o=>o.v78to81)].flatMap(o=>o?.loans||[]).filter(l=>l.season===S.season&&(l.from===S.club||l.to===S.club)).filter((l,i,a)=>a.findIndex(x=>x.id===l.id)===i).map(l=>{
   const player=S.clubs[l.to]?.players.find(p=>p.id===l.id);
   return {id:l.id,from:l.from,to:l.to,returnSeason:S.season+1,player:player?{id:player.id,name:player.name,pos:player.pos,age:player.age,salary:player.salary,contractEnd:player.contractEnd??null}:null};
  });
  return {context:context(),settings:p?copy(p):null,slots:players.map(p=>({id:p.id,eligible:Array.from({length:23},(_,slot)=>slot).filter(slot=>slot<15?slotEligible(p,slot):benchEligible(p,slot-15))})),goalRows,loans,
   horsEffectif:horsEffectif(p),reprises:S.live||S.phase==='ended'?{}:Object.fromEntries((p?.lineups||[]).map(l=>[l.fixtureId,feuilleDe(l)]))};
 }
 // Équipe préparée entière : remplace celle de la rencontre. `nativePlanRencontres` : rencontres montrées au manager et
 // rencontres encore à jouer, relevées par le worker avant la commande (validateRequest), au rejeu comme en jeu.
 function preparer(p,payload){
  const {fixtureId,slots}=payload,own=S.clubs[S.club].players;
  check(id(fixtureId)&&Array.isArray(slots)&&slots.length===23&&slots.every(x=>x===null||id(x)),'composition invalide');
  const avant=p.lineups.find(l=>l.fixtureId===fixtureId);
  // Un joueur parti depuis peut rester dans l'équipe préparée tant que le manager n'y touche pas ; il ne s'y ajoute pas.
  slots.forEach((playerId,slot)=>{if(playerId===null)return;const player=own.find(x=>x.id===playerId);check(player?apte(player,slot):avant?.slots.includes(playerId),'poste non qualifié ou joueur absent');});
  const connues=globalThis.nativePlanRencontres;
  let gardees=p.lineups.filter(l=>l.fixtureId!==fixtureId&&(!connues||connues.aJouer.includes(l.fixtureId)));
  if(connues&&gardees.length>2)gardees=gardees.filter(l=>connues.montrees.includes(l.fixtureId));
  p.lineups=slots.some(x=>x!==null)?[...gardees,{fixtureId,slots:copy(slots)}]:gardees;
 }
 function appliquer(p,payload){
  const row=p.lineups.find(l=>l.fixtureId===payload.fixtureId);
  check(row,'aucune équipe préparée pour cette rencontre');check(typeof payload.ecraser==='boolean','confirmation invalide');
  const {slots,refus:ecartes}=feuilleDe(row),actuelle=[...S.lineup,...S.reserves];
  check(slots.some(x=>x!==null),'aucun joueur de cette équipe n’est disponible');
  check(payload.ecraser||actuelle.every((x,slot)=>!x||x===slots[slot]),'ta feuille est déjà faite, confirme son remplacement');
  S.lineup=slots.slice(0,15);S.reserves=slots.slice(15);
  // Mêmes suites que set_lineup : repos décidé par le manager, jeune du centre qui n'est plus sur la feuille.
  if(typeof nativePositionAptitudes!=='undefined')slots.forEach((playerId,slot)=>{if(playerId!==(actuelle[slot]??null))nativePositionAptitudes.noterRepos?.(S.clubs[S.club],slot,actuelle[slot]??null,playerId);});
  if(typeof nativeSystems!=='undefined')nativeSystems.domain('espoirsMatch')?.returnOwn(S);
  return {managerPlanningReceipt:{command:'manager_plan_apply',fixtureId:row.fixtureId,poses:slots.filter(x=>x!==null).length,refus:ecartes}};
 }
 function execute(command,payload){
  check(typeof S!=='undefined'&&!!S,'aucune carrière');
  const fields={manager_plan_lineup:['context','fixtureId','slot','playerId'],manager_plan_scenario:['context','operations'],manager_plan_goal:['context','metric','target'],manager_plan_sheet:['context','fixtureId','slots'],manager_plan_apply:['context','fixtureId','ecraser']}[command];
  check(fields&&shape(payload,fields)&&shape(payload.context,['season','week','club'])&&Object.entries(context()).every(([k,v])=>payload.context[k]===v),'contexte périmé ou champs invalides');
  check(!S.live&&S.phase!=='ended','planning indisponible pendant le match ou après la saison');
  const p=current()?copy(current()):{version:1,season:S.season,club:S.club,lineups:[],scenario:[],goal:null};
  if(command==='manager_plan_apply')return appliquer(p,payload);
  if(command==='manager_plan_sheet')preparer(p,payload);
  else if(command==='manager_plan_lineup'){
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
// Jours pleins entre deux dates ISO ; null si l'une manque.
const ecartJours=(a,b)=>{const n=Math.round((Date.parse(String(b).slice(0,10))-Date.parse(String(a).slice(0,10)))/86400000);return Number.isFinite(n)?n:null;};
// Absents connus aujourd'hui pour une rencontre : `sur` faux quand le blessé devrait être revenu d'ici là. `rang` : 0 pour la
// prochaine rencontre (une suspension se compte en matchs). Rien n'est deviné : seules les listes de sélection annoncées comptent.
function absencesDe(f,rang,players,convocations,today){
 const rows=[];
 for(const p of players){
  const camp=convocations.find(c=>(c.id??c.playerId)===p.id&&typeof f.date==='string'&&(!c.from||c.from<=f.date)&&(!c.returnDate||f.date<c.returnDate));
  const jours=ecartJours(today,f.date);
  if(p.suspension>rang)rows.push({id:p.id,motif:'suspendu',sur:true,reste:p.suspension});
  else if(camp)rows.push({id:p.id,motif:'selection',sur:true,retour:camp.returnDate??null});
  else if(p.injury>0)rows.push({id:p.id,motif:'blesse',sur:jours===null||jours<Math.ceil(p.injury)*7,reste:p.injury});
 }
 return rows;
}
const candidatesOf=model=>{const seen=new Set();return [...(model.market||[]),...(model.clubLife?.interclubMarket?.candidates||[])].filter(p=>{const id=p.id;if(seen.has(id))return false;seen.add(id);return true;});};
// Rencontres du club encore à jouer, la plus proche d'abord.
function aVenir(model){
 const club=model.club?.id,today=model.meta?.today;
 return (model.calendar||[]).filter(f=>!f.played&&f.id&&(f.home?.id===club||f.away?.id===club)&&(typeof f.date!=='string'||!today||f.date>=today)).sort((a,b)=>String(a.date||'').localeCompare(String(b.date||''))||(a.week??0)-(b.week??0)||String(a.id).localeCompare(String(b.id)));
}
// Équipe préparée du prochain match face à la vraie feuille : places qui resteraient vides et pourquoi, feuille à remplacer,
// feuille déjà identique. null sans équipe préparée.
function repriseDe(model,domain,fixture){
 const plan=fixture?.filled?domain.reprises?.[fixture.id]:null;if(!plan)return null;
 const feuille=(model.selection?.slots||[]).map(s=>s.playerId??null);
 return {fixtureId:fixture.id,poses:plan.slots.filter(Boolean).length,refus:plan.refus.map(x=>({...x})),
  ecrase:feuille.some((x,slot)=>x!==null&&x!==plan.slots[slot]),pareil:plan.slots.every((x,slot)=>x===(feuille[slot]??null))};
}
function project(model){
 const domain=model.clubLife?.managerPlanning||{},settings=domain.settings||{},own=model.squad||[],club=model.club?.id;
 const byId=new Map(own.map(p=>[p.id,p]));
 const slots=new Map((domain.slots||[]).map(p=>[p.id,p.eligible]));
 const players=own.map(p=>({...publicPlayer(p),eligible:slots.get(p.id)||[]}));
 const calls=model.international?.availability?.players||[];
 const relations=new Map((model.clubLife?.relationships?.players||[]).map(p=>[p.id,p]));
 const promiseMinutes=new Map((model.clubLife?.relationships?.promiseOptions||[]).map(p=>[p.id,p.minutes]));
 const convocations=[...calls,...(model.international?.availability?.announced||[])],today=model.meta?.calendarToday??model.meta?.today;
 const fixtures=aVenir(model).slice(0,3).map((f,rang)=>{
  const draft=settings.lineups?.find(l=>l.fixtureId===f.id),lineup=draft?.slots||Array(23).fill(null),warnings=[];
  for(const id of lineup.filter(Boolean)){
   const p=byId.get(id);if(!p){warnings.push('Un joueur prévu a quitté l’effectif.');continue;}
   if(p.injury>0)warnings.push(p.name+' : blessé actuellement ; retour à confirmer.');
   if(p.suspension>0)warnings.push(p.name+' : suspension actuelle à vérifier.');
   const call=calls.find(c=>c.id===id||c.playerId===id);
   if(call&&(!f.date||!call.returnDate||f.date<call.returnDate))warnings.push(p.name+' : sélection confirmée, retour '+(call.returnDate||'non renseigné')+'.');
  }
  const promises=players.filter(p=>relations.get(p.id)?.promise).map(p=>({id:p.id,name:p.name,promise:copy(relations.get(p.id).promise),targetMinutes:promiseMinutes.get(relations.get(p.id).promise.target)??null,planned:lineup.includes(p.id)}));
  return {id:f.id,date:f.date??null,week:f.week??null,home:f.home,away:f.away,slots:lineup.slice(),filled:lineup.filter(Boolean).length,warnings,promises,absences:absencesDe(f,rang,own,convocations,today)};
 });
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
 const goal=settings.goal?goalProjection(settings.goal,domain.goalRows||[]):null;
 return {available:!!model.meta?.hasCareer||!!model.club,editable:!!model.club&&!model.live&&model.meta?.phase!=='ended',context:domain.context??null,fixtures,reprise:repriseDe(model,domain,fixtures[0]),horsEffectif:copy(domain.horsEffectif||[]),players,candidateCount:candidates.length,academy,staleLineups:(settings.lineups||[]).filter(l=>!fixtures.some(f=>f.id===l.fixtureId)),settings:copy(settings),scenario:{operations,upFront,weeklyWages,totalCommitment,weeksPerSeason:weeks,incomplete:operations.some(o=>!o.available)||weeklyWages===null||weeks===null},horizons,goal,notice:'Intentions de préparation : aucune feuille officielle, signature ou dépense n’est modifiée. Les disponibilités seront revérifiées le jour du match.'};
}
function goalProjection(goal,source){
 const metric=goal.metric,kind={lineouts:'lineout',scrums:'scrum',penalties:'penalty'}[metric];
 let attempts=0,won=0,total=0,measuredMatches=0;
 const rows=source.map(r=>{
  const stats=r.stats||{},valid=metric==='penalties'?finite(stats.penalties)&&stats.penalties>=0:finite(stats[metric])&&stats[metric]>0&&finite(stats[metric+'Won'])&&stats[metric+'Won']>=0&&stats[metric+'Won']<=stats[metric];
  if(valid){measuredMatches++;if(metric==='penalties')total+=stats.penalties;else{attempts+=stats[metric];won+=stats[metric+'Won'];}}
  return {...r,value:valid?(metric==='penalties'?stats.penalties:100*stats[metric+'Won']/stats[metric]):null,events:(r.events||[]).filter(e=>e.kind===kind)};
 });
 return {...goal,rows,measuredMatches,value:measuredMatches?(metric==='penalties'?total/measuredMatches:100*won/attempts):null,notice:'Suivi des matchs depuis le choix de cet objectif, dans la limite de 40 matchs. À lire avec prudence : la préparation n’explique pas tout.'};
}
function validateRequest(model,command,payload){
 const p=project(model);
 if(['manager_plan_sheet','manager_plan_apply'].includes(command)){
  const montrees=p.fixtures.map(f=>f.id);
  if(!montrees.includes(payload.fixtureId))throw Error('Rencontre absente des trois prochaines rencontres publiées.');
  if(command==='manager_plan_apply'&&montrees[0]!==payload.fixtureId)throw Error('Seule l’équipe du prochain match peut devenir la feuille.');
  return {montrees,aJouer:aVenir(model).map(f=>f.id)};
 }
 if(command==='manager_plan_lineup'&&!p.fixtures.some(f=>f.id===payload.fixtureId)&&!(payload.playerId===null&&p.settings.lineups?.some(f=>f.fixtureId===payload.fixtureId)))throw Error('Rencontre absente des trois prochaines rencontres publiées.');
 if(command==='manager_plan_scenario'){
  if(!Array.isArray(payload.operations))throw Error('Hypothèses invalides.');
  for(const o of payload.operations){
   const unchanged=p.settings.scenario?.some(old=>['kind','playerId','years','salary','fee'].every(k=>old[k]===o[k]));
   if(unchanged)continue;
   const source=(o.kind==='renew'?p.players:o.kind==='promote'?p.academy:candidatesOf(model)).find(p=>p.id===o.playerId);if(!source)throw Error('Joueur absent du dossier de préparation.');
   if(o.kind==='renew'&&(model.clubLife?.managerPlanning?.loans||[]).some(l=>l.id===o.playerId&&l.to===model.club.id&&l.from!==model.club.id))throw Error('Prêt entrant : le contrat propriétaire ne peut pas être prolongé dans ce scénario.');
  }
 }
 return null;
}
module.exports={files,commands,factory,project,validateRequest};
