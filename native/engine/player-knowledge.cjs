'use strict';
// True sporting values stay in S. This factory is shared by the VM and the
// final, detached protocol projection. It never draws random numbers or dates.
function factory(){
 const VERSION=1,LIMIT=32000,BLOCK=2000;
 const object=x=>!!x&&typeof x==='object'&&!Array.isArray(x);
 const number=x=>typeof x==='number'&&Number.isFinite(x);
 const integer=(x,a,b)=>Number.isSafeInteger(x)&&x>=a&&x<=b;
 const id=x=>typeof x==='string'&&/^[A-Za-z0-9:_-]{1,180}$/.test(x);
 const copy=x=>JSON.parse(JSON.stringify(x));
 // Copie d'une valeur déjà issue de JSON (projection détachée) : même résultat que copy, sans
 // repasser par le texte ; toute autre valeur garde l'aller-retour JSON exact.
 const plainCopy=x=>{
  if(x===null||typeof x==='string'||typeof x==='boolean')return x;
  if(typeof x==='number'&&Number.isFinite(x))return x===0?0:x;// -0 devient 0, comme en JSON
  if(Array.isArray(x)){const out=new Array(x.length);for(let i=0;i<x.length;i++){const v=plainCopy(x[i]);out[i]=v===undefined?null:v;}return out;}
  if(typeof x==='object'&&Object.getPrototypeOf(x)===Object.prototype&&typeof x.toJSON!=='function'){const out={};for(const k of Object.keys(x)){const v=plainCopy(x[k]);if(v!==undefined)out[k]=v;}return out;}
  if(x===undefined||typeof x==='function'||typeof x==='symbol')return undefined;
  return copy(x);
 };
 const shape=(x,keys)=>object(x)&&Object.keys(x).length===keys.length&&Object.keys(x).every(k=>keys.includes(k));
 const check=(x,message)=>{if(!x)throw Error('Connaissance des joueurs : '+message+'.');};
 const week=s=>s?.worldMode?.week??s?.franceMode?.week??s?.round??s?.economy?.week??0;
 const hash=x=>{let h=2166136261;for(const c of String(x)){h^=c.charCodeAt(0);h=Math.imul(h,16777619);}return h>>>0;};
 const salt=s=>s?.careerVariation?.seed??s?.commonDatabase?.id??s?.worldMode?.edition??'legacy';
 const rangeValid=(r,width)=>shape(r,['min','max'])&&integer(r.min,0,100)&&integer(r.max,0,100)&&r.max-r.min===width-1;
 function interval(value,width,key,previous=null,justesse=0){
  check(number(value)&&value>=0&&value<=100&&integer(width,3,11),'note ou amplitude invalide');
  let low=Math.max(0,Math.ceil(value-width+1)),high=Math.min(101-width,Math.floor(value));
  if(previous&&previous.min<=value&&previous.max>=value&&previous.max-previous.min>=width-1){
   low=Math.max(low,previous.min);high=Math.min(high,previous.max-width+1);
  }
  let choices=[];for(let min=low;min<=high;min++)if(min+(width-1)/2!==value)choices.push(min);
  // Recruteur au bon œil (attributs-staff.cjs) : fourchette plutôt centrée sur la vérité ; mauvais œil : plutôt décalée.
  if(justesse&&choices.length>2){const loin=min=>Math.abs(min+(width-1)/2-value),tri=[...choices].sort((a,b)=>justesse*(loin(a)-loin(b))||a-b);choices=tri.slice(0,Math.ceil(tri.length/2)).sort((a,b)=>a-b);}
  const min=choices.length?choices[hash(key)%choices.length]:low;
  return {min,max:min+width-1};
 }
 function potential(p){
  if(number(p.dev?.potential))return p.dev.potential;if(number(p.potential))return p.potential;
  // Same immutable-id rule as ensureDevelopment, on values only, without
  // constructing development state or normalizing the actual player.
  const h=hash(p.id),margin=String(p.id).startsWith('academy-')?10+h%9:p.age<=22?8+h%14:p.age<=26?4+h%9:p.age<=29?1+h%5:h%3;
  return Math.min(99,p.rating+margin);
 }
 // `notres` : seulement nos joueurs (mêmes fiches), sans décrire les milliers d'autres.
 function players(s,notres=false){
  const found=new Map();
  const add=(p,owned=false)=>{if(notres&&!owned||!p||!id(p.id)||!number(p.rating))return;const old=found.get(p.id);if(!old||owned)found.set(p.id,{id:p.id,name:p.name??p.id,pos:p.pos??null,age:p.age??null,clubId:p.clubId??null,family:p.fam??null,rating:p.rating,potential:potential(p),owned:owned||old?.owned===true,joinedSeason:Number.isSafeInteger(p.joinedSeason)?p.joinedSeason:null,joinedRound:Number.isSafeInteger(p.joinedRound)?p.joinedRound:null});};
  const clubOwned=s?.national?.role?.club!==false;
  const ownedLoans=new Set([s?.v78to81,...Object.values(s?.nativeAcademy?.offices||{}).map(o=>o.v78to81)].flatMap(o=>o?.loans||[]).filter(l=>l.from===s.club&&l.season===s.season).map(l=>l.id)
   // Prêts de pros sortants (prets-pros.cjs) : notre joueur prêté reste connu comme le nôtre (même Niveau et même potentiel avant, pendant et après le prêt).
   .concat((s?.pretsPros?.prets||[]).filter(l=>l.de===s.club&&l.saison===s.season&&l.statut==='en-cours').map(l=>l.joueur)));
  for(const c of s?.clubs||[])for(const p of c.players||[])add(p,clubOwned&&(c.id===s.club||ownedLoans.has(p.id)));
  for(const p of s?.development?.academy||[])add(p,clubOwned);
  for(const p of s?.academyIntake?.players||[])add(p,clubOwned);
  for(const a of s?.aiRoster?.academies||[])for(const p of a.players||[])add(p,clubOwned&&a.clubId===s.club);
  for(const p of s?.market||[])add(p);
  for(const p of s?.economy?.freeAgents||[])add(p);
  for(const c of s?.nativeAcademy?.centers||[])for(const p of c.players||[])add(p,clubOwned&&c.clubId===s.club);
  for(const p of s?.v95to100?.network?.players||[])add(p);
  return found;
 }
 function unpack(st){return (st?.records||[]).flatMap(block=>block.map(r=>({id:r[0],stage:r[1],season:r[2],week:r[3],tokens:r[4],rating:r[5],potential:r[6],ratingRange:{min:r[7],max:r[8]},potentialRange:{min:r[9],max:r[10]}})));}
 function store(s,out){
  // Retired players absent from every live source and archived manager report
  // cannot be opened any more. Compact only these records, never active people.
  const active=players(s),reports=new Set((s.manager?.reports||[]).map(r=>r.playerId));
  let rows=[...out.values()];if(rows.length>LIMIT)rows=rows.filter(r=>active.has(r.id)||reports.has(r.id));
  check(rows.length<=LIMIT,'registre actif supérieur à 32 000 joueurs');
  rows.sort((a,b)=>a.id<b.id?-1:a.id>b.id?1:0);
  const tuples=rows.map(r=>[r.id,r.stage,r.season,r.week,r.tokens,r.rating,r.potential,r.ratingRange.min,r.ratingRange.max,r.potentialRange.min,r.potentialRange.max]),blocks=[];
  for(let i=0;i<tuples.length;i+=BLOCK)blocks.push(tuples.slice(i,i+BLOCK));
  s.playerKnowledge={version:VERSION,records:blocks,...(s.playerKnowledge?.jobs?{jobs:s.playerKnowledge.jobs}:{})};validate(s);
 }
 function validate(s){
  const st=s?.playerKnowledge;if(st===undefined)return true;
  check((shape(st,['version','records'])||shape(st,['version','records','jobs']))&&st.version===VERSION&&Array.isArray(st.records)&&st.records.length<=16&&st.records.every(b=>Array.isArray(b)&&b.length<=BLOCK&&b.every(r=>Array.isArray(r)&&r.length===11)),'manifeste invalide ou capacité dépassée');
  const jobs=st.jobs||[];check(Array.isArray(jobs)&&jobs.length<=24,'missions ciblées invalides');const jobIds=new Set();
  for(const j of jobs){check(shape(j,['id','playerId','remaining','status','season','week','club','completedSeason','completedWeek','workCycles','sourceScoutId','sourceScoutLevel'])&&id(j.id)&&id(j.playerId)&&!jobIds.has(j.id)&&integer(j.remaining,0,2)&&integer(j.workCycles,1,2)&&j.remaining<=j.workCycles&&(j.sourceScoutId===null?j.sourceScoutLevel===null:id(j.sourceScoutId)&&number(j.sourceScoutLevel)&&j.sourceScoutLevel>=0&&j.sourceScoutLevel<=100)&&j.workCycles===(j.sourceScoutLevel>=70?1:2)&&['queued','active','done'].includes(j.status)&&(j.status==='done'?j.remaining===0:j.remaining>0)&&integer(j.season,1,s.season)&&integer(j.week,0,10000)&&integer(j.club,0,s.clubs.length-1)&&(j.season<s.season||j.week<=week(s))&&(j.status==='done'?integer(j.completedSeason,j.season,s.season)&&integer(j.completedWeek,0,10000)&&(j.completedSeason<s.season||j.completedWeek<=week(s))&&(j.completedSeason>j.season||j.completedWeek>=j.week):j.completedSeason===null&&j.completedWeek===null),'mission ciblée invalide');jobIds.add(j.id);}
  check(jobs.filter(j=>j.status!=='done').length<=4&&jobs.filter(j=>j.status==='active').length<=1,'file ciblée invalide');
  const seen=new Set();
  for(const r of unpack(st)){
   check(shape(r,['id','stage','season','week','tokens','rating','potential','ratingRange','potentialRange'])&&id(r.id)&&!seen.has(r.id),'joueur invalide ou répété');seen.add(r.id);
   check(['observed','deep'].includes(r.stage)&&integer(r.season,1,s.season)&&(r.week===null||integer(r.week,0,10000)&&(r.season<s.season||r.week<=week(s))),'date ou suivi invalide');
   check(Array.isArray(r.tokens)&&r.tokens.length>=1&&r.tokens.length<=2&&new Set(r.tokens).size===r.tokens.length&&r.tokens.every(t=>typeof t==='string'&&/^[A-Za-z0-9:_-]{1,240}$/.test(t)),'événement invalide ou répété');
   check(number(r.rating)&&r.rating>=0&&r.rating<=100&&number(r.potential)&&r.potential>=0&&r.potential<=100&&rangeValid(r.ratingRange,r.stage==='deep'?5:9)&&rangeValid(r.potentialRange,r.stage==='deep'?5:11)&&r.ratingRange.min<=r.rating&&r.ratingRange.max>=r.rating&&r.potentialRange.min<=r.potential&&r.potentialRange.max>=r.potential,'intervalle ou note invalide');
   check(r.stage!=='observed'||r.tokens.length===1,'profondeur incompatible');
  }
  return true;
 }
 function record(s,p,token,at,prior=null,forceDeep=false,oeil=null){
  // Le manager a joué à ce poste (passe-manager.cjs) : le premier rapport suffit.
  const sien=!!s.passeManager&&Number.isInteger(s.identiteManager?.poste)&&s.identiteManager.poste===p.family;
  // Attribut « Juger le niveau » (attributs-manager.cjs) : un rapport suffit, ou deux n'y suffisent pas encore ; 0 sinon.
  const suivi_=s.attributsManager&&typeof nativeSystems!=='undefined'?nativeSystems.domain('attributsManager').rapport(s,p.id):0;
  let tokens=[...new Set([...(prior?.tokens||[]),token])].slice(-2);
  const stage=forceDeep||sien||suivi_>0||prior?.stage==='deep'||tokens.length===2&&suivi_===0?'deep':'observed';
  if(stage==='observed')tokens=tokens.slice(-1);
  const unchanged=prior&&prior.rating===p.rating&&prior.potential===p.potential;
  const base=salt(s)+':'+p.id+':'+stage;
  return {id:p.id,stage,season:at.season,week:at.week,tokens,rating:p.rating,potential:p.potential,
   ratingRange:interval(p.rating,stage==='deep'?5:9,base+':rating',unchanged?prior.ratingRange:null,oeil?.niveau??0),
   potentialRange:interval(p.potential,stage==='deep'?5:11,base+':potential',unchanged?prior.potentialRange:null,oeil?.potentiel??0)};
 }
 // Œil du meilleur recruteur : 1 juste, -1 trompeur, 0 moyen (ou carrière sans attributs), pour le niveau et le potentiel.
 function oeilDe(s){
  if(typeof CDAttributsStaff==='undefined'||!CDAttributsStaff.actif(s))return null;const p=scout(s);if(!p)return null;
  const de=k=>{const d=CDAttributsStaff.niveau(p,k,s)-p.level;return d>=3?1:d<=-3?-1:0;};return {niveau:de('niveau'),potentiel:de('potentiel')};
 }
 // Read-only fallback for old saves: report values and dates are archived facts,
 // unlike current AI attributes or an unrecorded historical match assessment.
 function legacy(s){
  const records=new Map();
  for(const r of [...(s?.manager?.reports||[])].reverse()){
   if(!id(r.playerId)||!id(r.mission)||!number(r.note)||!number(r.potential)||!integer(r.season,1,s.season)||!integer(r.week,0,1e9))continue;
   const token='mission:'+r.mission,old=records.get(r.playerId);if(old?.tokens.includes(token))continue;
   const offset=number(s.economy?.week)?s.economy.week-r.week:null;
   const localWeek=r.season===s.season&&offset!==null&&integer(week(s)-offset,0,10000)?week(s)-offset:null;
   records.set(r.playerId,record(s,{id:r.playerId,rating:r.note,potential:r.potential},token,{season:r.season,week:localWeek},old));
  }
  return records;
 }
 function records(s){const out=legacy(s);for(const r of unpack(s?.playerKnowledge))out.set(r.id,r);return out;}
 function before(s){return {club:s?.club,owned:[...players(s,true).values()],events:eventTokens(s),known:[...records(s).values()]};}
 function eventTokens(s){return new Set((s?.manager?.reports||[]).map(r=>'mission:'+r.mission+':'+r.playerId));}
 function observe(s,prior,command,payload={},facts={}){
  if(!s||!prior||['new_career','import','save'].includes(command))return false;
  // Tous les joueurs du monde : décrits seulement si un fait nouveau en désigne un (la plupart des commandes n'en ont pas).
  let tous=null;const people={get:pid=>(tous??=players(s)).get(pid)},notres=players(s,true);
  const out=new Map((prior.known||[]).map(r=>[r.id,r]));for(const r of unpack(s.playerKnowledge))out.set(r.id,r);let changed=false,oeil;
  const add=(p,token,at={season:s.season,week:week(s)},deep=false)=>{if(!p)return;const old=out.get(p.id);if(old?.tokens.includes(token))return;out.set(p.id,record(s,p,token,at,old,deep,oeil===undefined?oeil=oeilDe(s):oeil));changed=true;};
  for(const r of s.manager?.reports||[]){const token='mission:'+r.mission+':'+r.playerId;if(!prior.events.has(token))add(people.get(r.playerId),'mission:'+r.mission,{season:s.season,week:week(s)});}
  for(const p of prior.owned)if(!notres.has(p.id))add(p,'club:'+prior.club+':'+s.season+':'+week(s),undefined,true);
  if(command==='academy_watch')add(people.get(payload.playerId),'academy:'+s.season+':'+week(s)+':'+(s.v95to100?.network?.players.find(p=>p.id===payload.playerId)?.scouted??0));
  // Observer la région (vRegion 1, 08/12/2026) : les jeunes réellement visés par le passage (academy.cjs, regionSeen),
  // estimation du staff du même niveau qu'une observation individuelle ; un 2e passage sur un jeune l'affine.
  if(command==='academy_discover')for(const pid of facts.regionPlayerIds||[])add(people.get(pid),'region:'+s.season+':'+(s.v95to100?.scouts??0));
  if(command==='academy_center_scout'){
   // The actual available candidate list is supplied by the academy projection,
   // never all players in a discovered centre.
   for(const pid of facts.observedPlayerIds||[])add(people.get(pid),'center:'+payload.centerId+':'+s.season);
  }
  if(changed)store(s,out);
  return changed;
 }
 function captureMatch(s,l){
  if(!s||!l?.finished||l!==s.live||!l.pair?.includes(s.club)||!integer(l.userSide,0,1))return false;
  const people=players(s),out=records(s),token='match:'+s.season+':'+week(s)+':'+s.phase+':'+l.pair.join('-'),oeil=oeilDe(s);let changed=false;
  for(let side=0;side<2;side++)for(const pid of new Set(l.sheets?.[side]?.used||[])){
   const minutes=l.sheets[side].minutes?.[pid],p=people.get(pid);if(!number(minutes)||minutes<=0||!p||p.owned||out.get(pid)?.tokens.includes(token))continue;

   out.set(pid,record(s,p,token,{season:s.season,week:week(s)},out.get(pid),false,oeil));changed=true;
  }
  if(changed)store(s,out);return changed;
 }
 function pending(s){return [...(s?.manager?.missions||[]),...(s?.playerKnowledge?.jobs||[])].filter(j=>j.status!=='done');}
 // Semaines avant le rapport : ce travail et ceux passés avant lui (même ordre que queue()).
 function weeksLeft(s,job){const serial=j=>Number(String(j.id).match(/(\d+)$/)?.[1]??0);return pending(s).filter(j=>serial(j)<=serial(job)).reduce((n,j)=>n+j.remaining,0);}
 function scout(s){
  if(s?.staffCareer?.version!==1)return null;
  return s.staffCareer.people.flat().filter(p=>p.role==='scout'&&p.clubId===s.club&&number(p.level)&&p.contractEnd>=s.season).sort((a,b)=>b.level-a.level||(a.id<b.id?-1:a.id>b.id?1:0))[0]??null;
 }
 // Coût d'une observation ciblée : 5 000 €, moins le bonus des postes en plus du service Recrutement et club
 // (staff-services.cjs, CDStaffServices dans la VM).
 function coutObservation(s){return typeof CDStaffServices!=='undefined'&&typeof CDStaffServices.coutObservation==='function'?CDStaffServices.coutObservation(s):5000;}
 const montant=n=>String(n).replace(/\B(?=(\d{3})+(?!\d))/g,' ');
 // cost : coût d’observation, calculé une fois par vue par visibility() (le bonus du staff relit tout le staff).
 function scouting(s,p,staff=scout(s),cost=coutObservation(s)){
  const job=(s?.playerKnowledge?.jobs||[]).find(j=>j.playerId===p.id&&j.status!=='done'),workCycles=job?.workCycles??((typeof CDAttributsStaff!=='undefined'?CDAttributsStaff.niveau(staff,'niveau',s):staff?.level)>=70?1:2),context={season:s.season,week:week(s),club:s.club};
  const reason=p.owned?'Les joueurs du club sont déjà suivis.':s?.national?.role?.club===false?(s.identiteManager?.genre==='f'?'Observation réservée à la manager d’un club.':'Observation réservée au manager d’un club.'):s.live?'Observation indisponible pendant le match.':s.phase==='ended'?'Saison terminée.':job?'Observation en cours.':pending(s).length+(s?.rechercheFM?.recherches||[]).filter(j=>j.status!=='done').length>=4?'Quatre missions sont déjà en attente.':(s.clubs[s.club]?.cash??0)<cost?'Trésorerie insuffisante ('+montant(cost)+' €).':'';
  return {available:!reason,reason,cost,workCycles,workUnit:'week',sourceScoutId:job?job.sourceScoutId:staff?.id??null,sourceScoutLevel:job?job.sourceScoutLevel:staff?.level??null,pending:!!job,job:job?{id:job.id,status:job.status,remaining:job.remaining,remainingWeeks:weeksLeft(s,job)}:null,context};
 }
 function plan(s,payload,effects={}){
  check(s&&shape(payload,['playerId','confirmed','context'])&&id(payload.playerId)&&payload.confirmed===true&&shape(payload.context,['season','week','club']),'confirme le coût et le contexte de l’observation');
  check(payload.context.season===s.season&&payload.context.week===week(s)&&payload.context.club===s.club,'contexte d’observation périmé');
  const p=players(s).get(payload.playerId);check(p,'joueur extérieur introuvable');const status=scouting(s,p);check(status.available,status.reason||'observation indisponible');
  // The worker supplies the existing ledger and inbox functions. Tests can use
  // explicit isolated effects; no protocol value can install an effect.
  check(typeof effects.charge==='function','registre financier indisponible');effects.charge(status.cost);
  const st=s.playerKnowledge??{version:VERSION,records:[]},jobs=(st.jobs||[]).filter(j=>j.status!=='done').concat((st.jobs||[]).filter(j=>j.status==='done').slice(-19));
  const serial=++s.manager.serial;
  jobs.push({id:'observation-'+serial,playerId:p.id,remaining:status.workCycles,status:pending(s).some(j=>j.status==='active')?'queued':'active',season:s.season,week:week(s),club:s.club,completedSeason:null,completedWeek:null,workCycles:status.workCycles,sourceScoutId:status.sourceScoutId,sourceScoutLevel:status.sourceScoutLevel});
  // Un seul travail à la fois : le délai annoncé compte les missions et observations déjà en file.
  const attente=typeof nativeAncienRapportsAvantSaison!=='undefined'&&nativeAncienRapportsAvantSaison===true?0:pending(s).reduce((n,j)=>n+j.remaining,0);
  s.playerKnowledge={...st,jobs};validate(s);effects.message?.('Observation confiée au recruteur',montant(status.cost)+' €. Rapport après '+(attente+status.workCycles)+' semaine(s) de travail du recruteur.');return {scoutingAction:{command:'observe_player',playerId:p.id}};
 }
 function queue(s){
  const jobs=pending(s);if(!jobs.length)return;
  const serial=j=>Number(String(j.id).match(/(\d+)$/)?.[1]??0),first=jobs.slice().sort((a,b)=>serial(a)-serial(b))[0];
  for(const j of jobs)j.status=j===first?'active':'queued';
 }
 function advanceJobs(s,activeId,effects={}){
  const job=(s?.playerKnowledge?.jobs||[]).find(j=>j.id===activeId&&j.status==='active');
  if(job){
   job.remaining--;
   if(job.remaining===0){
    job.status='done';job.completedSeason=s.season;job.completedWeek=week(s);const p=players(s).get(job.playerId);
    if(p){const out=records(s);out.set(p.id,record(s,p,'target:'+job.id,{season:s.season,week:week(s)},out.get(p.id),false,oeilDe(s)));store(s,out);effects.message?.('Rapport d’observation disponible','Le suivi du joueur a été actualisé. Consulte sa fiche avant de décider.');}
    else effects.message?.('Observation terminée','Ce joueur n’est plus accessible dans le vivier actuel.');
   }
  }
  queue(s);return !!job;
 }
 function installHooks(){
  if(typeof recordDevelopmentMatch==='function'&&!recordDevelopmentMatch.__playerKnowledge){const original=recordDevelopmentMatch,wrapped=function(l){const result=original.apply(this,arguments);captureMatch(typeof S==='undefined'?null:S,l);return result;};Object.assign(wrapped,original);wrapped.__playerKnowledge=true;recordDevelopmentMatch=wrapped;}
  if(typeof managerWeek==='function'&&!managerWeek.__playerKnowledge){const original=managerWeek,wrapped=function(){const s=typeof S==='undefined'?null:S,prior=s?.manager?.lastWeek,target=(s?.playerKnowledge?.jobs||[]).find(j=>j.status==='active'),result=original.apply(this,arguments);if(s&&s===S&&s.manager?.lastWeek!==prior){if(target)for(const j of s.manager.missions||[])if(j.status==='active')j.status='queued';advanceJobs(s,target?.id,{message:(title,body)=>managerMessage(title,body,'recruitment','recruitment')});}return result;};Object.assign(wrapped,original);wrapped.__playerKnowledge=true;managerWeek=wrapped;}
  if(typeof createScoutMission==='function'&&!createScoutMission.__playerKnowledge){const original=createScoutMission,wrapped=function(){if(typeof S!=='undefined'&&pending(S).length>=4)return false;const result=original.apply(this,arguments);if(result)queue(S);return result;};Object.assign(wrapped,original);wrapped.__playerKnowledge=true;createScoutMission=wrapped;}
 }
 function reports(s){
  const people=players(s);
  return (s?.playerKnowledge?.jobs||[]).filter(j=>j.status==='done').slice(-20).reverse().flatMap(j=>{
   const p=people.get(j.playerId);if(!p)return [];
   return [{id:'target-report:'+j.id,mission:j.id,playerId:p.id,name:p.name,pos:p.pos,family:p.family,age:p.age,rating:p.rating,note:p.rating,potential:p.potential,salary:null,price:null,grade:null,season:j.completedSeason,week:j.completedWeek,
    assessment:{source:'Observation ciblée · saison '+(typeof libelleSaison==='function'?libelleSaison:String)(j.completedSeason)+' · '+(j.completedWeek===0?'avant-saison':'semaine '+j.completedWeek),age:null,stale:null,available:true,availability:'Joueur identifié dans son effectif actuel. Conditions et accord à vérifier avant toute signature.',fit:'Observation individuelle ciblée.',observed:[],estimates:[],limits:['Salaires et coûts à vérifier dans la négociation actuelle.'],caution:'Le suivi indique les dernières informations de ton staff.'}}];
  });
 }
 // Option de nouvelle carrière « Qualités des joueurs » (notation façon FM, 24/11/2026) : « En fourchette tant que pas
 // observé » pose S.qualitesJoueurs = {version, mode:'fourchette', debut:{season, week}}. Nos joueurs arrivés depuis
 // peu (ou tous, en début de carrière) montrent alors leurs qualités en fourchette : 9 points de large les 4 premières
 // semaines sous notre staff, 5 jusqu'à la 8e, puis précises. Sans l'option (défaut « Précises ») : rien ne change.
 const SEMAINES_SAISON=60;
 function suivi(s,p){
  const q=s?.qualitesJoueurs;if(!object(q)||q.mode!=='fourchette'||!object(q.debut))return 0;
  const now=(s.season??0)*SEMAINES_SAISON+week(s),debut=(q.debut.season??0)*SEMAINES_SAISON+(q.debut.week??0);
  let semaines=now-debut;
  if(Number.isSafeInteger(p.joinedSeason)){
   // Recrue de l'intersaison : suivie depuis le début de sa première saison ; recrue en cours de saison : depuis
   // la journée de son arrivée (une journée ≈ une semaine).
   if(p.joinedSeason===s.season&&p.joinedRound>0&&number(s.round))semaines=Math.min(semaines,s.round-p.joinedRound);
   else semaines=Math.min(semaines,now-p.joinedSeason*SEMAINES_SAISON);
  }
  return semaines>=8?0:semaines>=4?5:9;
 }
 // Qualités des joueurs des autres clubs (décision de Léo du 25/11/2026, « comme FM ») :
 //  • « Précises » (défaut) : qualités de TOUS les joueurs visibles (notes au poste des seuls joueurs observés), autres clubs compris
 //    (knowledge.exact) ; Niveau et Potentiel restent cachés (précision de Léo, 25/11) : jamais un chiffre.
 //  • « En fourchette » : aucun chiffre exact hors de notre club ; joueur pas observé = qualités en fourchette de 11 points
 //    (Léo, 01/01/2027 : les attributs se voient toujours, seuls Niveau et Potentiel attendent l'observation) ; observé =
 //    fourchette de 9 points ; suivi en profondeur = fourchette de 5 (knowledge.qualitesLargeur).
 const fourchette=s=>object(s?.qualitesJoueurs)&&s.qualitesJoueurs.mode==='fourchette';
 // Joueur d'un autre club jamais observé, dans les deux options (Léo, 09/12/2026, comme Football Manager) : qualités et poste
 // visibles ; Niveau, Potentiel et notes au poste inconnus (`sansNiveau`, interne, jamais envoyé à l'écran) jusqu'à
 // l'observation. La note au poste est masquée depuis le 10/12/2026 (Léo : elle trahissait le Niveau).
 // Convoqués du rassemblement en cours de SA sélection : le sélectionneur les connaît, ils ne sont jamais « jamais observés »
 // (une seule note, sur sa feuille comme sur la fiche de leur club).
 function convoquesSelection(s){
  const nat=s?.national,nation=nat?.role?.nation;if(!nation)return new Set(); // sans sélection : la date du jour n'est pas lue
  const date=nat?.career?.date,today=s?.preseason?.today;
  const vu=today&&today<date?today:date;
  return new Set((nat.career?.callups||[]).filter(c=>c.nation===nation&&c.from<=vu&&vu<=c.through).flatMap(c=>c.playerIds||[]));
 }
 // Fourchette de potentiel d'un joueur du club, telle que l'écran la montre (lue aussi par le prix de fidélisation, academy.cjs).
 // Largeur 5, sauf attribut « Juger le potentiel » du manager (attributs-manager.cjs `mots.potentiel` : ±1 dès 5 points d'écart ; lu aussi hors de la VM).
 const largeurPotentiel=s=>{const v=s?.attributsManager?.valeurs?.potentiel;return integer(v,1,20)?v>=15?4:v<=5?6:5:5;};
 const fourchetteClub=(s,pid,plafond)=>interval(plafond,largeurPotentiel(s),salt(s)+':'+pid+':club:potential:'+plafond);
 function visibility(s){
  const known=records(s),out=Object.create(null),staff=scout(s),masque=fourchette(s),cout=coutObservation(s),convoques=convoquesSelection(s);
  for(const p of players(s).values()){
   const r=known.get(p.id),owned=p.owned,stage=owned?'club':r?.stage??'unobserved',exact=owned||!masque;
   out[p.id]={rating:owned?p.rating:null,ratingRange:owned?null:r?.ratingRange??null,potential:null,
    potentialRange:owned?fourchetteClub(s,p.id,p.potential):r?.potentialRange??null,
    knowledge:{version:VERSION,owned,stage,observedAt:owned?null:r?{season:r.season,week:r.week,date:null}:null},scouting:scouting(s,p,staff,cout)};
   if(exact&&!owned)out[p.id].knowledge.exact=true;
   const largeur=owned?suivi(s,p):masque?(stage==='deep'?5:stage==='observed'?9:11):0;if(largeur>0)out[p.id].knowledge.qualitesLargeur=largeur;
   if(!owned&&!r&&(masque||!convoques.has(p.id)))out[p.id].sansNiveau=true;
  }
  for(const [pid,r]of known)if(!out[pid]){out[pid]={rating:null,ratingRange:r.ratingRange,potential:null,potentialRange:r.potentialRange,knowledge:{version:VERSION,owned:false,stage:r.stage,observedAt:{season:r.season,week:r.week,date:null}}};}
  return out;
 }
 // Ce que l'écran peut montrer d'un joueur projeté : `voit` = qualités et notes au poste (exactes ou en fourchette),
 // `exact` = Niveau et notes au poste exacts.
 const voit=k=>!!k&&(k.owned||k.exact===true||(k.qualitesLargeur??0)>0);
 const exacte=k=>!!k&&(k.owned||k.exact===true);
 // Notation façon FM (24/11/2026) : tout ce que l'écran calcule à partir des qualités part de ce que le staff en sait.
 // 1) Qualités en fourchette (option de carrière) : l'écran reçoit le MILIEU de chaque fourchette, jamais la vraie
 //    valeur ; la note au poste suit (décalée de l'écart pondéré par les poids du poste), le relevé hebdomadaire et les
 //    flèches (vraies valeurs au dixième) ne partent pas. 2) Niveau calculé selon le poste et le rôle
 //    (niveau-calcule.cjs) : `niveauCalcule` = {niveau, role, roles:{id: niveau}} pour nos joueurs et les joueurs
 //    observés en profondeur (qualités connues). Rien n'est écrit dans S : copie projetée seulement.
 const MAILLOT_FAMILLE=['pilier','talonneur','pilier','deuxieme','deuxieme','aile','aile','huit','demi','ouvreur','ailier','centre','centre','ailier','arriere'];
 const niveauOutil=()=>typeof niveauCalculeModule!=='undefined'?niveauCalculeModule:null;
 function derive(value,person){
  const nc=niveauOutil();if(!nc||!person)return;
  const plages=value.attributesV2Range;
  if(object(plages)&&object(value.attributesV2)){
   const vrai=value.attributesV2,milieu={...vrai};
   for(const [k,r] of Object.entries(plages))if(object(r)&&number(r.min)&&number(r.max))milieu[k]=(r.min+r.max)/2;
   if(object(value.positionRatings))for(const [n,v] of Object.entries(value.positionRatings)){
    const f=MAILLOT_FAMILLE[Number(n)-1];if(!f||!number(v))continue;
    const w=nc.poids(f,null);let t=0,somme=0;for(const k of nc.CLES)if(number(vrai[k])&&number(milieu[k])){t+=w[k]*(milieu[k]-vrai[k]);somme+=w[k];}
    value.positionRatings[n]=Math.round(v+(somme?t/somme:0));
   }
   value.attributesV2=milieu;
   for(const k of ['nativeAttributesV1','fleches','releve'])delete value[k];
  }
  if(!voit(person.knowledge)||!nc.qualites(value))return;
  const principal=nc.niveauJoueur(value);if(!principal)return;
  const familles=new Set([principal.famille]);
  for(const cle of ['primaryPositions','secondaryPositions'])if(Array.isArray(value[cle]))for(const n of value[cle])if(MAILLOT_FAMILLE[n-1])familles.add(MAILLOT_FAMILLE[n-1]);
  const roles={};for(const f of familles)for(const r of nc.niveauJoueur(value,{famille:f})?.roles||[])roles[r.id]=r.niveau;
  value.niveauCalcule={niveau:principal.niveau,role:principal.role,roles};
 }
 const NOTES_POSTE=['positionRatings','positionNotes','_familyNotes','roleRatings'];
 function project(model,visible){
  if(!object(model))return model;
  const attrs=['attributes','attributesV2','skills','nativeAttributesV1','rosterProfile','worldProfile','lnrProfile','skillBase'];
  const levels=['note','roleNote','overall','quality','level','currentAbility','seasonStart','seasonEnd','startRating','endRating','ratingBefore','ratingAfter'];
  const ceilings=['potential','potentialAtRole','ceiling','potentialRating','potentialNote','potentialBefore','potentialAfter'];
  // Listes figées une fois par projection (même ordre, même contenu qu'avant).
  const aliasesWithLevels=['rating',...levels,...ceilings,'attributesV2','positionRatings'];
  const aliasesWithoutLevels=['rating',...levels.filter(k=>!['level','quality'].includes(k)),...ceilings,'attributesV2','positionRatings'];
  const ceilingSet=new Set(ceilings),levelSet=new Set(levels),boundKeys=new Set(['noteMin','noteMax','potentialMin','potentialMax']);
  function visit(value,person=null){
   if(Array.isArray(value)){for(const row of value)visit(row,person);return;}
   if(!object(value))return;
   const pid=typeof value.playerId==='string'&&Object.hasOwn(visible,value.playerId)?value.playerId:typeof value.id==='string'&&Object.hasOwn(visible,value.id)?value.id:null;
   const unknownId=typeof value.playerId==='string'?value.playerId:value.id;
   // Données de joueur : relevées seulement pour un objet identifié (mêmes conditions qu'avant, évaluées paresseusement).
   const aliased=()=>(typeof value.playerId==='string'||typeof value.pos==='string'?aliasesWithLevels:aliasesWithoutLevels).some(k=>Object.hasOwn(value,k));
   const hasPlayerData=!!pid&&(aliased()||typeof value.name==='string'&&typeof value.pos==='string');
   const looksLikePlayer=!pid&&(typeof value.playerId==='string'||typeof value.pos==='string'||typeof value.name==='string')&&id(unknownId)&&aliased();
   let ownPerson=pid?visible[pid]:looksLikePlayer?{rating:null,ratingRange:null,potential:null,potentialRange:null,knowledge:{version:VERSION,owned:false,stage:'unobserved',observedAt:null}}:person;
   // Convoqué de la sélection dirigée (marque connuSelection posée par international-native.cjs, 04/12/2026) : son Niveau
   // est connu du sélectionneur, comme un joueur du club ; seulement sur cette copie (recrutement, autres fiches : inchangés).
   // Son Niveau calculé (une seule source, 04/12/2026) : celui de sa ligne de la fiche de son club (`niveauLigne`, posée par
   // international-native.cjs), tirée ici par le même parcours que la commande club_sheet, sous la connaissance ordinaire du
   // joueur ; la ligne repart aussitôt (seul `niveauCalcule` reste sur la copie).
   let niveauSelection=null;
   if(Object.hasOwn(value,'niveauLigne')){
    const ligne=value.niveauLigne;delete value.niveauLigne;
    if(value.connuSelection===true&&object(ligne)){visit(ligne);if(object(ligne.niveauCalcule))niveauSelection=ligne.niveauCalcule;}
   }
   if(value.connuSelection===true){
    delete value.connuSelection;
    if(ownPerson&&(pid&&hasPlayerData||looksLikePlayer)&&!ownPerson.knowledge.owned){
     const {sansNiveau,...connu}=ownPerson,knowledge={...ownPerson.knowledge,exact:true,selection:true};
     // Jamais observé par le club, il reste connu précisément du sélectionneur, sans la fourchette du marché.
     if(knowledge.stage==='unobserved')delete knowledge.qualitesLargeur;
     ownPerson={...connu,rating:number(value.rating)?value.rating:ownPerson.rating,knowledge};
    }
   }
   // Joueur appelable de la sélection dirigée (marque estimeSelection, international-native.cjs groupe, 22/12/2026) : le
   // sélectionneur connaît les joueurs de son pays. Celui que le staff n'a pas observé reçoit, sur cette copie seulement,
   // une fourchette de Niveau de 5 points (comme un suivi en profondeur) : une lettre estimée, jamais le chiffre exact.
   if(value.estimeSelection===true){
    delete value.estimeSelection;
    if(ownPerson&&(pid&&hasPlayerData||looksLikePlayer)&&!ownPerson.knowledge.owned&&!ownPerson.ratingRange&&number(value.rating)&&value.rating>=0&&value.rating<=100)
     ownPerson={...ownPerson,sansNiveau:true,ratingRange:interval(value.rating,5,(pid??unknownId)+':selection:rating'),
      knowledge:{...ownPerson.knowledge,stage:ownPerson.knowledge.stage==='unobserved'?'observed':ownPerson.knowledge.stage,
       // Option « En fourchette » : ses attributs restent larges, sa lettre vient de l'estimation ci-dessus (notation_staff.gd).
       ...(ownPerson.knowledge.qualitesLargeur>0?{estime:true}:{})}};
   }
   if(pid&&hasPlayerData||looksLikePlayer){
    Object.assign(value,plainCopy(ownPerson));delete value.sansNiveau;
    // Qualités en fourchette (option de carrière) : nos joueurs encore peu suivis par le staff, joueurs des autres
    // clubs observés (9 points) ou suivis en profondeur (5 points).
    const largeur=ownPerson.knowledge.qualitesLargeur??0;
    // Ligne déjà projetée (bornes de la même largeur, qualités à leur milieu) : inchangée, jamais une seconde fourchette.
    const faite=largeur>0&&object(value.attributesV2)&&object(value.attributesV2Range)&&Object.keys(value.attributesV2).every(k=>{const r=value.attributesV2Range[k];return object(r)&&r.max-r.min===largeur-1&&value.attributesV2[k]===(r.min+r.max)/2;});
    if(faite);
    else if(largeur>0&&object(value.attributesV2))value.attributesV2Range=Object.fromEntries(Object.entries(value.attributesV2).filter(([,v])=>number(v)&&v>=0&&v<=100).map(([k,v])=>[k,interval(v,largeur,pid+':qualite:'+k)]));
    else if(Object.hasOwn(value,'attributesV2Range'))delete value.attributesV2Range;
    for(const k of levels)if(Object.hasOwn(value,k)&&!ownPerson.knowledge.owned&&!ownPerson.knowledge.selection)value[k]=null;
    if(!voit(ownPerson.knowledge)){if(Object.hasOwn(value,'positionRatings'))value.positionRatings={};for(const k of ['_familyNotes','positionNotes'])if(Object.hasOwn(value,k))value[k]={};}
    else if(!exacte(ownPerson.knowledge))for(const k of ['_familyNotes','positionNotes'])if(Object.hasOwn(value,k))value[k]={};
    if(!voit(ownPerson.knowledge))for(const k of attrs)if(Object.hasOwn(value,k))value[k]=k==='skillBase'?null:{};
    else if(largeur>0&&!ownPerson.knowledge.owned)for(const k of attrs)if(k!=='attributesV2'&&Object.hasOwn(value,k))value[k]=k==='skillBase'?null:{};
    derive(value,ownPerson);
    // Jamais observé : aucun Niveau calculé ne part, ni celui du moteur (liste entre clubs) ni celui de derive.
    if(ownPerson.sansNiveau)delete value.niveauCalcule;
    if(value.assessment){
     // Niveau et Potentiel jamais en chiffre (notation en lettres, 24-25/11/2026) : la fiche montre la lettre du staff ;
     // les lignes chiffrées du rapport (« Niveau : 63 / 100 », « Potentiel : 79–89 / 100 ») partent.
     value.assessment.observed=(value.assessment.observed||[]).filter(x=>!/^Niveau(?: au poste(?: relevé)?)?\s*:/.test(x));
     value.assessment.estimates=(value.assessment.estimates||[]).filter(x=>!/^Potentiel/.test(x));
    }
   }
   // Jamais observé : ni note au poste ni note de rôle ne partent (sur la fiche comme dans ses sous-objets).
   if(ownPerson?.sansNiveau)for(const key of NOTES_POSTE)if(Object.hasOwn(value,key))value[key]={};
   if(niveauSelection)value.niveauCalcule=niveauSelection;
   if(ownPerson&&!exacte(ownPerson.knowledge)){
    const k=ownPerson.knowledge,porte=pid&&hasPlayerData||looksLikePlayer;
    // Joueur vu en fourchette : ses notes au poste (décalées vers le milieu des fourchettes par derive) restent sur sa
    // fiche ; toute autre copie chiffrée (sous-objets, notes par rôle) part.
    for(const key of NOTES_POSTE)if(Object.hasOwn(value,key)&&!(key==='positionRatings'&&porte&&voit(k)))value[key]={};
    if(!voit(k))for(const key of attrs)if(Object.hasOwn(value,key))value[key]=key==='skillBase'?null:{};
    else for(const key of attrs)if(key!=='attributesV2'&&Object.hasOwn(value,key))value[key]=key==='skillBase'?null:{};
    if(voit(k)&&!porte&&Object.hasOwn(value,'attributesV2'))value.attributesV2={};
   }
   for(const key of Object.keys(value)){
    if(key==='knowledge'||key==='ratingRange'||key==='potentialRange')continue;
    const child=value[key];
    // Forme récente (match-notes.cjs, formeJoueur) : ses « note » sont des notes de match publiques sur 10, jamais le
    // Niveau ; masquées, la liste de recrutement ne se dessinait plus en saison 2.
    if((key==='formeRecente'||key==='forme')&&object(child)&&Array.isArray(child.matchs))continue;
    if(ceilingSet.has(key)){value[key]=null;continue;}
    if(ownPerson&&boundKeys.has(key)){value[key]=key==='noteMin'?ownPerson.ratingRange?.min??null:key==='noteMax'?ownPerson.ratingRange?.max??null:key==='potentialMin'?ownPerson.potentialRange?.min??null:ownPerson.potentialRange?.max??null;continue;}
    if(ownPerson&&!ownPerson.knowledge.owned&&!ownPerson.knowledge.selection&&(levelSet.has(key)||key==='rating')){value[key]=null;continue;}
    if(ownPerson&&key==='evidence'&&object(child)){
     child.seen=ownPerson.knowledge.stage!=='unobserved';child.noteMin=ownPerson.ratingRange?.min??null;child.noteMax=ownPerson.ratingRange?.max??null;child.potentialMin=ownPerson.potentialRange?.min??null;child.potentialMax=ownPerson.potentialRange?.max??null;
     child.label=child.seen?'Observé':'Non observé';
    }
    visit(child,ownPerson);
   }
  }
  visit(model);return model;
 }
 // Étape de l'estimation du staff par joueur (lecture seule) : 'observed', 'deep', ou absente.
 const stages=s=>{const out=new Map();for(const [k,r] of records(s))out.set(k,r.stage);return out;};
 return {VERSION,LIMIT,hash,interval,fourchetteClub,potentiel:potential,players,validate,before,observe,stages,captureMatch,visibility,project,scouting,plan,advanceJobs,installHooks,reports};
}
// Hors VM seulement (la projection détachée du worker) : le module du Niveau calculé.
const niveauCalculeModule=require('./niveau-calcule.cjs');
module.exports={factory};
