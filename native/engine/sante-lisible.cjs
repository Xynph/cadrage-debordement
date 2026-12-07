'use strict';
// Santé lisible (maquette A choisie par Léo, 07/12/2026) : niveau de risque de blessure de chaque joueur du club en
// trois paliers (bas, moyen, haut) avec ses raisons, et dossier de chaque blessé (cause, type, date, retour ; étapes du
// protocole commotion). LECTURE PURE : aucune écriture dans la carrière, aucun tirage, donc rejeu inchangé.
// Le niveau suit ce qui joue dans les tirages (applyMatchInjuries de dist/rugby.js, effets-simules.cjs), pour un match
// entier : taux fort si la condition à la fin du match passe sous 55, × fragilité (prévention du club comprise) × test
// physique de reprise. Le pourcentage ne sort jamais d'ici : l'écran ne reçoit que le palier.
// L'enchaînement de matchs n'entre pas dans le tirage : il pèse par la charge, qui freine la récupération de la
// condition ; il est donné en raison, sans changer le palier.
// Étapes du protocole commotion (L6 LNR / HIA World Rugby) : déduites des dates enregistrées, sans les changer. HIA1 et
// HIA2 le jour du match, HIA3 deux jours après, puis les cinq étapes réparties jusqu'au retour, le match au retour.
const files=Object.freeze([]),commands=Object.freeze([]);
function factory(){
 // seuil / forte / base : ceux du tirage ; haut / moyen : paliers d'affichage sur le même taux.
 const RULES=Object.freeze({seuil:55,forte:7,base:2.5,haut:7.5,moyen:2.9,serie:3,chargeSerie:20,charge:45,fragile:65,recent:21,hia3:2,
  etapes:Object.freeze(['Activité légère','Aérobie','Exercice seul','Sans contact','Contact','Match'])});
 const DAY=86400000;
 const iso=x=>typeof x==='string'&&/^\d{4}-\d{2}-\d{2}$/.test(x);
 const decaler=(d,n)=>new Date(Date.parse(d+'T00:00:00Z')+n*DAY).toISOString().slice(0,10);
 const jours=(a,b)=>Math.round((Date.parse(b+'T00:00:00Z')-Date.parse(a+'T00:00:00Z'))/DAY);
 const monde=s=>!!s&&typeof CDWorldCareer!=='undefined'&&CDWorldCareer.active(s);
 function aujourdhui(s){
  const pre=typeof CDPreseason!=='undefined'?CDPreseason.pending(s)?.today:null;
  if(iso(pre))return pre;
  try{const d=CDWorldCareer.calendarToday(s);return iso(d)?d:null;}catch(e){return null;}
 }
 const prochain=s=>{try{return CDWorldCareer.userFixture(s)?.id??null;}catch(e){return null;}};
 // Copie : skill() et les lectures de charge ne doivent jamais toucher au joueur de la carrière.
 function risque(s,joueur,rencontre,auj){
  const p=JSON.parse(JSON.stringify(joueur));
  const condition=Number.isFinite(p.condition)?p.condition:100;
  const endurance=typeof skill==='function'?skill(p,'stamina'):70;
  const parMinute=typeof CDEffetsSimules!=='undefined'?CDEffetsSimules.RULES.CONDITION_MINUTE:.42;
  const fin=condition-parMinute*80*(1+(70-endurance)*.009);
  const fragilite=typeof facteurFragilite==='function'?facteurFragilite(p):1;
  const test=rencontre!==null&&typeof facteurTestPhysique==='function'?facteurTestPhysique(p,80,{worldContext:{id:rencontre}}):1;
  const taux=(fin<RULES.seuil?RULES.forte:RULES.base)*fragilite*test;
  const niveau=condition<RULES.seuil||taux>=RULES.haut?'haut':taux>=RULES.moyen?'moyen':'bas';
  const serie=Number(p.managerLoad?.streak)||0,charge=typeof physicalLoadValue==='function'?physicalLoadValue(p):0;
  const retour=s.testsPhysiques?.historique?.[p.id]?.at(-1)?.f;
  const raisons={
   condition:fin<RULES.seuil,
   enchainement:serie>=RULES.serie&&charge>=RULES.chargeSerie||charge>=RULES.charge,
   fragilite:(typeof valeurFragilite==='function'?valeurFragilite(p):50)>=RULES.fragile,
   retour:test>1||iso(retour)&&iso(auj)&&retour<=auj&&jours(retour,auj)<=RULES.recent,
  };
  return {niveau,raisons};
 }
 function protocole(p,auj){
  const prot=p.commotion?.protocole;
  if(!prot||!iso(prot.date)||!iso(prot.retour))return null;
  const duree=jours(prot.date,prot.retour),jour=iso(auj)?jours(prot.date,auj):0,libre=Math.max(1,duree-RULES.hia3);
  // Premier jour de l'étape k (1 à 5) ; l'étape 6 est le match, au retour.
  const debut=k=>k>=6?prot.retour:decaler(prot.date,RULES.hia3+Math.ceil((k-1)*libre/5));
  let etape=0;
  if(iso(auj))for(let k=1;k<=6;k++)if(auj>=debut(k))etape=k;
  return {
   hia:[0,0,RULES.hia3].map((n,i)=>({numero:i+1,date:decaler(prot.date,n),fait:jour>=n})),
   etape,
   etapes:RULES.etapes.map((nom,i)=>({numero:i+1,nom,debut:debut(i+1)})),
   retour:prot.retour,jours:duree,
   // Retour au 7e jour : seulement tant que l'avis du spécialiste reste à demander.
   possible:prot.exception==='possible'?decaler(prot.date,7):null,
  };
 }
 function dossier(p,auj){
  const commotion=protocole(p,auj),prot=p.commotion?.protocole;
  const origine=p.injuryCause||p.injuryOrigin?.type||(commotion?'match':null);
  const date=commotion?prot.date:p.injuryDate||p.injuryOrigin?.date||null;
  // Hors commotion, même calcul que le bilan d'infirmerie : aujourd'hui + les semaines restantes.
  const retour=commotion?commotion.retour:iso(auj)?decaler(auj,Math.ceil(Number(p.injury))*7):null;
  return {id:p.id,cause:origine,type:commotion?'commotion':p.injuryType||null,date,retour,...(commotion?{commotion}:{})};
 }
 // Faits d'une carrière : {joueurs: {id: {niveau, raisons}}, blesses: [dossier]} ; les blessés n'ont pas de niveau.
 function lire(s){
  if(!monde(s))return null;
  const joueurs=s.clubs?.[s.club]?.players;
  if(!Array.isArray(joueurs))return null;
  const auj=aujourdhui(s),rencontre=prochain(s),sains={},blesses=[];
  for(const p of joueurs){
   if(Number(p.injury)>0)blesses.push(dossier(p,auj));
   else sains[p.id]=risque(s,p,rencontre,auj);
  }
  blesses.sort((a,b)=>String(b.date??'').localeCompare(String(a.date??''))||String(a.id).localeCompare(String(b.id)));
  return {joueurs:sains,blesses};
 }
 return {project(){return typeof S==='undefined'?null:lire(S);},validate(){return true;},execute(){throw Error('Santé lisible : aucune commande.');},installHooks(){return true;},lire,protocole,RULES};
}
module.exports={files,commands,factory};
