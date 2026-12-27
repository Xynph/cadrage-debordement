'use strict';
// La condition remonte un peu chaque jour de la semaine (choix B de Léo, 27/12/2026, docs/saison-joueur-2-20261227.md).
// Avant, elle restait celle du dernier match jusqu'à la séance du matin du match : lettres, dilemmes et Composition parlaient
// toute la semaine de joueurs « vides » qui ne l'étaient plus le samedi.
//  - Chaque jour, un joueur du club du manager montre la part déjà faite du chemin entre sa condition d'après-match et celle que la
//    séance de la semaine lui donnera (mêmes calculs que la séance : blessé, plan individuel, charge, programme) : lundi une petite
//    part, la veille du match presque tout. Semaine sans match : la séance tombe le dimanche.
//  - La séance, elle, ne change pas : juste avant, chaque joueur retrouve sa condition d'après-match (`rendre`), si bien que la valeur
//    du jour du match, la charge, la progression et les blessures sont celles d'avant. Ce qui a touché la condition dans la semaine
//    (dilemme, courrier, soins) est gardé.
//  - Ce qui règle la séance (intensité « Auto », avis du kiné, préparateur) et ce qui compare notre fraîcheur à celle d'un adversaire
//    lit la condition d'après-match : conditionSemaineBase(p).
//  - Rien pour un joueur retenu en sélection (il joue avec sa vraie condition), le jour d'un amical, avant l'ouverture du
//    calendrier, ni en cadence hebdomadaire.
// Sauvegarde : S.recupSemaine = {club, joueurs:{id:[condition d'après-match, condition montrée]}}, absent hors de ces jours.
// Aucun tirage. Ligne de journal sans la marque `recupSemaine` : la condition attend la séance, comme avant.
const files=Object.freeze([]),commands=Object.freeze([]);
function factory(){
 const g=globalThis,borne=(x,a,b)=>Math.max(a,Math.min(b,x));
 const etat=()=>typeof S!=='undefined'?S:null;
 // Condition d'après-match d'un joueur, avec ce qui l'a touchée depuis.
 const retrouver=(p,[base,montree])=>p.condition===montree?base:borne(base+p.condition-montree,0,100);
 function base(p){
  const s=etat(),r=s?.recupSemaine,x=r&&r.club===s.club?r.joueurs[p?.id]:undefined;
  return x&&Number.isFinite(p.condition)?retrouver(p,x):p?.condition;
 }
 function rendre(s){
  const r=s?.recupSemaine;if(!r)return;
  for(const p of s.clubs[r.club]?.players||[]){const x=r.joueurs[p.id];if(x&&Number.isFinite(p.condition))p.condition=retrouver(p,x);}
  delete s.recupSemaine;
 }
 // Matin d'un jour ordinaire (world-career.cjs, advanceDay), après la séance éventuelle.
 function jour(s){
  rendre(s);
  const W=CDWorldCareer,day=s.worldMode?.day;
  if(g.nativeAncienRecupSemaine===true||day===undefined||s.trained||s.live||s.phase==='ended'||s.preseason||s.national?.role?.club===false)return;
  const today=W.calendarToday(s),match=W.matchFixture(s);
  if(match&&match.date===today&&match.id!==W.userFixture(s)?.id)return; // amical du jour : joué avec la vraie condition
  const officiel=W.userFixture(s),reste=officiel?Math.round((Date.parse(officiel.date)-Date.parse(today))/864e5):6-day;
  const part=borne((day+1)/(day+borne(reste,0,6-day)+1),0,1),joueurs={};
  const seance=nativeSystems.domain('weekProgram');
  for(const p of s.clubs[s.club].players){
   if(!Number.isFinite(p.condition)||W.clubReleaseOn(s,p.id,today))continue;
   const avant=p.condition,vise=borne(physicalTrainingOutcome(p,physicalModeFor(p,s.club)).condition+(p.injury?0:seance.conditionDuProgramme(s,p)),20,100);
   const plus=Math.round((vise-avant)*part);
   if(plus>0)joueurs[p.id]=[avant,Math.min(vise,avant+plus)]; // condition à décimales : l'arrondi ne dépasse pas le but
  }
  for(const p of s.clubs[s.club].players)if(joueurs[p.id])p.condition=joueurs[p.id][1];
  if(Object.keys(joueurs).length)s.recupSemaine={club:s.club,joueurs};
 }
 function validate(s){
  const r=s?.recupSemaine;if(r===undefined)return true;
  const n=x=>Number.isFinite(x)&&x>=0&&x<=100;
  if(!r||typeof r!=='object'||!Number.isSafeInteger(r.club)||!s.clubs?.[r.club]||!r.joueurs||typeof r.joueurs!=='object'||Array.isArray(r.joueurs)
   ||Object.keys(r).length!==2||!Object.values(r.joueurs).every(x=>Array.isArray(x)&&x.length===2&&x.every(n)))throw Error('Condition de la semaine : sauvegarde invalide.');
  return true;
 }
 // Posé en dernier autour de la séance (native-systems.cjs) : tout ce qui l'entoure lit déjà la condition rendue.
 function autourSeance(){
  const seance=g.trainWeek,suite=function(){const s=etat();if(s&&!s.trained)rendre(s);return seance.apply(this,arguments);};
  Object.assign(suite,seance);g.trainWeek=suite;
 }
 g.conditionSemaineBase=base;
 return {project(){return null;},validate,execute(){throw Error('Aucune commande de la condition de la semaine.');},installHooks(){return true;},base,rendre,jour,autourSeance};
}
module.exports={files,commands,factory};
