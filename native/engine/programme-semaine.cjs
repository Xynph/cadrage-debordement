'use strict';
// Programme de la semaine, jour par jour (21/11/2026, panneaux de l'Effectif et écran Entraînement › Semaine).
// Le moteur simule UNE séance collective par semaine (trainWeek : charge S.training repos/normal/intense, préparation
// spécifique S.collectiveFocus) ; elle tombe d'elle-même en fin de semaine si le manager ne l'a pas lancée. Depuis le
// 22/11/2026, les séances du programme jour par jour de la semaine (calendar-planning.cjs, Entraînement › Mois) en
// règlent le contenu : écarts de fatigue, condition, progression et organisation collective (hooks plus bas). Ce domaine
// place cette séance et les jours du calendrier réel dans la semaine du calendrier journalier (lundi → dimanche),
// en lecture seule et sans tirage (même état → même programme) :
//  - match : jour de la rencontre du club (CDWorldCareer.userFixture) ;
//  - veille : la veille du match (météo annoncée, plan adverse lu par le staff : world-career.cjs fixerMeteo) ;
//  - seance : la séance collective, trois jours avant le match (jour 2 sans match), ou deux jours après un match
//    trop tôt dans la semaine ; charge = S.training ; faite = S.trained ;
//  - recuperation : le lendemain d'un match du club (match de la semaine ou du week-end précédent) ;
//  - repos : les autres jours.
// Servi dans `clubLife.weekProgram` ; null hors carrière Monde.
const files=Object.freeze([]),commands=Object.freeze([]);
function factory(){
 const DAY=86400000;
 const LETTRES=['L','M','M','J','V','S','D'];
 const state=()=>typeof S==='undefined'?null:S;
 const dated=x=>typeof x==='string'&&/^\d{4}-\d{2}-\d{2}$/.test(x)&&Number.isFinite(Date.parse(x+'T00:00:00Z'));
 const shift=(date,n)=>new Date(Date.parse(date+'T00:00:00Z')+n*DAY).toISOString().slice(0,10);
 const ecart=(a,b)=>Math.round((Date.parse(b+'T00:00:00Z')-Date.parse(a+'T00:00:00Z'))/DAY);
 const CHARGES=['repos','normal','intense'];
 function semaine(s){
  if(!s||!s.worldMode||typeof CDWorldCareer==='undefined'||typeof CDWorldCareer.calendarToday!=='function')return null;
  let today;try{today=CDWorldCareer.calendarToday(s);}catch(e){return null;}
  // Avant-saison (avant-saison.cjs) : sa date du jour remplace celle de la semaine 0, comme dans meta.calendarToday.
  const pre=s.preseason;if(pre&&typeof pre==='object'&&s.round===0&&!(s.worldMode.day>0)&&dated(pre.today))today=pre.today;
  if(!dated(today))return null;
  // Lundi de la semaine du calendrier (la carrière Monde commence ses semaines un lundi : seasonStart).
  const dow=(new Date(today+'T00:00:00Z').getUTCDay()+6)%7,lundi=shift(today,-dow);
  return {today,lundi,aujourdhui:dow};
 }
 function programme(s){
  const w=semaine(s);if(!w)return null;
  let f=null;try{f=CDWorldCareer.userFixture(s);}catch(e){f=null;}
  const own=s.club,joue=new Set((s.history||[]).map(r=>r.fixtureId));
  const m=f&&dated(f.date)?ecart(w.lundi,f.date):null,jm=m!==null&&m>=0&&m<=6?m:null;
  const charge=CHARGES.includes(s.training)?s.training:'normal';
  const jours=LETTRES.map((lettre,i)=>({index:i,date:shift(w.lundi,i),lettre,kind:'repos',today:i===w.aujourdhui,past:i<w.aujourdhui}));
  // Lendemain d'un match du club : match de la veille du lundi (dimanche) ou du samedi précédent → lundi en récupération.
  const derniers=(s.history||[]).filter(r=>Array.isArray(r.pair)&&r.pair.includes(own)&&dated(r.date)).map(r=>ecart(w.lundi,r.date));
  if(derniers.some(d=>d===-1||d===-2))jours[0].kind='recuperation';
  let seance;
  if(jm!==null){
   jours[jm]=Object.assign(jours[jm],{kind:'match',fixtureId:f.id,home:f.homeId===own,neutral:!!f.neutral,opponentId:f.homeId===own?f.awayId:f.homeId,played:joue.has(f.id)||s.worldMode.resultConfirmed===true});
   if(jm+1<=6)jours[jm+1].kind='recuperation';
   if(jm-1>=0)jours[jm-1].kind='veille';
   seance=jm>=3?jm-3:jm+2<=6?jm+2:null;
  }else seance=2;
  // Été vécu jour après jour : aucune séance ne se joue avant l'ouverture (avant-saison.cjs, seancesSuspendues), aucune n'est montrée.
  if(typeof CDPreseason!=='undefined'&&CDPreseason.seancesSuspendues(s))seance=null;
  if(seance!==null){
   jours[seance].kind='seance';
   Object.assign(jours[seance],{charge,focus:typeof s.collectiveFocus==='string'?s.collectiveFocus:'aucune',done:s.trained===true});
  }
  const fait=s.trained===true;
  return {weekStart:w.lundi,today:w.today,todayIndex:w.aujourdhui,matchDay:jm,sessionDay:seance,charge,trained:fait,
   // Séance pas encore lancée alors que son jour est passé : elle reste possible, et tombe sinon en fin de semaine.
   sessionLate:!fait&&seance!==null&&seance<w.aujourdhui,days:jours};
 }
 function project(){
  const s=state();if(!s)return null;
  try{return programme(s);}catch(e){return null;}
 }
 // « Suivre l'adjoint » (calendrier à deux lignes) : ce que lit sa semaine, puis les charges de la semaine en cours avec
 // ce que le moteur sait déjà déléguer (intensité du préparateur, avis du kiné joueur par joueur), en une fois.
 function releveAdjoint(){
  const s=state(),joueurs=(s?.clubs?.[s.club]?.players||[]).filter(p=>!p.injury);
  const fatigue=camp=>{const g_=joueurs.filter(p=>(p.fam<=3)===(camp==='avants'));return g_.length?g_.reduce((n,p)=>n+(p.physicalLoad?.fatigue||0),0)/g_.length:0;};
  return {people:s?.staffCareer?.people||[],club:s?.club,season:s?.season,fatigue:{avants:fatigue('avants'),arrieres:fatigue('arrieres')}};
 }
 function chargesAdjoint(lundi){
  const s=state(),w=s&&semaine(s);
  if(!w||w.lundi!==lundi||s.live||s.trained||s.phase==='ended')return false;
  const d=g.staffTrainingDecision({...s,manager:{...s.manager,delegation:{...s.manager?.delegation,training:true}}},s.training);
  s.training=d.mode;g.appliquerAvisKine();
  return true;
 }
 function validate(){return true;}
 function execute(){throw Error('Programme de la semaine : aucune commande.');}
 // Effets des séances du programme jour par jour (calendar-planning.cjs weekEffects, posés par le worker dans
 // `nativeProgrammeEffets` à chaque projection) sur la semaine simulée du club du manager : fatigue et condition après la
 // séance collective, progression des avants / arrières (part d'XP de la séance), organisation collective du match.
 // Depuis le 23/11/2026 (idée FM27 n° 25) : risque de blessure (points de risque −4…+4) et moral (−2…+2).
 //  - risque : le tirage de blessure de la séance intensive (dist/game.js trainWeek, 1,8 % × fragilité) est multiplié par
 //    1 + 0,1 × risque (0,6 à 1,4) ; une semaine plus risquée que la moyenne ajoute en plus un petit tirage aux joueurs en
 //    charge normale : 0,1 % × risque × fragilité par joueur (au plus 0,4 %, ≈ 0,1 blessure par semaine à 30 joueurs),
 //    pendant la séance (journal des blessures v39 compris) ;
 //  - moral : le moral du groupe (S.morale, 25-98) bouge de la valeur après la séance collective.
 // Écart à la semaine standard : une semaine standard laisse la simulation exactement comme avant. Sans programme
 // de la semaine (autre saison, autre semaine, calendrier simulé), rien ne change.
 const g=globalThis;let installed=false;
 function effets(s){
  const e=g.nativeProgrammeEffets;
  if(!s||!e||g.nativeProgrammeDesactive===true||e.season!==s.season||e.round!==s.round||!e.effects)return null;
  return e.effects;
 }
 const borne=(v,a,b)=>Math.max(a,Math.min(b,v));
 const PENTE_RISQUE=.1,RISQUE_NORMAL=.001;
 function installHooks(){
  if(installed||typeof g.trainWeek!=='function')return true;installed=true;
  const train=g.trainWeek;
  g.trainWeek=function(){
   const s=state(),e=effets(s),avant=s?.trained;
   if(!e||avant||!s.clubs?.[s.club])return train.apply(this,arguments);
   const joueurs=s.clubs[s.club].players.filter(p=>!p.injury),ids=new Set(joueurs.map(p=>p.id));
   const dev=g.developmentTraining,fragilite=g.facteurFragilite;
   // Semaine à deux lignes (calendrier posé par camp, e.camps) : fatigue, condition et risque propres à chaque camp.
   const duCamp=p=>e.camps?e.camps[p.fam<=3?'avants':'arrieres']:e;
   const risqueDe=p=>Number.isFinite(duCamp(p).blessure)?borne(duCamp(p).blessure,-4,4):0;
   const risques=e.camps?joueurs.map(risqueDe):[Number.isFinite(e.blessure)?borne(e.blessure,-4,4):0];
   const facteurFrag=p=>typeof fragilite==='function'?fragilite(p):1;
   // Carrières à vrais choix (choix-formation.cjs) : le contenu pèse plus sur la progression ; semaine sans séance : neutre.
   const choix=g.CDChoixFormation?.actif(s)&&!(g.nativeProgrammeEffets.seances?.length===0&&!e.camps)?g.CDChoixFormation:null;
   // Diplôme du manager et semaine de cours (diplomes-manager.cjs) : quelques points de progression ; 0 sans S.diplomesManager.
   const diplome=s.diplomesManager&&typeof nativeSystems!=='undefined'?nativeSystems.domain('diplomesManager').progression(s,g.nativeProgrammeEffets.weekStart):0;
   if(typeof dev==='function'&&(e.avants||e.arrieres||choix||diplome||risques.some(r=>r>0))){
    g.developmentTraining=function(p,mode,ci){
     if(ci!==s.club||!ids.has(p?.id))return dev.apply(this,arguments);
     let ret;
     const risque=risqueDe(p);
     if(e.avants||e.arrieres||choix||diplome){
      const part=p.fam<=3?e.avants:e.arrieres,facteur=1+((choix?choix.progression(s,part):part)+diplome)/100,grow=g.growPlayer;
      g.growPlayer=function(q,xp,...reste){return grow.call(this,q,q===p&&Number.isFinite(xp)?xp*facteur:xp,...reste);};
      try{ret=dev.apply(this,arguments);}finally{g.growPlayer=grow;}
     }else ret=dev.apply(this,arguments);
     // Semaine plus risquée que la moyenne : petit tirage pour les joueurs en charge normale (l'intensive a le sien).
     if(risque>0&&mode==='normal'&&!p.injury&&Math.random()<RISQUE_NORMAL*risque*facteurFrag(p)){
      p.injury=typeof g.rand==='function'?g.rand(1,2):1;
      if(typeof g.news==='function')g.news(`${p.name} s’est blessé à l’entraînement : indisponible ${p.injury} semaine(s).`);
     }
     return ret;
    };
   }
   // Tirage de la séance intensive (facteurFragilite lu par trainWeek) des joueurs du club : × (1 + 0,1 × risque).
   if(risques.some(Boolean)&&typeof fragilite==='function'){
    g.facteurFragilite=function(p){const f=fragilite.apply(this,arguments);return ids.has(p?.id)?f*(1+PENTE_RISQUE*risqueDe(p)):f;};
   }
   let ret;
   try{ret=train.apply(this,arguments);}finally{g.developmentTraining=dev;g.facteurFragilite=fragilite;}
   // Pré-saison : un international qui rentre de tournée a un programme allégé (programme-presaison.cjs).
   const ps=g.nativeProgrammeEffets.preparation&&g.CDPreSaison?.actif(s)?g.CDPreSaison:null,ctx=ps?.contexte(s,s.club);
   const retour=ctx?p=>ps.partRetour(s,p,Math.floor(Date.parse(g.nativeProgrammeEffets.weekStart+'T00:00:00Z')/DAY),ctx):null;
   if(s.trained&&(e.camps||e.fatigue||e.condition))for(const p of joueurs){
    const {fatigue,condition}=duCamp(p);
    if(p.injury||(!fatigue&&!condition))continue;
    const charge=typeof g.ensurePhysicalLoad==='function'?g.ensurePhysicalLoad(p):null,part=retour?retour(p):1;
    if(charge&&fatigue)charge.fatigue=borne(charge.fatigue+Math.round(fatigue*part),0,100);
    if(condition)p.condition=borne(p.condition+Math.round(condition*part),20,100);
   }
   if(s.trained&&Number.isFinite(e.moral)&&e.moral)s.morale=borne((Number.isFinite(s.morale)?s.morale:70)+borne(e.moral,-2,2),25,98);
   return ret;
  };
  // Organisation collective (vidéo, mise en place) : puissance de la préparation collective du club au match.
  if(typeof g.collectiveStrength==='function'){
   const force=g.collectiveStrength;
   g.collectiveStrength=function(l,side){
    const v=force.apply(this,arguments),s=state(),e=effets(s);
    if(!e||!e.cohesion||!Number.isFinite(v)||l?.pair?.[side]!==s.club)return v;
    return Math.round(borne(v*(1+e.cohesion/100),.55,1)*100)/100;
   };
  }
  return true;
 }
 // Condition que le programme ajoute (ou retire) après la séance, pour ce joueur (recuperation-semaine.cjs).
 const conditionDuProgramme=(s,p)=>{const e=effets(s),c=e&&(e.camps?e.camps[p.fam<=3?'avants':'arrieres']:e)?.condition;return Number.isFinite(c)?Math.round(c):0;};
 return {project,validate,execute,installHooks,programme,conditionDuProgramme,releveAdjoint,chargesAdjoint};
}
module.exports={files,commands,factory};
