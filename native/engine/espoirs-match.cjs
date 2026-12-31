'use strict';
const files=Object.freeze([]),commands=Object.freeze(['espoir_appeler','espoir_rendre','espoirs_monter']);
// Espoirs (18-21 ans) en feuille de match des clubs de l'ordinateur.
// Réel (Top 14 2025-26) : un club utilise en moyenne 7 Espoirs différents par saison, jusqu'à 11,
// davantage pendant les fenêtres internationales (joueurs partis en sélection) et dans les
// matchs à faible enjeu. Le nombre par saison et par club est un objectif tiré par empreinte
// (moyenne 7, de 3 à 11) ; la cadence des débuts et le nombre d'Espoirs par feuille suivent
// les absences et l'enjeu. Les valeurs de cadence sont inventées (aucune donnée par match réelle).
// Mécanique : l'Espoir est prêté à l'équipe première le temps de la journée (déplacé du centre
// vers l'effectif, marqué `espoirLoan`), puis rendu au centre en fin de journée ; le moteur de
// match ne connaît que les joueurs de l'effectif. Le JIFF n'est jamais dégradé : un Espoir ne
// remplace un non-JIFF que si le compte de la feuille ne tombe pas sous l'exigence.
function factory(){
 const POLICY='espoirs-feuille-v1',TARGET_MEAN=7,Q_MIN=3,Q_MAX=11,HISTORY=12,MAX_SLOTS=4,JIFF_TARGET=16;
 const object=x=>!!x&&typeof x==='object'&&!Array.isArray(x);
 const shape=(x,keys)=>object(x)&&Object.keys(x).length===keys.length&&Object.keys(x).every(k=>keys.includes(k));
 const int=(n,a,b)=>Number.isSafeInteger(n)&&n>=a&&n<=b,num=(n,a,b)=>typeof n==='number'&&Number.isFinite(n)&&n>=a&&n<=b;
 const id=x=>typeof x==='string'&&/^[A-Za-z0-9:_.-]{1,180}$/.test(x);
 const check=(yes,message)=>{if(!yes)throw Error('Espoirs en feuille : '+message+'.');};
 const state=()=>typeof S==='undefined'?null:S;
 const hash=x=>{let h=2166136261;for(const c of String(x))h=Math.imul(h^c.charCodeAt(0),16777619);h^=h>>>16;h=Math.imul(h,2246822507);h^=h>>>13;h=Math.imul(h,3266489909);h^=h>>>16;return h>>>0;};
 const unit=x=>hash(x)/4294967296;
 const active=s=>s?.espoirsMatch?.version===1;
 const weekOf=s=>s.franceMode?.week??s.worldMode?.week??s.round??0;
 const weekKey=s=>s.season+':'+weekOf(s);
 // Semaines de saison régulière : France 30 (avec les semaines de repos du Top 14), monde ~30 journées de championnat.
 const roundsTotal=()=>30;
 function academyOf(s,clubId){
  const a=(s.aiRoster?.academies||[]).find(x=>x.clubId===clubId);return a?a.players:null;
 }
 // Objectif annuel de débutants : moyenne 7, de 3 à 11, déterministe par club et saison.
 function seasonGoal(s,clubId){
  const u=[1,2,3,4].reduce((sum,i)=>sum+unit(s.season+':'+clubId+':q'+i),0);
  return Math.max(Q_MIN,Math.min(Q_MAX,Math.round(TARGET_MEAN+(u-2)*3.4)));
 }
 function archive(st,season){
  const rows=Object.values(st.clubs);if(!rows.length)return;
  const counts=rows.map(r=>r.used.length);
  st.history=[{season,clubs:counts.length,average:Math.round(counts.reduce((a,b)=>a+b,0)/counts.length*100)/100,max:Math.max(...counts),min:Math.min(...counts)},...st.history].slice(0,HISTORY);
 }
 function ensure(s){
  if(!s.espoirsMatch)s.espoirsMatch={version:1,policy:POLICY,season:s.season,clubs:{},history:[]};
  const st=s.espoirsMatch;
  if(st.season!==s.season){archive(st,st.season);st.season=s.season;st.clubs={};}
  return st;
 }
 function row(st,s,clubId){
  return st.clubs[clubId]||(st.clubs[clubId]={q:seasonGoal(s,clubId),used:[],plan:null,sheets:0,total:0,window:0,windowTotal:0,low:0,lowTotal:0});
 }
 // Quota du club (JIFF en Top 14 / Pro D2, EQP en Premiership) : {target, yes(p)} ou null (jiff.cjs).
 const quotaOf=(s,c)=>typeof CDJiff!=='undefined'&&CDJiff&&CDJiff.qualifierFor&&s.jiff?.version===1&&c?CDJiff.qualifierFor(s,c.id):null;
 const jiffOn=(s,c)=>!!quotaOf(s,c);
 // Joueurs de l'équipe première absents ce week-end : sélections (mode monde) et blessés.
 function absences(s,c){
  let released=0;
  try{
   const f=fixtureOf(s,c);
   if(f?.date&&typeof CDWorldCareer!=='undefined')released=c.players.filter(p=>!p.espoirLoan&&CDWorldCareer.clubReleaseOn(s,p.id,f.date)).length;
  }catch(e){released=0;}
  const injured=c.players.filter(p=>!p.espoirLoan&&p.injury>0).length;
  return {released,injured};
 }
 // Enjeu faible : adversaire nettement plus faible, ou club à l'abri en fin de saison.
 function lowStakes(s,c,opponent,key){
  const level=t=>{const r=t.players.map(p=>p.rating||0).sort((a,b)=>b-a).slice(0,23);return r.reduce((a,b)=>a+b,0)/Math.max(1,r.length);};
  if(!opponent)return false;
  return level(c)-level(opponent)>=3||unit(key+':stake:'+c.id)<.12;
 }
 // Rencontre de championnat de la journée pour ce club : {opponent, date} ou null (repos, coupe, phase finale).
 function fixtureOf(s,c){
  try{
   if(typeof CDWorldCareer!=='undefined'&&CDWorldCareer.active(s)){
    const f=CDWorldCareer.fixtures(s).find(x=>x.homeId===c.id||x.awayId===c.id);
    return f&&f.phase==='league'?{opponent:s.clubs[f.homeId===c.id?f.awayId:f.homeId],date:f.date}:null;
   }
   if(typeof CDFranceCompetition!=='undefined'&&CDFranceCompetition.active(s)){
    const f=CDFranceCompetition.currentFixtures(s).find(x=>x.pair.includes(c.id));
    return f&&f.phase==='league'?{opponent:s.clubs[f.pair[0]===c.id?f.pair[1]:f.pair[0]],date:null}:null;
   }
   const pair=(typeof roundPairs==='function'?roundPairs():[]).find(x=>x.includes(c.id));
   return pair?{opponent:s.clubs[pair[0]===c.id?pair[1]:pair[0]],date:null}:null;
  }catch(e){return null;}
 }
 // Plan de la journée pour un club : liste d'Espoirs (ids) retenus, mémorisée pour que toute
 // reconstruction de la feuille pendant la journée donne le même résultat.
 function plan(s,c){
  const st=ensure(s),key=weekKey(s),r=row(st,s,c.id);
  if(r.plan&&r.plan.key===key)return r.plan;
  const pool=academyOf(s,c.id)||[];
  const eligible=pool.filter(p=>clubMatchEligible(p)&&id(p.id)&&p.age>=18&&p.age<=21&&Number.isFinite(p.rating)&&Number.isInteger(p.fam));
  const week=weekOf(s),remaining=Math.max(1,roundsTotal()-week);
  const fx=fixtureOf(s,c);if(!fx){r.plan={key,ids:[],window:false,low:false,pending:false};return r.plan;}
  const opp=fx.opponent,abs=absences(s,c);
  const windowWeek=abs.released>=2,low=lowStakes(s,c,opp,key);
  // Espérance d'Espoirs par feuille : base, plus les absents (sélections, blessés), plus l'enjeu faible.
  let lambda=.72+.16*Math.min(5,abs.released)*(windowWeek?1.6:1)+.1*Math.min(4,abs.injured)+(low?.55:0);
  lambda=Math.min(MAX_SLOTS,lambda);
  let k=Math.floor(lambda)+(unit(key+':k:'+c.id)<lambda-Math.floor(lambda)?1:0);
  const used=new Set(r.used),chosen=[],taken=new Set();
  const byRank=list=>list.slice().sort((a,b)=>b.rating-a.rating||(a.id<b.id?-1:1));
  for(let i=0;i<k;i++){
   const open=r.q-r.used.length-chosen.filter(x=>!used.has(x)).length;
   const usedAvailable=byRank(eligible.filter(p=>used.has(p.id)&&!taken.has(p.id)));
   const fresh=eligible.filter(p=>!used.has(p.id)&&!taken.has(p.id));
   // Cadence des débuts : rattraper l'objectif d'ici la fin de saison, plus vite en fenêtre.
   const pNew=open<=0?0:Math.min(1,(open/(remaining+1))*(windowWeek?2.4:1.35)*(low?1.3:1)+(r.used.length===0?.35:0));
   let pick=null;
   if(fresh.length&&(unit(key+':new:'+i+':'+c.id)<pNew||!usedAvailable.length)&&open>0){
    // Les nouveaux sont tirés parmi les meilleurs du centre, avec une part de hasard.
    const ranked=byRank(fresh).slice(0,Math.max(4,Math.ceil(fresh.length/3)));
    pick=ranked[hash(key+':pick:'+i+':'+c.id)%ranked.length];
   }else if(usedAvailable.length){
    pick=usedAvailable[hash(key+':again:'+i+':'+c.id)%Math.min(usedAvailable.length,6)];
   }
   if(pick){chosen.push(pick.id);taken.add(pick.id);}
  }
  r.plan={key,ids:chosen,window:windowWeek,low,pending:true};
  return r.plan;
 }
 // Prête les Espoirs du plan à l'effectif (déplacés, jamais copiés : identifiants uniques).
 function materialize(s,c,pl){
  const pool=academyOf(s,c.id);if(!pool)return [];
  const out=[];
  for(const pid of pl.ids){
   if(c.players.some(p=>p.id===pid)){out.push(pid);continue;}
   const p=pool.find(x=>x.id===pid);if(!p)continue;
   const rest=pool.filter(x=>x.id!==pid);pool.length=0;pool.push(...rest);
   p.espoirLoan=true;p.academy=false;p.contractEnd=s.season;c.players.push(p);out.push(pid);
  }
  return out;
 }
 function returnLoans(s,keepKeyFor=null,only=null){
  let n=0;
  for(const c of s.clubs){
   if(c.id===s.club||only&&!only.includes(c.id))continue;
   const loaned=c.players.filter(p=>p.espoirLoan);if(!loaned.length)continue;
   const live=s.live&&!s.live.finished&&s.live.pair?.includes(c.id);
   if(live)continue;
   const pool=academyOf(s,c.id);if(!pool)continue;
   if(keepKeyFor&&s.espoirsMatch?.clubs?.[c.id]?.plan?.key===keepKeyFor)continue;
   c.players=c.players.filter(p=>!p.espoirLoan);
   for(const p of loaned){delete p.espoirLoan;p.academy=true;p.contractEnd=null;pool.push(p);n++;}
  }
  return n;
 }
 // Remplace, sur la feuille, les joueurs les plus faibles compatibles par les Espoirs du plan.
 function inject(s,c,sheet,ids){
  const players=new Map(c.players.map(p=>[p.id,p]));
  const lineup=sheet.lineup.slice(),bench=sheet.bench.slice();
  const onSheet=new Set([...lineup,...bench].filter(Boolean));
  const Q=quotaOf(s,c),jiffGuard=!!Q,isQ=p=>!!Q&&!!p&&Q.yes(p);
  let jiffCount=[...onSheet].filter(x=>isQ(players.get(x))).length;
  const floor=Math.min(jiffCount,Q?Q.target:JIFF_TARGET);
  const rate=p=>p?.rating||0;
  for(const pid of ids){
   if(onSheet.has(pid))continue;
   const e=players.get(pid);if(!clubMatchEligible(e))continue;
   const options=[];
   bench.forEach((x,j)=>{if(typeof benchEligible!=='function'||benchEligible(e,j))options.push({list:bench,i:j,cur:players.get(x),bench:true});});
   lineup.forEach((x,i)=>{if(typeof slotEligible!=='function'||slotEligible(e,i))options.push({list:lineup,i,cur:players.get(x),bench:false});});
   // Banc d'abord, puis XV ; on remplace le moins bon à ce poste, jamais un Espoir déjà placé.
   options.sort((a,b)=>(a.bench===b.bench?0:a.bench?-1:1)||rate(a.cur)-rate(b.cur));
   const target=options.find(o=>{
    if(o.cur&&ids.includes(o.cur.id))return false;
    if(!jiffGuard)return true;
    const drop=o.cur&&isQ(o.cur)&&!isQ(e)?1:0;
    return jiffCount-drop>=floor;
   });
   if(!target)continue;
   if(isQ(target.cur))jiffCount--;
   if(isQ(e))jiffCount++;
   target.list[target.i]=pid;onSheet.add(pid);
  }
  return {...sheet,lineup,bench};
 }
 function record(s,c,pl,sheet){
  // Compte à la première construction de la feuille de la journée (le plan est mémorisé).
  const st=ensure(s),r=row(st,s,c.id);
  if(!pl.pending)return;
  const sheetIds=new Set([...sheet.lineup,...sheet.bench]);
  const played=pl.ids.filter(x=>sheetIds.has(x));
  pl.pending=false;pl.ids=played;
  r.sheets++;r.total+=played.length;if(pl.window){r.window++;r.windowTotal+=played.length;}if(pl.low){r.low++;r.lowTotal+=played.length;}
  for(const x of played)if(!r.used.includes(x))r.used.push(x);
 }
 function sheetFor(s,c,sheet){
  const pl=plan(s,c);
  if(!pl.ids.length){record(s,c,pl,sheet);return sheet;}
  const ids=materialize(s,c,pl);
  const base=ids.length?inject(s,c,sheet,ids):sheet;
  record(s,c,pl,base);
  return base;
 }
 function validate(s){
  if(!s||s.espoirsMatch===undefined)return true;
  const st=s.espoirsMatch;
  check(shape(st,['version','policy','season','clubs','history'])&&st.version===1&&st.policy===POLICY&&int(st.season,1,s.season),'état invalide');
  check(object(st.clubs)&&Object.keys(st.clubs).length<=500&&Object.entries(st.clubs).every(([k,r])=>int(+k,0,s.clubs.length-1)&&
   shape(r,['q','used','plan','sheets','total','window','windowTotal','low','lowTotal'])&&int(r.q,Q_MIN,Q_MAX)&&Array.isArray(r.used)&&r.used.length<=40&&r.used.every(id)&&
   int(r.sheets,0,400)&&int(r.total,0,400*MAX_SLOTS)&&int(r.window,0,400)&&int(r.windowTotal,0,400*MAX_SLOTS)&&int(r.low,0,400)&&int(r.lowTotal,0,400*MAX_SLOTS)&&
   (r.plan===null||shape(r.plan,['key','ids','window','low','pending'])&&typeof r.plan.key==='string'&&/^\d+:\d+$/.test(r.plan.key)&&Array.isArray(r.plan.ids)&&r.plan.ids.length<=MAX_SLOTS&&r.plan.ids.every(id)&&typeof r.plan.window==='boolean'&&typeof r.plan.low==='boolean'&&typeof r.plan.pending==='boolean')),'saison par club invalide');
  check(Array.isArray(st.history)&&st.history.length<=HISTORY&&st.history.every(h=>shape(h,['season','clubs','average','max','min'])&&int(h.season,1,s.season)&&int(h.clubs,1,500)&&num(h.average,0,40)&&int(h.max,0,40)&&int(h.min,0,40)),'historique invalide');
  return true;
 }
 function project(){
  const s=state();if(!s||!active(s))return {available:false};
  const rows=Object.values(s.espoirsMatch.clubs);
  const mean=rows.length?Math.round(rows.reduce((a,r)=>a+r.used.length,0)/rows.length*100)/100:null;
  return {available:true,season:s.espoirsMatch.season,averageDistinct:mean,history:s.espoirsMatch.history.slice(0,5)};
 }
 // Rapport de la saison en cours ou de la dernière saison pour un club.
 function summary(s){
  if(!s?.espoirsMatch)return null;
  const rows=Object.entries(s.espoirsMatch.clubs).map(([k,r])=>({club:+k,distinct:r.used.length,sheets:r.sheets,perSheet:r.sheets?r.total/r.sheets:0,windowSheets:r.window,windowPerSheet:r.window?r.windowTotal/r.window:0,lowSheets:r.low,lowPerSheet:r.low?r.lowTotal/r.low:0}));
  return rows;
 }

 // ===== Club du joueur : appel d'un Espoir pour compléter la feuille (décision de Léo du 14/11/2026) =====
 // Quand l'effectif pro ne suffit pas à compléter la feuille de 23 (pilier de remplacement introuvable, blessés,
 // sélections), le staff cherche d'abord le meilleur jeune du centre apte au poste : 18 ans au moins, non blessé,
 // note au poste d'au moins 40, de préférence JIFF quand la feuille est sous l'exigence. Le jeune est prêté à
 // l'équipe première pour ce match (même mécanique et même marqueur `espoirLoan` que les clubs de l'ordinateur :
 // il quitte la liste du centre, `academy` passe à false), puis rendu au centre à la clôture de la journée. Aucun
 // contrat, aucune promotion : sans jeune apte, la feuille reste incomplète (match à 22 quand la règle le permet).
 const OWN_MIN_AGE=18,OWN_MIN_NOTE=40,OWN_MAX=4;
 let ownOff=0;
 const rewarded=new WeakSet();
 const ownWorld=s=>!!s&&s===state()&&Array.isArray(s.development?.academy)&&worldOn(s)&&Array.isArray(s.lineup)&&Array.isArray(s.reserves);
 const ownRegistered=s=>typeof CDWorldJapanQuota!=='undefined'&&CDWorldJapanQuota.activeClub&&CDWorldJapanQuota.activeClub(s,s.club);
 const slotOk=(p,slot)=>slot<15?slotEligible(p,slot):benchEligible(p,slot-15);
 // Les qualités d'un jeune du centre sont parfois plus généreuses que son niveau (pilier de niveau 64 dont le rôle
 // pèse 82) : la note au poste affichée, le choix du staff et la force du jeune dans le match doivent être celles
 // d'un joueur de ce niveau, comme pour un pro (note au poste = niveau au poste naturel). Copie recalée : décalage
 // uniforme des qualités pour que la note de son rôle égale son niveau (deux passes : bornes 15-99).
 function calibrated(p){
  if(typeof roleNote!=='function'||!p?.skills||!Number.isFinite(p.rating))return p;
  let q=p;
  for(let pass=0;pass<2;pass++){
   const gap=Math.round(p.rating-roleNote(q));if(Math.abs(gap)<=1)break;
   const skills={};for(const k of Object.keys(q.skills))skills[k]=Math.max(15,Math.min(99,Math.round(q.skills[k]+gap)));
   q={...q,skills};
  }
  return q;
 }
 const noteAt=(p,slot)=>typeof nativePositionAptitudes!=='undefined'?nativePositionAptitudes.rating(calibrated(p),slot):(p.rating||0);
 // Note d'un renfort à cette place, ou null s'il n'y joue pas : poste naturel ou couvert, mêmes rôles que la Composition
 // (tactics_selection.gd, ROLES : les deux deuxième ligne, les deux ailiers… se valent).
 const ROLES=[1,2,3,4,4,6,6,8,9,10,11,12,12,11,15];
 const noteAuPoste=(p,slot)=>{
  if(typeof nativePositionAptitudes==='undefined')return slotEligible(p,slotNumber(slot)-1)?noteAt(p,slot):null;
  const q=calibrated(p),a=nativePositionAptitudes.project(q),role=ROLES[slotNumber(slot)-1];
  return [a.primaryPosition,...a.primaryPositions,...a.secondaryPositions].some(n=>ROLES[n-1]===role)?noteAt(p,slot):null;
 };
 const slotLabel=slot=>slot<15?POS[slot]:BENCH_LABELS[slot-15];
 const slotNumber=slot=>typeof nativePositionAptitudes!=='undefined'?nativePositionAptitudes.positionNumber(slot):slot+1;
 // Marqueur de prêt du club du joueur : identifiant de la rencontre pour laquelle le jeune est appelé (texte compact) ;
 // le jeune est rendu au centre dès que cette rencontre est passée. Les clubs de l'ordinateur posent simplement `true`.
 const ownFixtureId=s=>{try{return CDWorldCareer.matchFixture(s)?.id??null;}catch(e){return null;}};
 let inReturn=false;
 const callable=(s,p)=>clubMatchEligible(p)&&id(p.id)&&!p.espoirLoan&&p.age>=OWN_MIN_AGE;
 // Places restant vides après le travail du staff sur la feuille actuelle (copie : aucun effet de bord).
 function repairedVacancies(s){
  const own=s.clubs[s.club],team={...own,players:own.players.map(p=>({...p}))};
  const sheet=buildSheet(team,s.lineup,s.reserves);
  return sheet.lineup.concat(sheet.bench).flatMap((x,i)=>x?[]:[i]);
 }
 function callableVacancies(s){
  const slots=repairedVacancies(s);
  if(feuilleMode()==='historique')return slots;
  const selected=s.lineup.concat(s.reserves);
  return slots.filter(slot=>{
   const p=player(selected[slot]);
   return !p||p.injury||CDWorldCareer.clubReleaseOn(s,p.id)||!slotOk(p,slot);
  });
 }
 const ownQ=(s,p)=>{const Q=quotaOf(s,s.clubs[s.club]);return !!Q&&Q.yes(p);};
 function ownCandidates(s,slot,taken,wantJiff){
  const out=[];
  for(const p of s.development.academy){
   if(!callable(s,p)||taken.has(p.id)||!slotOk(p,slot))continue;
   const note=noteAt(p,slot);if(!(note>=OWN_MIN_NOTE))continue;
   out.push({p,slot,note,jiff:ownQ(s,p),value:note*(.5+(p.condition??100)*.005)});
  }
  return out.sort((a,b)=>(wantJiff?Number(b.jiff)-Number(a.jiff):0)||b.value-a.value||(a.p.id<b.p.id?-1:1));
 }
 // Meilleur jeune par place vide (jamais le même deux fois), places rares d'abord ; la règle JIFF guide le choix.
 function propose(s,slots){
  const own=s.clubs[s.club],byId=new Map(own.players.map(p=>[p.id,p]));
  const Q=quotaOf(s,own),jOn=!!Q,onSheet=s.lineup.concat(s.reserves).filter(x=>x&&byId.has(x));
  let jiffCount=jOn?onSheet.filter(x=>clubMatchEligible(byId.get(x))&&Q.yes(byId.get(x))).length:0;
  const order=slots.slice(0,OWN_MAX).map(slot=>({slot,n:ownCandidates(s,slot,new Set(),false).length})).sort((a,b)=>a.n-b.n||a.slot-b.slot).map(x=>x.slot);
  const taken=new Set(),picks=[],options=new Map();
  for(const slot of order){
   const wantJiff=jOn&&jiffCount<Q.target,list=ownCandidates(s,slot,taken,wantJiff);
   options.set(slot,list);
   if(!list.length)continue;
   taken.add(list[0].p.id);picks.push(list[0]);if(list[0].jiff)jiffCount++;
  }
  picks.sort((a,b)=>a.slot-b.slot);
  return {picks,options};
 }
 const rowOf=(s,c)=>({id:c.p.id,name:c.p.name,age:c.p.age,pos:c.p.pos,rating:c.p.rating,note:Math.round(c.note),condition:Math.round(c.p.condition??100),jiff:c.jiff});
 // Offre publiée dans le modèle (selection.espoirs) : places vides, jeune proposé par défaut et alternatives.
 function offers(s){
  if(!ownWorld(s)||s.live||s.phase==='ended'||ownRegistered(s))return null;
  const slots=callableVacancies(s);if(!slots.length)return null;
  const {picks,options}=propose(s,slots);
  const proposed=new Map(picks.map(c=>[c.slot,c.p.id]));
  const rows=slots.slice(0,OWN_MAX).map(slot=>({slot,number:slotNumber(slot),label:slotLabel(slot),proposedId:proposed.get(slot)??null,
   candidates:(options.get(slot)||[]).slice(0,3).map(c=>rowOf(s,c))}));
  return picks.length?{minAge:OWN_MIN_AGE,slots:rows,available:true}:null;
 }
 function loanOut(s,p){
  const pool=s.development.academy,at=pool.indexOf(p);if(at<0)throw Error('Espoir introuvable au centre.');
  pool.splice(at,1);p.espoirLoan=ownFixtureId(s)||true;p.academy=false;p.contractEnd=s.season;
  // Prêté à l'équipe première : ses qualités rejoignent son niveau (il joue comme le joueur de ce niveau qu'annonce l'offre).
  const fit=calibrated(p);if(fit!==p)p.skills=fit.skills;
  s.clubs[s.club].players.push(p);
 }
 // Rend au centre les jeunes appelés : `which` = 'all' (tous), 'unused' (hors feuille) ou 'stale' (rencontre passée) ;
 // jamais pendant leur match.
 function returnOwn(s,which='unused'){
  if(!ownWorld(s)||inReturn)return 0;
  if(which===true)which='all';
  const own=s.clubs[s.club],sheet=new Set(s.lineup.concat(s.reserves).filter(Boolean)),now=ownFixtureId(s);
  const back=own.players.filter(p=>p.espoirLoan&&(which==='all'||(which==='stale'?typeof p.espoirLoan==='string'&&p.espoirLoan!==now:!sheet.has(p.id))));
  if(!back.length)return 0;
  if(s.live&&!s.live.finished&&s.live.pair?.includes(s.club))return 0;
  // Matchs des jeunes joués jusqu'à aujourd'hui AVANT le retour : un jeune qui était avec les pros cette semaine
  // ne joue pas aussi avec le centre le même week-end (calendrier journalier : ces matchs attendent la clôture).
  if(!s.live&&!s.brouillonJeunes&&typeof CDYouthMatches!=='undefined'&&CDYouthMatches&&typeof CDYouthMatches.process==='function')CDYouthMatches.process(s,CDYouthMatches.today(s));
  inReturn=true;
  try{
   const gone=new Set(back.map(p=>p.id));
   own.players=own.players.filter(p=>!gone.has(p.id));
   for(const p of back){delete p.espoirLoan;p.academy=true;delete p.contractEnd;s.development.academy.push(p);}
   let changed=false;
   s.lineup=s.lineup.map(x=>gone.has(x)?(changed=true,null):x);s.reserves=s.reserves.map(x=>gone.has(x)?(changed=true,null):x);
   if(changed&&!s.live&&typeof repairSheet==='function')repairSheet();
  }finally{inReturn=false;}
  return back.length;
 }
 function placeOwn(s,pairs){
  for(const {slot,p} of pairs){
   loanOut(s,p);
   if(slot<15)s.lineup[slot]=p.id;else s.reserves[slot-15]=p.id;
  }
 }
 // Commande : { assignments: [{ slot, playerId }] } — appelle les jeunes choisis sur les places vides de la feuille.
 function callUp(s,assignments){
  check(ownWorld(s)&&!s.live&&s.phase!=='ended','appel impossible pendant le match ou après la saison');
  check(!ownRegistered(s),'ce club inscrit ses joueurs : aucun appel');
  check(Array.isArray(assignments)&&assignments.length>=1&&assignments.length<=OWN_MAX&&assignments.every(a=>shape(a,['slot','playerId'])&&int(a.slot,0,22)&&id(a.playerId)),'places invalides');
  returnOwn(s);
  check(ownFixtureId(s)!==null,'aucune rencontre à préparer');
  const vacant=new Set(callableVacancies(s));
  check(new Set(assignments.map(a=>a.slot)).size===assignments.length&&new Set(assignments.map(a=>a.playerId)).size===assignments.length,'doublon');
  const pairs=assignments.map(a=>{
   check(vacant.has(a.slot),'la place '+(a.slot+1)+' n’est pas vide');
   const p=s.development.academy.find(x=>x.id===a.playerId);
   check(callable(s,p)&&slotOk(p,a.slot)&&noteAt(p,a.slot)>=OWN_MIN_NOTE,'jeune indisponible ou inapte à ce poste');
   return {slot:a.slot,p};
  });
  // La feuille actuelle est conservée : un titulaire déjà placé ne bouge pas ; seules les places vides se remplissent.
  if(feuilleMode()==='historique'){
   const before=s.lineup.concat(s.reserves),sheet=buildSheet(s.clubs[s.club],before.slice(0,15),before.slice(15));
   s.lineup=sheet.lineup;s.reserves=sheet.bench;
  }
  placeOwn(s,pairs);
  return {espoirAppele:pairs.map(({slot,p})=>({slot,playerId:p.id,name:p.name}))};
 }
 function release(s,playerId){
  check(ownWorld(s)&&!s.live,'retour impossible pendant le match');
  const own=s.clubs[s.club],p=own.players.find(x=>x.id===playerId&&x.espoirLoan);check(p,'jeune non appelé');
  s.lineup=s.lineup.map(x=>x===playerId?null:x);s.reserves=s.reserves.map(x=>x===playerId?null:x);
  return {espoirRendu:{playerId,returned:returnOwn(s)}};
 }
 // Composition automatique du staff : la feuille est d'abord faite avec les seuls pros (sélection habituelle, règle
 // JIFF comprise) ; chaque place restée vide reçoit ensuite le meilleur jeune apte du centre. Le jeune ne déplace
 // jamais un pro déjà retenu : il comble seulement le trou, comme en vrai.
 function completeOwn(s){
  if(feuilleMode()!=='historique'||!ownWorld(s)||ownOff||s.live||s.phase!=='league'||ownRegistered(s)||typeof nextMatch!=='function'||!nextMatch())return false;
  returnOwn(s);
  const slots=s.lineup.concat(s.reserves).flatMap((x,i)=>x?[]:[i]);if(!slots.length)return false;
  const {picks}=propose(s,slots);if(!picks.length)return false;
  placeOwn(s,picks.map(c=>({slot:c.slot,p:c.p})));
  return true;
 }
 // Match délégué avec « Appeler un espoir » alors que la composition reste au joueur : on remplit seulement les places vides.
 function callUpProposed(s){
  if(!ownWorld(s)||ownOff||s.live||s.phase==='ended'||ownRegistered(s))return [];
  returnOwn(s);
  const slots=repairedVacancies(s);if(!slots.length)return [];
  const {picks}=propose(s,slots);if(!picks.length)return [];
  const before=s.lineup.concat(s.reserves),sheet=buildSheet(s.clubs[s.club],before.slice(0,15),before.slice(15));
  s.lineup=sheet.lineup;s.reserves=sheet.bench;
  placeOwn(s,picks.map(c=>({slot:c.slot,p:c.p})));
  return picks.map(c=>c.p.id);
 }
 function exactSheetPossible(s,team){
  const slots=Array.from({length:23},(_,slot)=>slot);
  const candidates=new Map(slots.map(slot=>[slot,team.players.filter(p=>slotOk(p,slot))]));
  const assigned=nativePositionAptitudes.assignFront(candidates,slots);
  if(assigned.size===23)return true;
  if(assigned.size<22)return false;
  for(const vacant of [16,17]){
   const reduced=nativePositionAptitudes.assignFront(candidates,slots.filter(slot=>slot!==vacant));
   if(reduced.size!==22)continue;
   const ids=slots.map(slot=>reduced.get(slot)??null);
   if(CDNationaleReducedBench?.vacancy({...s,lineup:ids.slice(0,15),reserves:ids.slice(15)}))return true;
  }
  return false;
 }
 // Vérifie aussi les permutations possibles entre le XV et le banc avant d'appeler un jeune.
 // Impasse (décision de Léo, 03/12/2026) : aucune feuille complète possible avec les professionnels disponibles.
 // Sans mutation : null si une feuille est possible, sinon les deux feuilles partielles à départager.
 // Professionnels disponibles pour la rencontre du club : ni blessés, ni suspendus, ni en sélection, inscrits s'il le faut.
 function ownAvailable(s){
  const own=s.clubs[s.club],inscriptions=ownRegistered(s)?CDWorldJapanQuota.registrationIds(s,own):null;
  return own.players.filter(p=>!p.injury&&!(p.suspension>0)&&!CDWorldCareer.clubReleaseOn(s,p.id)&&(!inscriptions||inscriptions.has(p.id)));
 }
 function ownImpasse(s){
  if(!ownWorld(s)||!ownFixtureId(s))return null;
  const own=s.clubs[s.club],registered=ownRegistered(s);
  const available=ownAvailable(s);
  const team={...own,players:available.map(p=>({...p}))};
  const ids=sheet=>sheet.lineup.concat(sheet.bench);
  const possible=sheet=>ids(sheet).every(Boolean)||CDNationaleReducedBench?.vacancy({...s,lineup:sheet.lineup,reserves:sheet.bench});
  const preferred=buildSheet(team,s.lineup,s.reserves);
  if(possible(preferred))return null;
  const fresh=buildSheet(team);
  if(possible(fresh))return null;
  if(registered?CDWorldJapanQuota.hasAvailableSheet(s,available):exactSheetPossible(s,team))return null;
  return {preferred,fresh};
 }
 // « Je fais moi-même » (décision du 03/12/2026) : en impasse, seules les places de la feuille du manager qu'aucun pro
 // disponible hors de la feuille ne peut tenir (plus grand jumelage places/joueurs) reviennent au centre ; les autres
 // places ouvertes restent au manager. Sans mutation : null hors impasse.
 function ownImpossibleSlots(s){
  if(!ownImpasse(s))return null;
  const available=new Map(ownAvailable(s).map(p=>[p.id,p])),kept=new Set(),open=[];
  s.lineup.concat(s.reserves).forEach((id,slot)=>{const p=available.get(id);if(p&&!kept.has(id)&&slotOk(p,slot))kept.add(id);else open.push(slot);});
  const rest=[...available.values()].filter(p=>!kept.has(p.id));
  const held=nativePositionAptitudes.assignFront(new Map(open.map(slot=>[slot,rest.filter(p=>slotOk(p,slot))])),open);
  return {open,impossible:open.filter(slot=>!held.has(slot))};
 }
 // Impasse d'un club qui inscrit ses joueurs (League One) : le manager ne peut pas appeler d'espoir et le quota (14 A-1,
 // au plus 6 B/C) peut rendre toute feuille illégale, avec ou sans place impossible. Chemin d'avant la composition
 // « comme FM » (feuille déclarée complète, le staff complète au coup d'envoi), sinon la carrière resterait bloquée.
 function quotaImpasse(s,r){return !!r&&ownRegistered(s);}
 // Feuille du manager prête malgré l'impasse : chaque place encore ouverte est impossible (le centre la couvrira).
 function manualImpasse(s){const r=ownImpossibleSlots(s);return quotaImpasse(s,r)||!!r&&r.impossible.length>0&&r.impossible.length===r.open.length;}
 function emergencyOwnSheet(s){
  if(feuilleMode()==='manuel'){const r=ownImpossibleSlots(s);if(!r)return [];if(!quotaImpasse(s,r))return fillOwnSlots(s,r.impossible,[]);}
  const impasse=ownImpasse(s);if(!impasse)return [];
  const {preferred,fresh}=impasse;
  const ids=sheet=>sheet.lineup.concat(sheet.bench);
  const count=sheet=>ids(sheet).filter(Boolean).length;
  const best=count(preferred)>=count(fresh)?preferred:fresh;
  s.lineup=best.lineup;s.reserves=best.bench;
  const called=callUpProposed(s);
  return fillOwnSlots(s,s.lineup.concat(s.reserves).flatMap((id,i)=>id?[]:[i]),called);
 }
 // Un jeune par place donnée : le meilleur apte du centre, sinon un jeune créé au poste (catégorie A-1 si inscription).
 function fillOwnSlots(s,slots,called){
  const own=s.clubs[s.club],registered=ownRegistered(s);
  const used=new Set([...s.clubs.flatMap(c=>c.players),...s.development.academy,
   ...(s.aiRoster?.academies??[]).flatMap(a=>a.players),...(s.economy?.freeAgents??[]),...s.market].map(p=>p.id));
  let serial=500;
  for(const slot of slots){
   if(own.players.length>=100)break;
   let p=registered?null:ownCandidates(s,slot,new Set(),false)[0]?.p;
   if(!p){
    const target=slot<15?slot:[1,0,2,3,5,8,9,10][slot-15];
    do{
     while(used.has('youth-'+s.club+'-'+s.season+'-'+serial))serial++;
     p=academyPlayer(s.club,target,s.season,serial++,true);
     p.age=Math.max(OWN_MIN_AGE,p.age);
    }while(registered&&CDWorldJapanQuota.classified(s,p).category!=='A-1');
    s.development.academy.push(p);used.add(p.id);
   }
   placeOwn(s,[{slot,p}]);called.push(p.id);
  }
  return called;
 }
 function setOff(on){ownOff=Math.max(0,ownOff+(on?1:-1));}
 // Jeunes qui montent pour le match (décision de Léo du 31/12/2026 : proposés avant les renforts payants) : ce que le
 // coup d'envoi ferait d'une feuille incomplète sans autre choix du manager (emergencyOwnSheet, callUpProposed). Hors
 // impasse (feuille à 22 ouverte), le coup d'envoi n'appelle personne : ce sont les jeunes proposés pour les places vides.
 function monter(s){
  if(!ownWorld(s)||s.live||s.phase==='ended'||ownFixtureId(s)===null)return [];
  returnOwn(s);
  if(feuilleMode()==='historique')return callUpProposed(s);
  if(feuilleMode()!=='manuel'&&sheetErrors().length)repairSheet();
  const urgence=emergencyOwnSheet(s);
  if(urgence.length||ownRegistered(s))return urgence;
  const slots=callableVacancies(s);if(!slots.length)return [];
  const {picks}=propose(s,slots);
  placeOwn(s,picks.map(c=>({slot:c.slot,p:c.p})));
  return picks.map(c=>c.p.id);
 }
 // Copie de travail du club (effectif, centre, feuille) : un devis ne change rien à la carrière.
 function brouillon(s){
  const own=s.clubs[s.club],clubs=s.clubs.slice();
  clubs[s.club]={...own,players:own.players.map(p=>({...p}))};
  return {...s,brouillonJeunes:true,clubs,economy:s.economy&&{...s.economy},development:{...s.development,academy:s.development.academy.map(p=>({...p}))},lineup:s.lineup.slice(),reserves:s.reserves.slice()};
 }
 // Devis des jeunes : la montée jouée sur la copie ; [{slot, number, label, id, name, age, pos, rating}] dans l'ordre de la feuille.
 function devisJeunes(s){
  if(!ownWorld(s)||s.live||s.phase==='ended')return [];
  const etat=s;
  try{
   S=brouillon(etat);
   return nativeRandomPreview(()=>{
    const ids=new Set(monter(S));
    return S.lineup.concat(S.reserves).flatMap((x,slot)=>{
     if(!ids.has(x))return [];
     const p=S.clubs[S.club].players.find(q=>q.id===x);
     return [{slot,number:slotNumber(slot),label:slotLabel(slot),id:p.id,name:p.name,age:p.age,pos:p.pos,rating:p.rating,niveau:noteAt(p,slot)}];
    });
   });
  }finally{S=etat;}
 }
 // Commande « Faire monter les jeunes » : { confirmed: true, expectedIds }.
 function monterCommande(s,payload){
  check(ownWorld(s)&&!s.live&&s.phase!=='ended','appel impossible pendant le match ou après la saison');
  check(object(payload)&&payload.confirmed===true&&Array.isArray(payload.expectedIds),'appel à confirmer');
  const devis=devisJeunes(s);
  check(devis.length,'aucun jeune à faire monter');
  check(devis.length===payload.expectedIds.length&&devis.every(x=>payload.expectedIds.includes(x.id)),'la feuille a changé : consulte la nouvelle proposition');
  monter(s);
  return {espoirAppele:devis.map(x=>({slot:x.slot,playerId:x.id,name:x.name}))};
 }
 // Alerte d'avant-match (décision de Léo du 19/11/2026, plus de plancher de 40 pour le club joué) : places de la
 // feuille de 23 (premières lignes comprises) que les seuls professionnels disponibles le jour du prochain match ne
 // peuvent pas tenir (blessés, suspendus, joueurs retenus en sélection et jeunes déjà appelés exclus). Lecture
 // seule (copie de l'effectif) : {fixtureId, date, slots:[{slot, number, label}], youth} ou null si la feuille tient.
 // `youth` : places que le centre de formation peut couvrir (même règle que l'appel d'un espoir).
 function shortage(s){
  if(!ownWorld(s)||s.live||s.phase==='ended'||ownRegistered(s))return null;
  let f=null;try{f=CDWorldCareer.fixtures(s).find(x=>x.homeId===s.club||x.awayId===s.club)||null;}catch(e){f=null;}
  if(!f)try{const today=CDWorldCareer.calendarToday(s);f=(s.worldMode.fixtures||[]).filter(x=>(x.homeId===s.club||x.awayId===s.club)&&(!today||x.date>=today)).sort((a,b)=>a.date<b.date?-1:a.date>b.date?1:0)[0]||null;}catch(e){f=null;}
  const own=s.clubs[s.club],date=f?.date||null;
  const away=p=>{try{return !!date&&CDWorldCareer.clubReleaseOn(s,p.id,date);}catch(e){return false;}};
  const pros=own.players.filter(p=>!p.espoirLoan&&!(p.suspension>0)&&!away(p)).map(p=>({...p}));
  const sheet=buildSheet({...own,players:pros});
  const slots=sheet.lineup.concat(sheet.bench).flatMap((x,i)=>x?[]:[i]);
  if(!slots.length)return null;
  const {picks}=propose(s,slots);
  return {fixtureId:f?.id??null,date,slots:slots.map(slot=>({slot,number:slotNumber(slot),label:slotLabel(slot)})),youth:picks.length};
 }
 // Fin du match : expérience et moral du jeune appelé, puis une ligne dans le fil d'actualité.
 function rewardOwn(s,l){
  if(!ownWorld(s)||!l||rewarded.has(l)||!l.pair?.includes(s.club)||l.userSide===undefined||l.userSide<0)return;
  rewarded.add(l);
  const side=l.userSide,sh=l.sheets?.[side];if(!sh)return;
  for(const p of s.clubs[s.club].players){
   if(!p.espoirLoan)continue;
   const minutes=sh.minutes?.[p.id]||0;
   // Inscrit sur la feuille mais jamais entré en jeu : une petite expérience (le tiers de celle d'un joueur qui joue).
   const inscrit=!minutes&&[...(sh.on||[]),...(sh.bench||[])].includes(p.id);
   if(!minutes&&!inscrit)continue;
   const part=minutes?0.1:0.033;
   if(typeof growPlayer==='function'&&typeof ageGrowth==='function'){try{growPlayer(p,part*ageGrowth(p),false);}catch(e){/* progression facultative */}}
   // Moral borné comme partout ailleurs (20 à 95, saves.js le refuse au-delà) : sans plancher de 40, le même espoir
   // peut être appelé souvent et dépassait 95 (« données de carrière incohérentes » à l'enregistrement).
   if(p.satisfaction&&typeof p.satisfaction.score==='number')p.satisfaction.score=Math.max(20,Math.min(95,p.satisfaction.score+(minutes?4:1)));
   if(typeof news==='function')news(minutes?`${p.name}, appelé du centre de formation, a disputé ${Math.round(minutes)} minutes avec l’équipe première : de l’expérience et de la confiance.`:`${p.name}, appelé du centre de formation, était sur la feuille sans entrer en jeu : un peu d’expérience au contact de l’équipe première.`);
  }
 }
 function execute(command,payload){
  const s=state();
  if(command==='espoir_appeler')return callUp(s,payload?.assignments);
  if(command==='espoirs_monter')return monterCommande(s,payload);
  if(command==='espoir_rendre'){check(object(payload)&&id(payload.playerId),'jeune invalide');return release(s,payload.playerId);}
  throw Error('Espoirs en feuille : commande inconnue.');
 }
 // Armé uniquement pendant la création d'un match simulé de l'ordinateur : les prêts n'existent alors
// que le temps de la simulation et sont rendus dès la fin de ce match (applyMatchInjuries).
 let armed=0;
 const worldOn=s=>typeof CDWorldCareer!=='undefined'&&CDWorldCareer.active(s);
 function withArmed(fn){armed++;try{return fn();}finally{armed--;}}
 function installHooks(){
  if(typeof buildSheet==='function'&&!buildSheet.__espoirsMatch){
   const original=buildSheet,wrapped=function(c,preferred=[],preferredBench=[]){
    const sheet=original.apply(this,arguments);const s=state();
    if(!armed||!s||!c||c.id===s.club||preferred.length||preferredBench.length||s.phase!=='league'||!worldOn(s)||!s.aiRoster?.academies?.length||!Array.isArray(s.clubs))return sheet;
    if(typeof validatingStartup!=='undefined'&&validatingStartup)return sheet;
    return sheetFor(s,c,sheet);
   };
   Object.assign(wrapped,original);wrapped.__espoirsMatch=true;buildSheet=wrapped;
  }
  if(typeof createRugbyMatch==='function'&&!createRugbyMatch.__espoirsMatch){
   const original=createRugbyMatch,wrapped=function(pair,legacy,automated){
    if(automated!==true)return original.apply(this,arguments);
    const args=arguments,self=this;
    return withArmed(()=>original.apply(self,args));
   };
   Object.assign(wrapped,original);wrapped.__espoirsMatch=true;createRugbyMatch=wrapped;
  }
  if(typeof applyMatchInjuries==='function'&&!applyMatchInjuries.__espoirsMatch){
   const original=applyMatchInjuries,wrapped=function(l){
    try{return original.apply(this,arguments);}
    finally{const s=state();if(s&&active(s)&&l?.pair)returnLoans(s,null,l.pair);}
   };
   Object.assign(wrapped,original);wrapped.__espoirsMatch=true;applyMatchInjuries=wrapped;
  }
  if(typeof finishRound==='function'&&!finishRound.__espoirsMatch){
   const original=finishRound,wrapped=function(){
    const s=state();
    try{return original.apply(this,arguments);}
    finally{if(s&&active(s)&&S===s&&!(s.live&&!s.live.finished))returnLoans(s);}
   };
   Object.assign(wrapped,original);wrapped.__espoirsMatch=true;finishRound=wrapped;
  }
  if(typeof advanceSeason==='function'&&!advanceSeason.__espoirsMatch){
   const original=advanceSeason,wrapped=function(){const s=state();if(s&&active(s))returnLoans(s);return original.apply(this,arguments);};
   Object.assign(wrapped,original);wrapped.__espoirsMatch=true;advanceSeason=wrapped;
  }
  if(typeof autoLineup==='function'&&!autoLineup.__espoirsOwn){
   const original=autoLineup,wrapped=function(){
    const s=state();
    // Les jeunes déjà appelés pour la feuille précédente retournent au centre : la sélection repart des seuls pros.
     if(ownWorld(s)&&!s.live)returnOwn(s,feuilleMode()==='historique'?'all':'stale');
    const result=original.apply(this,arguments);
    try{completeOwn(s);}catch(e){returnOwn(s,'all');throw e;}
    return result;
   };
   Object.assign(wrapped,original);wrapped.__espoirsOwn=true;autoLineup=wrapped;
  }
  if(typeof applyMatchInjuries==='function'&&!applyMatchInjuries.__espoirsOwn){
   const original=applyMatchInjuries,wrapped=function(l){
    const result=original.apply(this,arguments);
    try{rewardOwn(state(),l);}catch(e){/* récompense facultative */}
    return result;
   };
   Object.assign(wrapped,original);wrapped.__espoirsOwn=true;applyMatchInjuries=wrapped;
  }
  if(typeof finishRound==='function'&&!finishRound.__espoirsOwn){
   const original=finishRound,wrapped=function(){
    const s=state();
    try{return original.apply(this,arguments);}
    finally{if(s&&S===s&&!(s.live&&!s.live.finished))returnOwn(s,'stale');}
   };
   Object.assign(wrapped,original);wrapped.__espoirsOwn=true;finishRound=wrapped;
  }
  if(typeof advanceSeason==='function'&&!advanceSeason.__espoirsOwn){
   const original=advanceSeason,wrapped=function(){const s=state();if(s)returnOwn(s,'all');return original.apply(this,arguments);};
   Object.assign(wrapped,original);wrapped.__espoirsOwn=true;advanceSeason=wrapped;
  }
  // La clôture de la semaine (calendrier journalier) ne passe pas par finishRound : elle finit par repairSheet, hors match.
  if(typeof repairSheet==='function'&&!repairSheet.__espoirsOwn){
   const original=repairSheet,wrapped=function(){
    const s=state();if(ownWorld(s)&&!s.live)returnOwn(s,'stale');
    return original.apply(this,arguments);
   };
   Object.assign(wrapped,original);wrapped.__espoirsOwn=true;repairSheet=wrapped;
  }
  return true;
 }
 return {project,validate,execute,installHooks,withArmed,plan,sheetFor,returnLoans,summary,seasonGoal,ensure,absences,offers,callUp,callUpProposed,emergencyOwnSheet,monter,devisJeunes,noteAt,noteAuPoste,brouillon,impasse:s=>!!ownImpasse(s),manualImpasse,returnOwn,setOff,completeOwn,rewardOwn,shortage};
}
module.exports={files,commands,factory};
