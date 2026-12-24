'use strict';
// Effets d'un match simulé sur les joueurs (décision de Léo du 05/12/2026 : « il faut qu'il y ait toujours la fatigue
// et les risques de blessure, même en match simulé »). Un seul mécanisme pour tous les matchs joués sans moteur de match :
// suivi « de loin » des championnats (league-detail.cjs, lot F1) ; plus tard sélections simulées (F2) et amical confié au
// staff (F3), qui appelleront `appliquer` avec leurs joueurs, leurs minutes et leur clé.
//
// Calé sur le moteur complet (applyMatchInjuries de dist/rugby.js, incidents-match.cjs ; mesure du 05/12/2026,
// temp/eclairage-matchs-fatigue-20261205.md : 4,26 blessures pour 100 joueurs alignés, condition −32 pour 80 minutes,
// charge physique +12 par joueur aligné) :
//  - condition : −CONDITION_MINUTE × minutes × (1 + (70 − endurance) × 0,009), bornée à 12 (comme advanceRugby) ;
//  - charge physique (physicalLoadVersion 1) : + minutes × 18 / 80, comme recordPhysicalMatchLoad ;
//  - blessure après match : (condition < 55 ? 7 % : 2,5 %) × minutes / 80 × fragilité (prévention du club comprise)
//    × test physique de reprise, durée 1 à 4 semaines, ou 5 à 16 pour une sur huit environ (blessures-match.json) ;
//  - incidents en cours de match : en moyenne INCIDENTS.parEquipe blessure par équipe et par match (0,5 par match pour
//    les deux équipes au moteur complet), blessé tiré au poids de ses minutes, de sa fragilité propre et du test
//    physique, prévention du club comme au moteur complet, gravité de la table d'incidents-match.cjs ;
//  - commotion (protocole de club-support.cjs, commotion.quickMatch) si la rencontre est donnée ;
//  - origine de la blessure (club-mail.cjs) si l'appelant la donne (club du manager).
// `intensite` (1 par défaut) multiplie condition, charge et risque : réglage propre possible d'un amical ou d'un test.
// Tirages par EMPREINTE (clé de l'appelant + joueur), jamais Math.random : le flux de hasard de la carrière, donc la
// graine notée sur chaque ligne du journal, ne bouge pas.
//
// Rejeu : une ligne de journal écrite avant ce lot (sans la marque `effetsSimules`, worker.cjs) se rejoue avec l'ancien
// calcul de league-detail.cjs (`nativeAncienEffetsSimules`), même si la sauvegarde complète vient de cette version.
//
// Tout le module tient dans `fabrique()` : la VM du moteur l'installe telle quelle (`CDEffetsSimules`, native-systems.cjs).
function fabrique(){
 const CONDITION_MINUTE=.42,CHARGE_MATCH=18,PLANCHER=12;
 const INCIDENTS=Object.freeze({parEquipe:.25,semaines:Object.freeze([[1,.30],[2,.25],[3,.20],[4,.12],[6,.08],[8,.05]])});
 const RULES=Object.freeze({version:1,CONDITION_MINUTE,CHARGE_MATCH,PLANCHER,INCIDENTS});
 // Blessure longue (audit d'équilibre du 20/12/2026, même loi que le moteur complet : fragilite.cjs, blessures-match.json) :
 // une blessure sur huit environ dure 5 à 16 semaines. Ligne de journal sans marque « blessuresLongues » : 1 à 4 semaines.
 function dureeLongue(cle,p,semaines){
  const R=typeof nativeBlessuresReglages!=='undefined'?nativeBlessuresReglages?.longues:null;
  if(globalThis.nativeAncienBlessuresLongues||!R||!(R.part>0)||!(R.semainesMax>=R.semainesMin))return semaines;
  if(tirage(cle,'longue|'+p.id)>=R.part)return semaines;
  return R.semainesMin+Math.floor(tirage(cle,'duree-longue|'+p.id)*(R.semainesMax-R.semainesMin+1));
 }
 // Durée réaliste (rugby pro réel, 22/12/2026 ; fragilite.cjs, dureeBlessureReelle, blessures-match.json « reelles ») :
 // même loi que le moteur complet ; incident : jamais moins que sa gravité. Sans marque « blessuresReelles » : durée d'avant.
 const dureeReelle=(cle,semaines)=>typeof dureeBlessureReelle==='function'?dureeBlessureReelle(cle,semaines):semaines;
 const clamp=(x,a,b)=>Math.max(a,Math.min(b,x));
 function mix(text){let h=0x811c9dc5;for(let i=0;i<text.length;i++){h^=text.charCodeAt(i);h=Math.imul(h,0x01000193)>>>0;}h^=h>>>16;h=Math.imul(h,0x85ebca6b)>>>0;h^=h>>>13;h=Math.imul(h,0xc2b2ae35)>>>0;h^=h>>>16;return h>>>0;}
 const tirage=(cle,quoi)=>mix('effets-simules|'+cle+'|'+quoi)/4294967296;
 const gravite=u=>{let acc=0;for(const [w,p] of INCIDENTS.semaines){acc+=p;if(u<acc)return w;}return INCIDENTS.semaines.at(-1)[0];};
 const fragiliteGlobale=p=>typeof facteurFragilite==='function'?facteurFragilite(p):1;
 const fragilitePropre=p=>{const d=typeof nativeSystems!=='undefined'?nativeSystems.domain('fragilite'):null;return typeof d?.facteur==='function'?d.facteur(p):1;};
 const testPhysique=(p,m,match)=>typeof facteurTestPhysique==='function'?facteurTestPhysique(p,m,match):1;
 const prevention=p=>typeof CDStaffServices!=='undefined'&&typeof CDStaffServices.facteurPrevention==='function'?CDStaffServices.facteurPrevention(p):1;
 const commotion=()=>typeof nativeSystems!=='undefined'?nativeSystems.domain('clubSupport')?.commotion||null:null;
 // `s` : la carrière ; `o` : {cle, clubId, joueurs:[{p, minutes}], intensite?, rencontre?, match?, origine?, figurants?}.
 //  cle : empreinte propre au match et au camp (carrière, saison, rencontre, club) ; rencontre : {id, date} pour la
 //  commotion ; match : objet lu par le test physique (worldContext.id) ; origine : injuryOrigin des nouveaux blessés.
 // Rend la liste des nouveaux blessés [{id, semaines, incident}].
 function appliquer(s,o){
  const k=Number.isFinite(o.intensite)?o.intensite:1,cle=String(o.cle),avant=new Map(),joues=[];
  for(const {p,minutes} of o.joueurs){const m=Number(minutes)||0;if(!p||m<=0)continue;joues.push([p,m]);avant.set(p.id,Number(p.injury)||0);}
  // Incidents en cours de match : tirés avant l'usure (le blessé sort, comme au moteur complet).
  const incidents=new Map(),lambda=INCIDENTS.parEquipe*k,u=tirage(cle,'incidents'),p0=Math.exp(-lambda);
  const nombre=!joues.length?0:u<p0?0:u<p0*(1+lambda)?1:2;
  // `figurants` (facultatif, sélections F2) : minutes des joueurs alignés hors de la carrière (renforts du vivier d'une
  // sélection) ; ils reçoivent leur part des incidents de l'équipe, sans effet. Absent : calcul de F1 inchangé.
  const figurants=Array.isArray(o.figurants)?o.figurants.map(Number).filter(m=>m>0):[];
  for(let n=0;n<nombre;n++){
   const poids=joues.map(([p,m])=>m*fragilitePropre(p)*testPhysique(p,m,o.match)),somme=poids.reduce((a,b)=>a+b,0);
   let reste=tirage(cle,'incident-joueur|'+n)*(figurants.length?somme+figurants.reduce((a,b)=>a+b,0):somme),p=figurants.length?null:joues[joues.length-1][0];
   for(let i=0;i<joues.length;i++){reste-=poids[i];if(reste<0){[p]=joues[i];break;}}
   if(!p)continue;
   const r=prevention(p);if(r<1&&tirage(cle,'prevention|'+n)>=r)continue;
   incidents.set(p.id,Math.max(incidents.get(p.id)||0,gravite(tirage(cle,'gravite|'+n+'|'+p.id))));
  }
  for(const [p,m] of joues){
   if(s.physicalLoadVersion===1&&typeof ensurePhysicalLoad==='function'){const st=ensurePhysicalLoad(p);st.fatigue=clamp(st.fatigue+Math.round(m*CHARGE_MATCH/80*k),0,100);}
   const endurance=typeof skill==='function'?skill(p,'stamina'):70;
   p.condition=Math.round(clamp((Number(p.condition)||80)-CONDITION_MINUTE*k*m*(1+(70-endurance)*.009),PLANCHER,100));
   if(!(Number(p.injury)>0)){
    const risque=(p.condition<55?.07:.025)*m/80*k*fragiliteGlobale(p)*testPhysique(p,m,o.match);
    if(tirage(cle,'blessure|'+p.id)<risque)p.injury=dureeReelle('simule|'+cle+'|'+p.id,dureeLongue(cle,p,1+Math.floor(tirage(cle,'duree|'+p.id)*4)));
   }
   if(incidents.has(p.id))p.injury=Math.max(Number(p.injury)||0,incidents.get(p.id),dureeReelle('simule-incident|'+cle+'|'+p.id,0));
  }
  if(o.rencontre&&Number.isInteger(o.clubId))commotion()?.quickMatch(s,o.rencontre,o.clubId,new Map(joues.map(([p,m])=>[p.id,m])));
  const blesses=[];
  for(const [p] of joues)if((Number(p.injury)||0)>0&&avant.get(p.id)===0){
   blesses.push({id:p.id,semaines:p.injury,incident:incidents.has(p.id)});
   if(o.origine&&typeof o.origine==='object')p.injuryOrigin={...o.origine};
  }
  return blesses;
 }
 return Object.freeze({RULES,appliquer});
}
module.exports=Object.freeze({...fabrique(),fabrique});
