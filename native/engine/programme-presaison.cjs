'use strict';
// Programme de pré-saison (décision de Léo du 25/12/2026) : du jour de reprise du club à la 1re journée, chaque semaine a
// ses séances. Le staff propose tout (phases et semaines types de programme-presaison.json), le programme s'applique seul ;
// le manager le retouche sur l'écran Entraînement comme une semaine de saison (calendar-planning.cjs).
//  - `fabriquePlan` : calcul pur (phases, séances, effets), le même dans le worker et dans la VM ;
//  - `factory` : domaine de la VM (CDPreSaison). Avant l'ouverture du calendrier, il simule les semaines vécues de TOUS les
//    clubs (condition, charge, progression, blessures, amicaux des clubs gérés) ; après l'ouverture, il ajoute aux clubs
//    encore en préparation les effets que le programme donne au club du manager (programme-semaine.cjs).
// Référence Football Manager : l'adjoint propose le physique d'abord, le jeu ensuite, les amicaux, une dernière semaine légère.
// Actif avec `S.preSaison===1`, posé à la création d'une carrière ou à « Nouvelle saison » (marque de journal `preSaison`) :
// une ligne d'avant se rejoue comme avant. Aucun Math.random avant l'ouverture. Détail : docs/pre-saison-programme-20261225.md.
const fs=require('node:fs'),path=require('node:path');
const effetsSeances=require('./effets-seances.cjs');
const REGLES=require('./programme-presaison.json');
const files=Object.freeze([]),commands=Object.freeze([]);
function fabriquePlan(R,E){
 const DAY=86400000,dayOf=iso=>Math.floor(Date.parse(iso+'T00:00:00Z')/DAY),iso=d=>new Date(d*DAY).toISOString().slice(0,10);
 const monday=d=>d-((new Date(d*DAY).getUTCDay()+6)%7),ORDRE=Object.keys(R.phases);
 // `ctx` : {rep, fm, amicaux:[…], stage:{date, id}|null} en dates ISO ; rep = jour de reprise, fm = lundi de la 1re journée.
 // Semaines de la reprise (lundi compris) au dimanche avant celle de la 1re journée, avec leur phase.
 function semaines(ctx){
  const debut=monday(dayOf(ctx.rep)),n=(dayOf(ctx.fm)-debut)/7;
  if(!Number.isInteger(n)||n<1||n>30)return [];
  const joue=i=>ctx.amicaux.some(d=>monday(dayOf(d))===debut+7*i),fetes=i=>{
   const l=debut+7*i,annee=iso(l).slice(0,4);
   return [annee+'-12-25',annee+'-01-01',(Number(annee)+1)+'-01-01'].some(d=>dayOf(d)>=l&&dayOf(d)<=l+6);
  };
  const out=new Array(n).fill(null);
  if(n>=R.treve.semainesMin)for(let i=1;i<n-1;i++)if(fetes(i)&&!joue(i)&&(n-i)*7>R.treve.avant1reJournee)out[i]='treve';
  out[n-1]=n>1?'fraicheur':'remise';
  // Bloc d'amicaux : de la semaine du dernier amical qui précède la semaine de fraîcheur jusqu'à elle.
  let dernier=-1;for(let i=0;i<n-1;i++)if(joue(i))dernier=i;
  if(dernier>=2)for(let i=Math.max(dernier,n-1-Math.max(1,Math.round(n/3)));i<n-1;i++)out[i]??='amicaux';
  const libres=out.map((x,i)=>x===null?i:-1).filter(i=>i>=0);
  const phases=libres.map((x,i)=>R.attribution[i%R.attribution.length]).sort((a,b)=>ORDRE.indexOf(a)-ORDRE.indexOf(b));
  libres.forEach((i,k)=>{out[i]=phases[k];});
  return out.map((phase,i)=>({lundi:iso(debut+7*i),phase}));
 }
 // Séances proposées par le staff pour la semaine du lundi donné : [{date, kind, label, forwards?, backs?}].
 function seances(ctx,lundi){
  const s=semaines(ctx).find(x=>x.lundi===lundi);if(!s)return [];
  const l=dayOf(lundi),rep=dayOf(ctx.rep),enStage=ctx.stage&&monday(dayOf(ctx.stage.date))===l&&s.phase!=='fraicheur';
  const type=enStage&&R.stage[ctx.stage.id]||s.phase,jours=Array.from({length:7},()=>[]);
  // Reprise en milieu de semaine : le programme de la première semaine commence ce jour-là (tests physiques d'abord).
  const decale=rep>l&&rep<=l+4?rep-l:0;
  for(const [j,kind,label,forwards,backs] of R.semaines[type])if(j+decale<=4||!decale)jours[j+decale].push({kind,label,...(forwards?{forwards,backs}:{})});
  const courts=liste=>liste.map(([kind,label])=>({kind,label})),A=R.amical;
  for(const a of ctx.amicaux){
   const j=dayOf(a)-l;
   if(j-1>=0&&j-1<7)jours[j-1]=courts(A.veille);
   for(let k=1;k<=A.lendemains;k++)if(j+k>=0&&j+k<7)jours[j+k]=k===A.lendemains?courts(A.apres):[];
  }
  for(const a of ctx.amicaux){const j=dayOf(a)-l;if(j>=0&&j<7)jours[j]=courts(A.jour);}
  return jours.flatMap((liste,j)=>l+j<rep?[]:liste.map(x=>({date:iso(l+j),...x})));
 }
 const compter=liste=>{const n=Object.fromEntries(Object.keys(E.EFFETS).map(k=>[k,0]));for(const x of liste)if(Object.hasOwn(n,x.kind))n[x.kind]++;return n;};
 const effets=(liste,repetition=null)=>E.effectsOf(compter(liste),liste.length>0,repetition,R.bareme);
 // Travail fait : séances comptées pour le physique et pour le jeu (séance d'un seul camp : la moitié).
 function travail(liste){
  const somme=t=>liste.reduce((n,x)=>n+(t[x.kind]||0)*(x.camp==='avants'||x.camp==='arrieres'?.5:1),0);
  return {physique:somme(R.travail.physique),jeu:somme(R.travail.jeu)};
 }
 // Écart cumulé avec le programme du staff ({physique, jeu} en séances) → leviers existants de la reprise.
 function ecart(t){
  const T=R.travail,hors=v=>Math.sign(v)*Math.max(0,Math.abs(v)-T.tolerance),p=hors(t.physique),j=hors(t.jeu),M=T.manque,P=T.surplus,min=Math.min;
  return {gap:p<0?min(M.gapMax,-p*M.gap):-min(P.gapMax,p*P.gap),risk:p<0?min(M.riskMax,-p*M.risk):min(P.riskMax,p*P.risk),
   fatigue:p>0?min(P.fatigueMax,p*P.fatigue):0,auto:j<0?-min(M.autoMax,-j*M.auto):min(P.autoMax,j*P.auto)};
 }
 return Object.freeze({REGLES:R,semaines,seances,effets,travail,ecart});
}
const plan=fabriquePlan(REGLES,effetsSeances);
const prelude=()=>`globalThis.CDPreSaisonPlan=(${fabriquePlan.toString()})(${fs.readFileSync(path.join(__dirname,'programme-presaison.json'),'utf8')},(${effetsSeances.fabrique.toString()})());`;

