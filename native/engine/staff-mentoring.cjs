'use strict';
const files=Object.freeze([]),commands=Object.freeze(['staff_mentoring_enable','staff_mentor_assign','staff_mentor_remove']);
// Serialized with the closed native manifest. No new XP, RNG, fees or salary.
// Suivi des duos (écran « Mentorat des jeunes », 08/12/2026) : S.mentoratSuivi garde les faits vus à partir de maintenant,
// jamais reconstitués : par duo en cours les noms, la qualité au départ, un relevé par semaine d'entraînement (9 derniers)
// et les séances du duo ; à la fin du duo, une ligne « terminé » (motif, séances, sens de l'évolution relevée pendant le
// duo), sauf si le manager change ou libère un duo sans aucune séance. Un départ (jeune ou mentor) et les 25 ans closent
// le duo suivi à la semaine d'entraînement suivante ou au passage de saison (daté alors de la saison finie) ; un prêt ne le clôt pas. Rejeu
// (action-journal.cjs) : une ligne de journal sans la marque `mentoratSuivi` n'écrit rien (nativeAncienMentoratSuivi,
// worker.cjs). L'écran ne reçoit jamais la valeur d'une qualité : la courbe part en hauteurs relatives au départ.
function factory(){
 const POLICY='existing-training-budget-v1',ROLES=['coach','assistant','formation'],MAX_ASSIGNMENTS=6,MAX_EXPERIENCE=64;
 const MAX_TERMINES=40,MAX_POINTS=9,MAX_SEANCES=2000,MOTIFS=['libere','remplace','qualite','jeune','age','mentor','club'];
 const QUALITES=['scrum','lineout','tackle','speed','pass','kick','goal','power','stamina','mental','discipline'];
 const ancien=()=>typeof nativeAncienMentoratSuivi!=='undefined'&&nativeAncienMentoratSuivi===true;
 const copy=x=>JSON.parse(JSON.stringify(x)),object=x=>!!x&&typeof x==='object'&&!Array.isArray(x);
 const shape=(x,keys)=>object(x)&&Object.keys(x).length===keys.length&&Object.keys(x).every(k=>keys.includes(k));
 const int=(x,a,b)=>Number.isSafeInteger(x)&&x>=a&&x<=b,id=x=>typeof x==='string'&&/^[A-Za-z0-9:._-]{1,240}$/.test(x);
 const check=(x,message)=>{if(!x)throw Error('Mentorat du staff : '+message+'.');};
 const state=()=>typeof S==='undefined'?null:S,week=s=>s.worldMode?.week??s.franceMode?.week??s.round,context=s=>({season:s.season,week:week(s),club:s.club});
 const active=s=>s?.staffMentoring?.version===1,staff=s=>(s?.staffCareer?.people||[]).flat();
 const players=s=>[...(s?.clubs?.[s.club]?.players||[]),...(s?.development?.academy||[])];
 const annual=p=>typeof nativeInSeasonDevelopment==='undefined'&&(p.lnrRatingsVersion===1||p.worldRatingsVersion===1);
 const options=p=>typeof developmentFocusOptions==='function'?developmentFocusOptions(p).filter(k=>k!=='equilibre'):[];
 const eligible=p=>int(p?.age,15,24)&&!annual(p);
 const available=(s,m)=>m&&m.clubId===s.club&&m.contractEnd>=s.season&&ROLES.includes(m.role);
 const locked=s=>!s||!!s.live||!!s.trained||s.phase!=='league';
 const explicit=(s,p)=>s.youthDevelopment?.version===1&&s.youthDevelopment.rows.some(row=>row.id===p.id&&row.plan&&row.planClubId===s.club);
 function validate(s){
  if(s&&s.mentoratSuivi!==undefined)validerSuivi(s);
  if(!s||s.staffMentoring===undefined)return true;
  check(s.staffCareer?.version===1,'cycle staff requis pour ce mentorat');
  const st=s.staffMentoring;check(shape(st,['version','policy','enabledSeason','assignments','experience'])&&st.version===1&&st.policy===POLICY&&int(st.enabledSeason,1,s.season),'version invalide');
  check(Array.isArray(st.assignments)&&st.assignments.length<=MAX_ASSIGNMENTS&&Array.isArray(st.experience)&&st.experience.length<=MAX_EXPERIENCE,'capacité invalide');
  const mentors=new Set(),pupils=new Set();
  for(const a of st.assignments){check(shape(a,['staffId','playerId','focus','clubId','season','week'])&&id(a.staffId)&&id(a.playerId)&&!mentors.has(a.staffId)&&!pupils.has(a.playerId)&&typeof a.focus==='string'&&QUALITES.includes(a.focus)&&int(a.clubId,0,s.clubs.length-1)&&int(a.season,st.enabledSeason,s.season)&&int(a.week,0,100)&&(a.season<s.season||a.week<=week(s)),'affectation invalide');mentors.add(a.staffId);pupils.add(a.playerId);}
  const seen=new Set();
  for(const e of st.experience){check(shape(e,['staffId','sessions'])&&id(e.staffId)&&!seen.has(e.staffId)&&Array.isArray(e.sessions)&&e.sessions.length<=8,'expérience invalide');seen.add(e.staffId);let prev=null;
   for(const row of e.sessions){check(shape(row,['season','week','playerId','amount'])&&int(row.season,st.enabledSeason,s.season)&&int(row.week,0,100)&&(row.season<s.season||row.week<=week(s))&&id(row.playerId)&&typeof row.amount==='number'&&Number.isFinite(row.amount)&&row.amount>0&&row.amount<=1,'séance invalide');check(!prev||row.season>prev.season||row.season===prev.season&&row.week>prev.week,'séances répétées ou désordonnées');prev=row;}
  }
  check(st.assignments.every(a=>seen.has(a.staffId)),'référence pédagogique absente');return true;
 }
 function validerSuivi(s){
  const st=s.mentoratSuivi,quand=x=>int(x?.[0],1,s.season)&&int(x?.[1],0,100),mesure=v=>v===null||typeof v==='number'&&Number.isFinite(v);
  check(shape(st,['version','courbes','termines'])&&st.version===1&&Array.isArray(st.courbes)&&st.courbes.length<=MAX_ASSIGNMENTS&&Array.isArray(st.termines)&&st.termines.length<=MAX_TERMINES,'suivi des duos invalide');
  for(const c of st.courbes)check(shape(c,['staffId','staffName','playerId','playerName','focus','clubId','base','points','seances','derniere'])&&typeof c.staffName==='string'&&c.staffName.length<=240&&typeof c.playerName==='string'&&c.playerName.length<=240&&id(c.staffId)&&id(c.playerId)&&QUALITES.includes(c.focus)&&int(c.clubId,0,s.clubs.length-1)&&mesure(c.base)&&Array.isArray(c.points)&&c.points.length<=MAX_POINTS&&c.points.every(x=>Array.isArray(x)&&x.length===3&&quand(x)&&typeof x[2]==='number'&&Number.isFinite(x[2]))&&int(c.seances,0,MAX_SEANCES)&&(c.derniere===null||Array.isArray(c.derniere)&&c.derniere.length===2&&quand(c.derniere)),'courbe de duo invalide');
  for(const t of st.termines)check(shape(t,['staffId','staffName','playerId','playerName','focus','clubId','saison','semaine','seances','motif','evolution'])&&id(t.staffId)&&id(t.playerId)&&typeof t.staffName==='string'&&t.staffName.length<=240&&typeof t.playerName==='string'&&t.playerName.length<=240&&QUALITES.includes(t.focus)&&int(t.clubId,0,s.clubs.length-1)&&quand([t.saison,t.semaine])&&(t.seances===null||int(t.seances,0,MAX_SEANCES))&&MOTIFS.includes(t.motif)&&[null,-1,0,1].includes(t.evolution),'duo terminé invalide');
 }
 // Valeur réelle de la qualité travaillée (niveau général et points ciblés compris) ; null tant que le profil n'existe pas.
 const valeur=(p,k)=>p?.skills&&Number.isFinite(p.skills[k])&&Number.isFinite(p.skillBase)?p.skills[k]+p.rating-p.skillBase+(typeof focusedBonus==='function'?focusedBonus(p,k):0):null;
 const partout=(s,playerId)=>players(s).find(p=>p.id===playerId)||(s.clubs||[]).flatMap(c=>c.players||[]).find(p=>p.id===playerId)||(s.economy?.freeAgents||[]).find(p=>p.id===playerId);
 // Noms affichés : la personne si elle existe encore, sinon le nom gardé par le suivi ; jamais un identifiant.
 const nomJeune=(s,a)=>String(partout(s,a.playerId)?.name||courbe(s,a)?.playerName||'Joueur parti').slice(0,240);
 const nomMentor=(s,a)=>String(staff(s).find(m=>m.id===a.staffId)?.name||courbe(s,a)?.staffName||'Mentor parti').slice(0,240);
 const pretes=s=>[s.v78to81,...Object.values(s.nativeAcademy?.offices||{}).map(o=>o?.v78to81)].flatMap(o=>o?.loans||[]).filter(l=>l.season===s.season).concat(typeof pretsProsSortants==='function'?pretsProsSortants(s):[]).map(l=>l.id);
 const suivi=s=>s.mentoratSuivi||(s.mentoratSuivi={version:1,courbes:[],termines:[]});
 const courbe=(s,a)=>s.mentoratSuivi?.courbes.find(c=>c.staffId===a.staffId&&c.playerId===a.playerId&&c.focus===a.focus&&c.clubId===a.clubId);
 function ouvrirCourbe(s,a,base){
  const st=suivi(s);st.courbes=st.courbes.filter(c=>c.staffId!==a.staffId&&s.staffMentoring.assignments.some(x=>x.staffId===c.staffId&&x.playerId===c.playerId&&x.focus===c.focus));
  const c={staffId:a.staffId,staffName:nomMentor(s,a),playerId:a.playerId,playerName:nomJeune(s,a),focus:a.focus,clubId:a.clubId,base,points:[],seances:0,derniere:null};st.courbes.push(c);return c;
 }
 const sens=(c,p,k)=>{const fin=valeur(p,k)??c?.points.at(-1)?.[2]??null;return c&&c.base!==null&&fin!==null?Math.sign(fin-c.base):null;};
 // Pourquoi un lien ne peut plus travailler (sinon null) : sert au motif d'un duo terminé.
 function rupture(s,a){
  if(a.clubId!==s.club)return 'club';
  if(!available(s,staff(s).find(m=>m.id===a.staffId)))return 'mentor';
  const p=players(s).find(p=>p.id===a.playerId);return !p?'jeune':!eligible(p)?(p.age>24?'age':'jeune'):null;
 }
 function terminer(s,a,motif,quand){
  if(ancien())return;
  const st=suivi(s),c=courbe(s,a),staffName=nomMentor(s,a),playerName=nomJeune(s,a);
  st.courbes=st.courbes.filter(x=>x.staffId!==a.staffId);
  // Essai du manager sans aucune séance : rien à raconter. Un départ s'inscrit toujours.
  if(c&&!c.seances&&['libere','remplace','qualite'].includes(motif))return;
  // Sens relevé pendant le duo : jamais la valeur actuelle d'un joueur parti ailleurs.
  const fin=c?.points.at(-1)?.[2];
  st.termines.push({staffId:a.staffId,staffName,playerId:a.playerId,playerName,focus:a.focus,clubId:a.clubId,saison:quand?quand[0]:s.season,semaine:quand?Math.min(100,Math.max(0,quand[1]|0)):week(s),seances:c?c.seances:null,motif,evolution:c&&c.base!==null&&fin!==undefined?Math.sign(fin-c.base):null});
  st.termines=st.termines.slice(-MAX_TERMINES);
 }
 // Clôt les duos suivis que le jeu vient de rompre pour de bon (départ, 25 ans). Un duo jamais suivi reste en sommeil.
 // `quand` [saison, semaine] : au passage de saison (native-systems.cjs, après les contrats du staff), la saison finie.
 function constater(s,quand){
  if(ancien()||!active(s)||!s.mentoratSuivi?.courbes.length)return;
  const finis=[];
  for(const a of s.staffMentoring.assignments){
   if(!courbe(s,a))continue;
   const motif=rupture(s,a);
   if(!motif||motif==='club'||motif==='jeune'&&(players(s).some(p=>p.id===a.playerId)||pretes(s).includes(a.playerId)))continue;
   terminer(s,a,motif,quand);finis.push(a);
  }
  if(finis.length)s.staffMentoring.assignments=s.staffMentoring.assignments.filter(a=>!finis.includes(a));
 }
 // Relevé après une semaine d'entraînement du jeune suivi (séance encadrée comptée seulement si elle l'a été).
 function relever(s,a,p,avant,encadree){
  if(ancien())return;
  const c=courbe(s,a)||ouvrirCourbe(s,a,avant),quand=[s.season,week(s)],apres=x=>!x||x[0]<s.season||x[0]===s.season&&x[1]<week(s),v=valeur(p,a.focus);
  if(c.base===null)c.base=v;
  if(v!==null&&apres(c.points.at(-1))){c.points.push([...quand,v]);c.points=c.points.slice(-MAX_POINTS);}
  if(encadree&&apres(c.derniere)&&c.seances<MAX_SEANCES){c.seances++;c.derniere=quand;}
 }
 // Hauteurs 0 à 1 autour du départ (0,5) : la forme de l'évolution, jamais la valeur.
 function hauteurs(c){
  if(!c||c.base===null||!c.points.length)return [];
  return [c.base,...c.points.map(x=>x[2])].slice(-MAX_POINTS).map(v=>Math.round(Math.min(1,Math.max(0,.5+(v-c.base)/12))*1000)/1000);
 }
 function assignment(s,p){if(!active(s)||!eligible(p))return null;const a=s.staffMentoring.assignments.find(a=>a.playerId===p.id&&a.clubId===s.club);if(!a||!available(s,staff(s).find(m=>m.id===a.staffId))||!players(s).some(q=>q===p)||developmentFocusValue(p)!==a.focus||explicit(s,p))return null;return a;}
 function experience(s,a){return s.staffMentoring.experience.find(e=>e.staffId===a.staffId);}
 function share(s,a){const n=experience(s,a).sessions.length>=8?.5:.25,m=typeof CDAttributsStaff!=='undefined'&&CDAttributsStaff.actif(s)?staff(s).find(p=>p.id===a.staffId):null;return m?n*CDAttributsStaff.mentorat(m,s):n;}
 function execute(command,p){
  const s=state(),specific=command==='staff_mentor_assign'?['staffId','playerId','focus']:command==='staff_mentor_remove'?['staffId']:[];
  check(s&&['staff_mentoring_enable','staff_mentor_assign','staff_mentor_remove'].includes(command)&&shape(p,['context','confirmed',...specific])&&p.confirmed===true&&shape(p.context,['season','week','club']),'paramètres invalides');
  check(Object.keys(context(s)).every(k=>p.context[k]===context(s)[k]),'contexte périmé');check(!locked(s),'gestion avant la séance et hors match');validate(s);
  check(s.staffCareer?.version===1,'active les carrières du staff');
  if(command==='staff_mentoring_enable'){check(!active(s)&&s.staffMentoring===undefined,'mentorat déjà actif');s.staffMentoring={version:1,policy:POLICY,enabledSeason:s.season,assignments:[],experience:[]};}
  else{
   check(active(s),'activer le mentorat');const st=s.staffMentoring;
   if(command==='staff_mentor_remove'){const fini=id(p.staffId)&&st.assignments.find(a=>a.staffId===p.staffId&&a.clubId===s.club);check(fini,'affectation absente');terminer(s,fini,rupture(s,fini)||'libere');st.assignments=st.assignments.filter(a=>a.staffId!==p.staffId);}
   else{
    const m=staff(s).find(m=>m.id===p.staffId),q=players(s).find(q=>q.id===p.playerId);check(available(s,m),'mentor de terrain indisponible');check(eligible(q)&&options(q).includes(p.focus),'jeune ou qualité incompatible');
    const retained=st.assignments.filter(a=>a.clubId===s.club&&available(s,staff(s).find(member=>member.id===a.staffId))&&players(s).some(player=>player.id===a.playerId&&eligible(player)));
    check(!retained.some(a=>a.playerId===q.id&&a.staffId!==m.id),'ce jeune a déjà un mentor');check(retained.some(a=>a.staffId===m.id)||retained.length<MAX_ASSIGNMENTS,'six affectations maximum');
    const retainedExperience=st.experience.filter(e=>staff(s).some(member=>member.id===e.staffId&&available(s,member)));
    let e=retainedExperience.find(e=>e.staffId===m.id);check(e||retainedExperience.length<MAX_EXPERIENCE,'registre pédagogique complet');
    for(const a of st.assignments){
     if(!retained.includes(a))terminer(s,a,rupture(s,a)||'jeune');
     else if(a.staffId===m.id&&(a.playerId!==q.id||a.focus!==p.focus))terminer(s,a,a.playerId!==q.id?'remplace':'qualite');
    }
    st.assignments=retained;st.experience=retainedExperience;
    if(!e){e={staffId:m.id,sessions:[]};st.experience.push(e);}
    const specialization=ensureSpecialization(q);if(!explicit(s,q)&&specialization.focus!==p.focus){specialization.focus=p.focus;specialization.xp=0;}
    const duo={staffId:m.id,playerId:q.id,focus:p.focus,clubId:s.club,season:s.season,week:week(s)};
    // Changer de qualité ou de jeune garde la ligne du mentor à sa place.
    if(!ancien()&&st.assignments.some(a=>a.staffId===m.id))st.assignments=st.assignments.map(a=>a.staffId===m.id?duo:a);
    else{st.assignments=st.assignments.filter(a=>a.staffId!==m.id);st.assignments.push(duo);}
    if(!ancien()&&!courbe(s,duo))ouvrirCourbe(s,duo,valeur(q,p.focus));
   }
  }
  validate(s);return {staffMentoringAction:{command,growthAwarded:0,cost:0}};
 }
 const libelle=key=>typeof ATTR==='undefined'?key:ATTR[key];
 function project(){
  const s=state();if(!s)return {available:false,enabled:false,assignments:[],mentors:[],players:[]};
  const enabled=active(s),st=s.staffMentoring;
  return {available:s.staffCareer?.version===1,enabled,canEnable:s.staffCareer?.version===1&&!enabled&&!locked(s),locked:locked(s),context:context(s),maxAssignments:MAX_ASSIGNMENTS,dormantAssignments:enabled?st.assignments.filter(a=>a.clubId!==s.club||!available(s,staff(s).find(m=>m.id===a.staffId))||!players(s).some(p=>p.id===a.playerId&&eligible(p))).length:0,
   notice:'Un mentor, un jeune : 25 % de l’expérience existante ciblés, puis 50 % après huit séances observées. Le reste progresse en général. Le ciblage manuel existant reste disponible à 50 % : au début, le mentorat privilégie davantage le niveau général, sans avantage exclusif. Aucun point supplémentaire ni coût. Les plans individuels explicites gardent priorité. Une nouvelle affectation libère les liens devenus indisponibles et les références pédagogiques des mentors partis.',
   mentors:staff(s).filter(m=>available(s,m)).map(m=>({id:m.id,name:m.name,role:m.role,converted:!!m.sourcePlayerId,observedSessions:enabled?(st.experience.find(e=>e.staffId===m.id)?.sessions.length||0):0})),
   players:players(s).filter(eligible).map(p=>({id:p.id,name:p.name,pos:p.pos,age:p.age,blesse:!!p.injury,planPrioritaire:!!explicit(s,p),focus:developmentFocusValue(p),acquisEnCours:(p.dev?.specialization?.xp||0)>0,focusOptions:options(p).map(key=>({key,label:libelle(key)}))})),
   dormantAutres:enabled?st.assignments.filter(a=>a.clubId!==s.club).length:0,
   termines:enabled?(s.mentoratSuivi?.termines||[]).filter(t=>t.clubId===s.club&&t.saison>=s.season-1).reverse().map(t=>({staffId:t.staffId,staffName:staff(s).find(m=>m.id===t.staffId)?.name||t.staffName,playerId:t.playerId,playerName:partout(s,t.playerId)?.name||t.playerName,focus:t.focus,focusLabel:libelle(t.focus),saison:t.saison,seances:t.seances,motif:t.motif,evolution:t.evolution})):[],
   assignments:enabled?st.assignments.filter(a=>a.clubId===s.club).map(a=>{const p=players(s).find(p=>p.id===a.playerId),m=staff(s).find(m=>m.id===a.staffId),e=experience(s,a);const reason=!available(s,m)?'Mentor parti, contrat terminé ou rôle incompatible':!p?'Jeune sorti du club':!eligible(p)?'Âge ou progression annuelle incompatible':developmentFocusValue(p)!==a.focus?'Qualité individuelle modifiée':explicit(s,p)?'Plan individuel prioritaire':'';const c=courbe(s,a);return {...copy(a),playerName:nomJeune(s,a),staffName:nomMentor(s,a),focusLabel:libelle(a.focus),sessions:e.sessions.length,targetShare:share(s,a),active:!reason,reason,blesse:!!p?.injury,courbe:hauteurs(c),tendance:c&&c.points.length?sens(c,p,a.focus):null,observations:copy(e.sessions)};}):[]};
 }
 function installHooks(){
  // Départs et 25 ans : une seule passe par semaine d'entraînement (jamais par joueur : toute la ligue s'entraîne).
  if(typeof trainWeek==='function'&&!trainWeek.__mentoratSemaine){
   const semaine=trainWeek;
   const suite=function(){const s=state();if(s&&!s.trained&&!s.live&&s.phase==='league')constater(s);return semaine.apply(this,arguments);};
   Object.assign(suite,semaine);suite.__mentoratSemaine=true;trainWeek=suite;
  }
  if(typeof developmentTraining!=='function'||developmentTraining.__nativeMentoring)return true;
  const original=developmentTraining;
  const wrapped=function(p,mode,ci=null){
   const s=state(),suivi_=s&&!s.live&&s.phase==='league'&&active(s)?s.staffMentoring.assignments.find(a=>a.playerId===p?.id&&a.clubId===s.club):null;
   // Duo en cours (même en sommeil) dont le mentor et le jeune sont toujours là : relevé de la qualité après la semaine.
   const observe=suivi_&&!rupture(s,suivi_)&&players(s).includes(p)?suivi_:null,avant=observe?valeur(p,observe.focus):null;
   const a=s&&!s.live&&s.phase==='league'&&mode!=='repos'&&!p.injury?assignment(s,p):null;
   if(!a||typeof CDYouthDevelopment==='undefined'||!focusedGrowthAllowed(p)){const sans=original.apply(this,arguments);if(observe)relever(s,observe,p,avant,false);return sans;}
   const budget=q=>(q.dev?.xp||0)+(q.dev?.specialization?.xp||0)+(q.rating||0)+Object.values(q.dev?.specialization?.bonuses||{}).reduce((n,v)=>n+v,0)*.5;
   const prior=CDYouthDevelopment.growthShare,target=share(s,a),before=budget(p);
   CDYouthDevelopment.growthShare=function(current,q,allow){return current===s&&q===p&&allow?target:prior.apply(this,arguments);};
   let result;try{result=original.apply(this,arguments);}finally{CDYouthDevelopment.growthShare=prior;}
   const after=budget(p),amount=after-before,encadree=amount>0&&amount<=1;
   const e=experience(s,a),last=e.sessions.at(-1);
   if(encadree&&e.sessions.length<8&&(!last||last.season<s.season||last.season===s.season&&last.week<week(s)))e.sessions.push({season:s.season,week:week(s),playerId:p.id,amount});
   if(observe)relever(s,observe,p,avant,encadree);
   return result;
  };Object.assign(wrapped,original);wrapped.__nativeMentoring=true;developmentTraining=wrapped;return true;
 }
 return {validate,execute,project,installHooks,constater};
}
module.exports={files,commands,factory};
