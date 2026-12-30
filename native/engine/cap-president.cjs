'use strict';
// Cap du président sur trois saisons (décrochage n° 10, 30/12/2026) : où il veut voir le club, et où l'on en est.
// AFFICHAGE SEUL : lecture pure de la carrière, rien n'est écrit ni tiré ; ni la confiance ni les renvois n'en dépendent.
// Textes et étiquettes : cap-president.json.
//
// Le cap est RECALCULÉ depuis les saisons du mandat (aucun état gardé, donc identique après rechargement) :
//  - il part de l'objectif annuel du président (club-strategy.cjs) et vise l'échelon au-dessus ;
//  - il tient trois saisons, et ne change qu'à une montée, une descente, une fois tenu, échu, ou si l'objectif annuel
//    devient plus exigeant que lui (« revu ») ;
//  - promu : durer dans la division ; relégué : remonter (championnats où la montée existe).
// Sources : S.nativeBoardReports (objectifs des saisons passées, 15 gardées), S.nativeBoardCalendar (saison en cours),
// S.worldMode.yearbook et annualResults (classements finaux), S.renvoi.depuis ou S.managerMobility.history (arrivée).
// Projection : clubLife.capPresident = {niveau, rang (place à atteindre), annee, fin (saison), debut, raison, nouveau, restantes,
//  court, phrase, division:id|null, auteur, dernier:{rang,saison}|null, rangActuel|null, tenu (saison finie seulement)} | null.
const files=Object.freeze([]),commands=Object.freeze([]);
const prelude='const nativeCapReglages='+JSON.stringify(require('./cap-president.json'))+';';
function factory(){
 const R=()=>nativeCapReglages;
 const arr=x=>Array.isArray(x)?x:[],obj=x=>!!x&&typeof x==='object'&&!Array.isArray(x);
 const hash=t=>{let h=2166136261;for(const c of String(t)){h^=c.charCodeAt(0);h=Math.imul(h,16777619);}return h>>>0;};
 // Championnat au-dessus, quand la montée existe dans le jeu.
 const DESSUS={accession:'elite',nationale:'accession','jlo-d2':'jlo-d1'},ETAGE={nationale:2,accession:1,elite:0,'jlo-d2':1,'jlo-d1':0};
 const zones=lid=>(typeof CDWorldStandingsZones==='undefined'?[]:CDWorldStandingsZones.competitions?.[lid]?.zones||[]);
 const nomLigue=(s,lid)=>CDWorldCareer.edition(s).registry.leagues.find(l=>l.id===lid)?.name||'';
 // Saisons finies : championnat, place finale et titre du club.
 function passees(s,club){
  const w=s.worldMode,out=new Map();
  for(const y of [...arr(w.annualResults),...arr(w.yearbook)])for(const [lid,t] of Object.entries(y.standings||{})){
   const i=arr(t).indexOf(club);
   if(i>=0){out.set(y.season,{lid,rang:i+1,n:t.length,champion:y.champions?.[lid]===club});break;}
  }
  return out;
 }
 const vise=l=>arr(l).find(o=>o?.type==='rank'&&/^(pres|defi):/.test(String(o.id??'')))?.target??null;
 function arrivee(s){
  const r=s.renvoi;if(obj(r)&&r.club===s.club&&obj(r.depuis))return r.depuis.saison;
  const h=arr(s.managerMobility?.history).at(-1);
  return h&&h.toClub===s.club?h.arrivalSeason:1;
 }
 // Échelon visé, à partir de l'objectif annuel `t` dans un championnat de `n` clubs.
 function echelon(lid,t,n,raison){
  const z=zones(lid),haut=Math.max(0,...z.filter(x=>['bye','playoff'].includes(x.kind)).map(x=>x.to))||Math.max(2,Math.round(n*.4));
  const bas=Math.min(n+1,...z.filter(x=>String(x.kind).startsWith('relegation')).map(x=>x.from));
  if(raison==='montee'&&bas<=n&&t>Math.floor(n/2)+2)return {niveau:'maintien',rang:bas-1};
  if(DESSUS[lid]&&(raison==='descente'||t<=haut+1))return {niveau:raison==='descente'?'remontee':'montee',rang:1,vers:DESSUS[lid]};
  const rangs=[['moitie',Math.floor(n/2)],['haut',haut],['podium',3],['titre',1]].filter(([k,r],i,l)=>k==='titre'||r>(l[i+1]?.[1]??0));
  const marge=t>haut+1?2:1;
  const [niveau,rang]=rangs.find(([,r])=>r<=t-marge)||['titre',1];
  return {niveau,rang};
 }
 const atteint=(cap,f)=>cap.niveau==='titre'?f.champion:cap.niveau==='montee'||cap.niveau==='remontee'?false:f.champion||f.rang<=cap.rang;
 function calculer(s){
  if(!s||typeof CDWorldCareer==='undefined'||!CDWorldCareer.active(s)||!s.worldMode||s.national?.role?.club===false)return null;
  const lid=CDWorldCareer.leagueId(s),n=arr(s.worldMode.leagues?.[lid]?.members).length;
  if(lid==='guest'||n<4)return null;
  const fin=passees(s,s.club),duree=R().duree,debut=Math.min(arrivee(s),s.season);
  const objectifs=new Map(arr(s.nativeBoardReports).filter(r=>r.clubId===s.club).map(r=>[r.season,vise(r.objectives)]));
  objectifs.set(s.season,s.nativeBoardCalendar?.season===s.season?vise(s.nativeBoardCalendar.objectives):null);
  // Objectifs trop anciens pour être gardés : départ au premier multiple de trois ans connu depuis l'arrivée.
  const connus=[...objectifs].filter(([k,t])=>k>=debut&&t!==null).map(([k])=>k);
  let premier=debut;if(connus.length&&s.season-debut>=15)while(premier<Math.min(...connus))premier+=duree;
  let cap=null;
  for(let a=Math.min(premier,s.season);a<=s.season;a++){
   const ici=a===s.season?{lid,n}:fin.get(a);if(!ici)continue;
   const avant=fin.get(a-1),t=objectifs.get(a)??avant?.rang??null;
   let raison=null;
   if(!cap)raison='arrivee';
   else if(cap.lid!==ici.lid)raison=(ETAGE[ici.lid]??0)<(ETAGE[cap.lid]??0)?'montee':'descente';
   else if(avant&&atteint(cap,avant))raison='tenu';
   else if(a>cap.fin)raison='echeance';
   else if(t!==null&&t<cap.rang)raison='revu';
   if(!raison)continue;
   if(t===null){cap=null;continue;}
   cap={...echelon(ici.lid,t,ici.n,raison),lid:ici.lid,n:ici.n,debut:a,fin:a+duree-1,raison};
  }
  return cap?{cap,fin}:null;
 }
 // Moment du cap : une annonce l'année où il est posé, sinon un rappel qui dépend du chemin fait.
 function moment(cap,s,fin){
  if(cap.debut===s.season)return cap.raison;
  if(cap.fin===s.season)return 'derniere';
  const x=fin.get(s.season-1),y=fin.get(s.season-2),memes=x&&y&&x.lid===cap.lid&&y.lid===cap.lid;
  if(!x)return 'cours';
  if(x.rang-cap.rang<=2)return 'proche';
  if(memes&&y.rang-x.rang>=2)return 'progres';
  if(memes&&x.rang-y.rang>=2)return 'recul';
  return 'cours';
 }
 function project(){
  const s=typeof S==='undefined'?null:S,c=calculer(s);if(!c)return null;
  const {cap,fin}=c,T=R(),N=T.niveaux[cap.niveau],x=fin.get(s.season-1),clef=s.club+':'+arrivee(s);
  // Une tournure par saison, à la suite : la même ne revient qu'une fois les autres passées.
  const tour=(l,sel)=>l[(hash(clef+':'+sel)+s.season)%l.length];
  const annee=(s.worldMode.startYear??2026)+cap.fin,division=nomLigue(s,cap.vers??cap.lid),place=x?(x.rang===1?'Premiers':x.rang+'es'):'';
  const mettre=t=>t.replaceAll('{but}',tour(N.but,'but')).replaceAll('{annee}',String(annee)).replaceAll('{place}',place).replaceAll('{division}',division).replaceAll('{n}',String(cap.rang)).replaceAll('de aller','d’aller').replaceAll('de être','d’être').replaceAll('de installer','d’installer');
  const quand=moment(cap,s,fin),liste=T.phrases[quand].filter(p=>place||!p.includes('{place}'));
  const table=CDWorldCareer.rows(s,cap.lid),i=table.findIndex(r=>r.clubId===s.club),rang=i>=0&&table[i].played>0?i+1:null;
  let tenu=null;
  if(s.phase==='ended'&&!s.live){
   const l=s.worldMode.leagues[cap.lid],w=s.worldMode;
   tenu=cap.vers?arr(w.nationale?.movement?.[cap.vers]||w.movement?.[cap.vers]||w.japan?.movement?.[cap.vers]).includes(s.club):atteint(cap,{rang:i+1,champion:l?.champion===s.club});
  }
  return {niveau:cap.niveau,rang:cap.rang,annee,fin:cap.fin,debut:cap.debut,raison:cap.raison,nouveau:cap.debut===s.season,restantes:cap.fin-s.season+1,
   court:mettre(tour(N.court,'court')),phrase:mettre(tour(liste,quand)),moment:quand,division:cap.vers??cap.lid,auteur:s.clubDirections?.clubs?.[s.club]?.president?.name??null,
   dernier:x?{rang:x.rang,saison:s.season-1}:null,rangActuel:rang,tenu};
 }
 // Place visée à une saison donnée (plan sur cinq ans du projet sportif, club-strategy.cjs).
 function cible(){const c=calculer(typeof S==='undefined'?null:S);return c?{rang:c.cap.rang,fin:c.cap.fin}:null;}
 return {project,cible,validate(){return true;},execute(){throw Error('Aucune commande du cap du président.');},installHooks(){return true;}};
}
module.exports={files,commands,factory,prelude};
