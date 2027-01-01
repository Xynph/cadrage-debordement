'use strict';
// « Personne de disponible au poste » (décision de Léo, 30/12/2026) : l'arrêt « Effectif trop juste » de « Continuer » ne
// revenait pas moins de deux fois par match, avec la même phrase, tant que le même poste restait vide. Il avertit maintenant
// quand la liste des postes sans personne change, puis la veille du match.
//  - Chaque matin (world-career.cjs, advanceDay), si le prochain match est à JOURS_AVANT jours au plus, la liste des postes que
//    les pros disponibles ne couvrent pas (espoirs-match.cjs, shortage) est comparée à la dernière annoncée. La mémoire est dans
//    la carrière : une partie rechargée, un match joué ou une semaine sans match ne font ni répéter ni oublier un avertissement.
//  - Poste de nouveau couvert : oublié, il sera donc annoncé s'il se vide encore.
//  - Rangs `c` (changements) et `v` (veilles) : la même tournure ne revient qu'après toutes les autres.
// Sauvegarde : S.alertePostes = {club, postes:[…], date, c, v}, absent tant que rien n'a manqué. Aucun tirage.
// Ligne de journal sans la marque `alertePostes` : rien n'est écrit, la carrière reste celle d'avant.
const files=Object.freeze([]),commands=Object.freeze([]);
function factory(){
 const JOURS_AVANT=7; // comme continuer-arrets.json, effectif_court.joursAvant (tests/raisons-staff.cjs)
 const obj=x=>!!x&&typeof x==='object'&&!Array.isArray(x);
 const rang=n=>Number.isSafeInteger(n)&&n>=0;
 function jour(s){
  if(globalThis.nativeAncienAlertePostes===true||!s||s.live||s.preseason||s.phase==='ended'||s.worldMode?.day===undefined||s.national?.role?.club===false)return;
  const manque=nativeSystems.domain('espoirsMatch').shortage(s),vu=obj(s.alertePostes)&&s.alertePostes.club===s.club?s.alertePostes:null;
  if(!manque){if(vu)vu.postes=[];else delete s.alertePostes;return;}
  const today=CDWorldCareer.calendarToday(s),reste=manque.date?Math.round((Date.parse(manque.date)-Date.parse(today))/864e5):NaN;
  if(!(reste>=0&&reste<=JOURS_AVANT))return;
  const postes=[...new Set(manque.slots.map(x=>x.label))].sort(),change=JSON.stringify(vu?.postes||[])!==JSON.stringify(postes);
  if(!change&&reste!==1)return;
  const c=vu?.c||0,v=vu?.v||0;
  s.alertePostes={club:s.club,postes,date:today,c:c+(reste===1?0:1),v:v+(reste===1?1:0)};
 }
 // Avertissement du jour pour « Continuer » ; undefined : pas de mémoire (règle d'avant, continuer.cjs).
 function lire(s){
  const a=s?.alertePostes;
  return obj(a)&&a.club===s.club?{date:a.date,c:a.c,v:a.v}:undefined;
 }
 function validate(s){
  const a=s?.alertePostes;
  if(a===undefined)return true;
  if(!obj(a)||!rang(a.club)||!Array.isArray(a.postes)||a.postes.length>23||a.postes.some(x=>typeof x!=='string'||!x||x.length>60)||typeof a.date!=='string'||!/^\d{4}-\d{2}-\d{2}$/.test(a.date)||!rang(a.c)||!rang(a.v))throw Error('Alerte des postes sans joueur invalide.');
  return true;
 }
 return {JOURS_AVANT,project(){return null;},validate,execute(){throw Error('Aucune commande pour l’alerte des postes.');},installHooks(){return true;},jour,lire};
}

// ------------------------------------------------------------------ texte (hors de la VM)
// {match} : « le match contre … du … » ; {liste} : « la place de talonneur (n°2) et 2 places de pilier droit ».
const CHANGE=[
 'Pour {match}, personne de disponible pour {liste}.',
 'J’ai fait le tour du groupe avant {match}. Aucun joueur disponible pour {liste}.',
 'Aucune solution chez les pros pour {liste}. Prochaine échéance : {match}.',
 'En l’état, la feuille de 23 ne se remplit pas pour {match}. À pourvoir : {liste}.',
 'À régler avant {match} : {liste}. Aucun pro ne peut tenir le poste.',
 'Le staff bute sur {liste}. On n’a personne à aligner pour {match}.',
 'Mauvaise nouvelle pour {match}. Reste à trouver quelqu’un pour {liste}.',
 'Tableau blanc du staff, avant {match}. Case vide : {liste}.'
];
const VEILLE=[
 'Demain, personne pour {liste}.',
 'Dernier rappel avant le coup d’envoi : aucun joueur disponible pour {liste}.',
 'On joue demain et la feuille n’est pas pleine. À pourvoir : {liste}.',
 'Plus que ce soir pour trouver une solution. À couvrir : {liste}.',
 'Aucun pro à aligner demain pour {liste}.',
 'À un jour du match, il reste à pourvoir {liste}.',
 'Veille de match, et aucun pro pour {liste}.',
 'Le staff boucle la feuille ce soir, sans personne pour {liste}.'
];
// Ce qui se passera le jour du match : [un poste, plusieurs].
const JEUNES=[
 ['Le meilleur espoir du centre de formation à ce poste montera pour ce match seulement, sauf si tu complètes l’effectif d’ici là.','Les meilleurs espoirs du centre de formation à ces postes monteront pour ce match seulement, sauf si tu complètes l’effectif d’ici là.'],
 ['Sans recrue, un jeune du centre dépannera le temps du match.','Sans recrue, des jeunes du centre dépanneront le temps du match.'],
 ['Un espoir du centre prend le maillot pour ce match, à moins qu’un renfort arrive.','Des espoirs du centre prennent les maillots pour ce match, à moins que des renforts arrivent.'],
 ['Le centre a un jeune pour ce match, si tu ne recrutes pas.','Le centre a des jeunes pour ce match, si tu ne recrutes pas.']
];
const SANS=[
 'Le centre de formation ne peut pas tout couvrir : recrute ou la feuille restera incomplète.',
 'Même avec les jeunes du centre, le compte n’y est pas : il faut recruter.',
 'Sans renfort, la feuille restera incomplète, espoirs du centre compris.',
 'Les espoirs du centre ne suffiront pas : il nous faut un renfort.'
];
const tour=(liste,n)=>liste[((n%liste.length)+liste.length)%liste.length];
function texte({match,liste,places,postes=places,jeunes,veille,rang=0}){
 const phrase=tour(veille?VEILLE:CHANGE,rang).replace('{match}',match).replace('{liste}',liste);
 // Décalage à chaque tour complet : une phrase ne retrouve pas toujours la même suite.
 const suite=rang+Math.floor(rang/8);
 if(jeunes<places)return phrase+' '+tour(SANS,suite);
 const fin=tour(JEUNES,suite)[places>1?1:0];
 // Deux places du même poste : « à ce poste ».
 return phrase+' '+(postes>1?fin:fin.replace('à ces postes','à ce poste'));
}
module.exports={files,commands,factory,texte,CHANGE,VEILLE,JEUNES,SANS};