function factory(){
 const g=globalThis,DAY=86400000,SAISON=46,Plan=()=>g.CDPreSaisonPlan;
 const state=()=>typeof S==='undefined'?null:S;
 const dayOf=iso=>Math.floor(Date.parse(iso+'T00:00:00Z')/DAY),iso=d=>new Date(d*DAY).toISOString().slice(0,10);
 const monday=d=>d-((new Date(d*DAY).getUTCDay()+6)%7),borne=(v,a,b)=>Math.max(a,Math.min(b,v));
 const unit=t=>{let h=2166136261;for(const c of t)h=Math.imul(h^c.charCodeAt(0),16777619);h^=h>>>15;return (h>>>0)/4294967296;};
 const actif=s=>!!s&&s.preSaison===1&&!!s.reprise&&typeof CDReprise!=='undefined'&&typeof CDWorldCareer!=='undefined'&&CDWorldCareer.active(s);
 const contexte=(s,id)=>actif(s)?CDReprise.contextePreSaison(s,id):null;
 const repetition=s=>g.CDChoixFormation?.actif(s)?g.CDChoixFormation.REGLES.entrainement.repetition:null;
 const enPreparation=(ctx,l)=>!!ctx&&l+6>=dayOf(ctx.rep)&&l<dayOf(ctx.fm);
 // Semaines d'entraînement ajoutées avant l'ouverture : la progression de la saison est répartie sur elles aussi, le total
 // annuel d'un joueur ne bouge pas (46 semaines de travail, étalées sur 46 + n) ; `semainesAmicaux` y compte les minutes
 // d'amical que les clubs gérés gagnent désormais comme le manager.
 let memo={cle:'',n:new Map()};
 function semainesEte(s,id){
  const cle=s.season+':'+s.club+':'+s.reprise.choice;if(memo.cle!==cle||memo.s!==s)memo={s,cle,n:new Map()};
  if(memo.n.has(id))return memo.n.get(id);
  const ctx=contexte(s,id),n=ctx?Math.max(0,Math.round((CDReprise.ouverture(s)-monday(dayOf(ctx.rep)))/7)):0;
  memo.n.set(id,n);return n;
 }
 // Programme composé par le manager pour ce lundi (worker, nativeProgrammeEffets.preSaison) ; null : celui du staff.
 function compose(s,lundi){
  const e=g.nativeProgrammeEffets;
  if(!e||g.nativeProgrammeDesactive===true||e.season!==s.season||e.round!==s.round)return null;
  if(e.preSaison?.[lundi])return e.preSaison[lundi];
  return e.weekStart===lundi&&Array.isArray(e.seances)?e:null;
 }
 function programme(s,id,l,ctx){
  if(!enPreparation(ctx,l))return null;
  const staff=Plan().seances(ctx,iso(l)),pose=id===s.club?compose(s,iso(l)):null;
  return {staff,seances:pose?pose.seances:staff,effets:pose?pose.effects:Plan().effets(staff,repetition(s))};
 }
 const duCamp=(e,p)=>e.camps?e.camps[p.fam<=3?'avants':'arrieres']:e;
 const progression=(s,e,p)=>{const v=(p.fam<=3?e.avants:e.arrieres)||0;return 1+(g.CDChoixFormation?.actif(s)?g.CDChoixFormation.progression(s,v):v)/100;};
 // Retour de sélection : programme allégé pendant les premiers jours.
 const partRetour=(s,p,l,ctx)=>{const t=CDReprise.tourists(s).get(p.id),R=Plan().REGLES.retour;return t&&ctx&&t.back>dayOf(ctx.rep)&&l-t.back<R.jours?R.part:1;};
 const frag=p=>typeof facteurFragilite==='function'?facteurFragilite(p):1;
 function blesser(s,id,p,l,max){
  p.injury=1+Math.floor(unit('presaison-duree:'+s.season+':'+l+':'+p.id)*max);
  if(id!==s.club)return;
  p.injuryOrigin={type:'entrainement',season:s.season??null,round:s.round??null};
  if(typeof news==='function')news(`${p.name} s’est blessé à l’entraînement : indisponible ${p.injury} semaine(s).`);
 }
 // Fatigue, condition et petit risque du programme, après la séance (mêmes règles que programme-semaine.cjs).
 function appliquer(s,id,p,e,l,part){
  if(p.injury)return;
  const {fatigue=0,condition=0,blessure=0}=duCamp(e,p);
  if(blessure>0&&unit('presaison-blessure:'+s.season+':'+l+':'+p.id)<.001*blessure*frag(p)*part){blesser(s,id,p,l,2);return;}
  const charge=typeof ensurePhysicalLoad==='function'?ensurePhysicalLoad(p):null;
  if(charge)charge.fatigue=borne(charge.fatigue+Math.round(fatigue*part),0,100);
  p.condition=borne(p.condition+Math.round(condition*part),20,100);
 }
 function noter(s,prog){
  const T=Plan().travail,a=T(prog.seances),b=T(prog.staff),R=Plan().REGLES.rythme;
  const rythme=s.manager?.delegation?.training?1:R[s.training]??1,t=s.reprise.travail?.season===s.season?s.reprise.travail:{season:s.season,physique:0,jeu:0};
  const plus=(x,y,z)=>Math.round(borne(x+y*rythme-z,-60,60)*100)/100;
  const suite={season:s.season,physique:plus(t.physique,a.physique,b.physique),jeu:plus(t.jeu,a.jeu,b.jeu)};
  if(suite.physique||suite.jeu)s.reprise.travail=suite;else delete s.reprise.travail;
 }
 // Écart dû au programme du manager, ajouté à ceux du stage et des amicaux (reprise.cjs, mods).
 const ecart=st=>st?.travail&&st.travail.season===st.season&&g.CDPreSaisonPlan?Plan().ecart(st.travail):null;
 // Amical d'un club géré : fatigue, minutes et blessures d'un match simulé, comme ceux du club du manager.
 function amicalGere(s,c,date,tour){
  if(typeof CDEffetsSimules==='undefined')return;
  const jour=dayOf(date),dispo=c.players.filter(p=>!p.injury&&!(tour.get(p.id)?.back>jour)).sort((a,b)=>b.rating-a.rating||(a.id<b.id?-1:1)).slice(0,30);
  const joueurs=dispo.map((p,i)=>({p,minutes:i<15?50:30}));
  CDEffetsSimules.appliquer(s,{cle:'amical-gere|'+s.season+'|'+date+'|'+c.id,clubId:c.id,rencontre:{id:'amical-gere-'+c.id+'-'+date,date,competitionId:'amical',homeId:c.id,awayId:c.id},joueurs});
  for(const {p,minutes} of joueurs){ensureDevelopment(p);growPlayer(p,minutes/80*.12*.55*ageGrowth(p),true);}
 }
 function soigner(s,p,fin){
  const commotion=typeof nativeSystems!=='undefined'?nativeSystems.domain('clubSupport')?.commotion:null;
  if(p.commotion?.protocole&&commotion)commotion.syncPlayer(p,iso(fin));else p.injury-=1;
 }
 const seance=(s,p,mode)=>{if(s.physicalLoadVersion===1)applyPhysicalTraining(p,mode);else p.condition=Math.min(100,(Number(p.condition)||80)+20);};
 // Une semaine avant l'ouverture du calendrier, pour tous les clubs, suivi médical du club du manager compris.
 let facteurs=null;
 function semaine(s,l){
  const medical=typeof nativeSystems!=='undefined'?nativeSystems.domain('clubSupport'):null;
  if(typeof medical?.semaineMedicale==='function')medical.semaineMedicale(s,()=>travailler(s,l));else travailler(s,l);
  // Soins des renforts du staff, comme après une séance de la saison.
  nativeSystems.domain('staffServices')?.soigner?.(s);
 }
 function travailler(s,l){
  const tour=CDReprise.tourists(s);
  for(const c of s.clubs){
   const ctx=contexte(s,c.id),prog=programme(s,c.id,l,ctx);
   if(prog&&c.id!==s.club)for(const d of ctx.amicaux)if(dayOf(d)>=l&&dayOf(d)<=l+6)amicalGere(s,c,d,tour);
   for(const p of c.players){
    ensureDevelopment(p);
    if(p.injury>0){seance(s,p,'repos');soigner(s,p,l+7);continue;}
    if(!prog||tour.get(p.id)?.back>l){seance(s,p,'repos');continue;}
    const mode=prog.seances.length?physicalModeFor(p,c.id):'repos',part=partRetour(s,p,l,ctx);
    seance(s,p,mode);
    facteurs=new Map([[c.id,progression(s,prog.effets,p)]]);
    try{developmentTraining(p,mode,c.id);}finally{facteurs=null;}
    if(mode==='intense'&&unit('presaison-intensif:'+s.season+':'+l+':'+p.id)<.018*frag(p)*(1+.1*borne(duCamp(prog.effets,p).blessure||0,-4,4)))blesser(s,c.id,p,l,3);
    if(mode!=='repos')appliquer(s,c.id,p,prog.effets,l,part);
   }
   if(prog&&c.id===s.club){
    noter(s,prog);
    if(prog.effets.moral)s.morale=borne((Number.isFinite(s.morale)?s.morale:70)+borne(prog.effets.moral,-2,2),25,98);
   }
  }
  CDReprise.soignerJeunes(s,l+7);
 }
 // Semaines closes entre deux jours de l'avant-saison (`de` exclu, `a` compris), amicaux de la semaine d'abord.
 function vivre(s,de,a){
  if(!actif(s))return;
  for(let l=monday(de);l+7<=a;l+=7){
   if(l+7<=de)continue;
   if(s.preseason)s.preseason.today=iso(Math.max(de,l+6));
   CDReprise.passerAmicaux(s);
   if(s.trained)s.trained=false;else semaine(s,l);
  }
 }
 // Début d'un été vécu : semaines des clubs qui ont repris avant le nôtre. Une blessure de la saison passée est comptée à
 // l'ouverture du calendrier (world-career.cjs, advance) : les semaines de l'été lui sont rendues, puis soignées une à une.
 function ouvrirEte(s,premier,jour){
  if(!actif(s))return;
  const debut=monday(premier),n=Math.max(0,Math.round((CDReprise.ouverture(s)-debut)/7));
  for(const c of s.clubs)for(const p of c.players)if(p.injury>0&&!p.commotion?.protocole)p.injury+=n;
  const garde=s.preseason?{...s.preseason}:null;
  for(let l=debut;l+7<=jour;l+=7)semaine(s,l);
  if(garde)s.preseason=garde;
 }
 // « Effectuer la séance » pendant l'été vécu : la semaine en cours se joue tout de suite, une seule fois.
 function seanceEte(s,mode){
  if(!actif(s)||!s.preseason)throw Error('Entraînement indisponible.');
  if(s.trained)return false;
  s.training=mode;semaine(s,monday(dayOf(s.preseason.today)));s.trained=true;return true;
 }
 let installed=false;
 function installHooks(){
  if(installed||typeof g.trainWeek!=='function')return true;installed=true;
  const dev=g.developmentTraining;
  if(typeof dev==='function'){
   const enveloppe=function(p,mode,ci){
    const s=state();if(!Number.isInteger(ci)||!actif(s))return dev.apply(this,arguments);
    const f=SAISON/(SAISON+semainesEte(s,ci)+Plan().REGLES.semainesAmicaux)*(facteurs?.get(ci)??facteurs?.get(ci+':'+(p.fam<=3))??1);
    if(f===1)return dev.apply(this,arguments);
    const grow=g.growPlayer;
    g.growPlayer=function(q,xp,...reste){return grow.call(this,q,q===p&&Number.isFinite(xp)?xp*f:xp,...reste);};
    try{return dev.apply(this,arguments);}finally{g.growPlayer=grow;}
   };
   Object.assign(enveloppe,dev);g.developmentTraining=enveloppe;
  }
  // Après l'ouverture du calendrier : clubs encore en préparation (deux semaines en France, cinq en Angleterre, jusqu'à
  // février dans le Pacifique). Le club du manager reçoit déjà les effets de son programme (programme-semaine.cjs).
  const train=g.trainWeek;
  const suite=function(){
   const s=state();if(!actif(s)||s.trained)return train.apply(this,arguments);
   if(s.preseason)CDPreseason.open(s);
   const l=monday(dayOf(CDWorldCareer.calendarToday(s))),programmes=new Map();
   facteurs=new Map();
   for(const c of s.clubs){
    const ctx=contexte(s,c.id),prog=programme(s,c.id,l,ctx);if(!prog)continue;
    programmes.set(c.id,{ctx,prog});
    // Amical avant la séance, comme pour le club du manager : la semaine fait récupérer.
    if(c.id!==s.club)for(const d of ctx.amicaux)if(dayOf(d)>=l&&dayOf(d)<=l+6)amicalGere(s,c,d,CDReprise.tourists(s));
    if(c.id!==s.club)for(const avant of [true,false])facteurs.set(c.id+':'+avant,progression(s,prog.effets,{fam:avant?0:9}));
   }
   let ret;try{ret=train.apply(this,arguments);}finally{facteurs=null;}
   if(!s.trained)return ret;
   const tour=programmes.size?CDReprise.tourists(s):null;
   for(const [id,{ctx,prog}] of programmes){
    const c=s.clubs[id];
    if(id===s.club){noter(s,prog);continue;}
    for(const p of c.players)if(!(tour.get(p.id)?.back>l)&&physicalModeFor(p,id)!=='repos')appliquer(s,id,p,prog.effets,l,partRetour(s,p,l,ctx));
   }
   return ret;
  };
  Object.assign(suite,train);g.trainWeek=suite;
  return true;
 }
 function validate(s){
  if(s?.preSaison!==undefined&&s.preSaison!==1)throw Error('Programme de pré-saison : version inconnue.');
  return true;
 }
 function execute(){throw Error('Programme de pré-saison : aucune commande.');}
 // Contexte du calendrier (worker, calendar-planning.cjs) pour le club du manager, ou null hors de la préparation.
 function contexteManager(s){
  if(!actif(s)||s.national?.role?.club===false)return null;
  const ctx=contexte(s,s.club);
  return ctx?{...ctx,ouverture:iso(CDReprise.ouverture(s))}:null;
 }
 g.CDPreSaison=Object.freeze({actif,vivre,ouvrirEte,seanceEte,ecart,partRetour,contexte,contexteManager,semainesEte});
 return {project:()=>null,validate,execute,installHooks};
}
module.exports={files,commands,factory,fabriquePlan,plan,REGLES,get prelude(){return prelude();}};
