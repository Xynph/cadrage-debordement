'use strict';
// Consignes de match gardées et brassard (22/12/2026, trouvaille 4 de l'audit) : une mémoire par club dirigé.
//
//  - Consignes : les 11 consignes collectives (CONSIGNES, dist/match-pilotage.js) choisies par le manager, en direct (posées
//    au prochain arrêt de jeu) ou avant le match, sont celles du coup d'envoi suivant. Une consigne posée par le staff
//    (match confié) n'est jamais retenue. « Revenir au neutre » vide la mémoire ; en match, les crans repartent aussi au
//    neutre au prochain arrêt.
//  - « Sur pénalité » (29/12, clé `penalites`, neutre `auto`) : choisi avant le match par `consignes_match`, il est posé à chaque
//    coup d'envoi ; un changement en match vaut pour ce match seulement (les journaux d'avant se rejouent à l'identique).
//  - Brassard, comme FM : capitaine, vice-capitaine et suppléants ordonnés, désignés pour la saison (Effectif › Capitaines),
//    modifiables hors match. Porteur : le premier présent sur le terrain dans l'ordre capitaine, vice, suppléants ; si aucun
//    n'y est, le joueur qui a le plus de matchs en carrière (puis le plus âgé). Le porteur sort : le brassard passe au suivant.
//    Sans aucune désignation : personne, aucun effet (match d'avant au bit près).
//  - Effet : le capitaine est l'interlocuteur de l'arbitre. Son Leadership (qualité visible sur sa fiche) comparé à la
//    moyenne des joueurs du club sur le terrain règle un peu la fréquence de nos pénalités (EFFET). Rien d'autre.
//
// Actif seulement si S.consignesCapitaine existe : posé à la création d'une carrière (marque `consignesCapitaine` du journal,
// worker.cjs) ; les carrières d'avant n'ont ni mémoire, ni brassard, ni effet. Aucun tirage, aucune horloge.
//
// Sauvegarde : S.consignesCapitaine = {version:1, clubs:{[club]:{consignes:{[axe ou penalites]:valeur}, capitaine:id|null, vice:id|null,
// suppleants:[id…]}}} (consignes : seulement les crans hors du neutre ; suppléants : 8 au plus, sans doublon, ni le capitaine ni
// le vice) ; match : live.pilotage.brassard = {capitaine, vice, suppleants}.
// Aucune réaction du joueur destitué ni du vestiaire : le moteur n'a pas de règle pour cela (rien d'inventé ici). Le capitaine
// désigné reste le « relais » du groupe (CDRelationsV70.leader), comme avant.
// Projection : clubLife.consignesCapitaine (null sans la marque ; « Sur pénalité » à part, `surPenalite`) ; en direct, live.pilotage.brassard = {porteur, vice}. Fonctions de la VM : CDBrassard.{designe, capitaine, porteur, facteur}.
const files=Object.freeze([]),commands=Object.freeze(['brassard','consignes_match']);
function factory(){
 // Points de Leadership d'écart avec la moyenne de l'équipe → pénalités ×(1 − parPoint × écart), borné.
 const EFFET=Object.freeze({parPoint:.004,moins:.08,plus:.04});
 const obj=x=>!!x&&typeof x==='object'&&!Array.isArray(x);
 const check=(ok,m)=>{if(!ok)throw Error(m);};
 const idValide=x=>x===null||typeof x==='string'&&x.length>0&&x.length<=180;
 const etat=s=>s?.consignesCapitaine?.version===1?s.consignesCapitaine:null;
 const MAX_SUPPLEANTS=8;
 const VIDE=Object.freeze({consignes:Object.freeze({}),capitaine:null,vice:null,suppleants:Object.freeze([])});
 const listeValide=x=>Array.isArray(x)&&x.length<=MAX_SUPPLEANTS&&x.every(id=>typeof id==='string'&&idValide(id))&&new Set(x).size===x.length;
 const ligne=s=>etat(s)?.clubs[s.club]||VIDE;
 function ecrire(s,change){
  const st=etat(s),l={...ligne(s),...change};
  if(!Object.keys(l.consignes).length&&!l.capitaine&&!l.vice&&!l.suppleants.length)delete st.clubs[s.club];else st.clubs[s.club]=l;
 }
 const neutreDe=axe=>axe==='penalites'?'auto':CONSIGNES_NEUTRES[axe];
 const valide=(axe,valeur)=>axe==='penalites'?typeof PENALTY_POLICIES!=='undefined'&&Object.hasOwn(PENALTY_POLICIES,valeur)
  :typeof CONSIGNES!=='undefined'&&Object.hasOwn(CONSIGNES,axe)&&CONSIGNES[axe].valeurs.some(v=>v[0]===valeur);
 function retenir(s,axe,valeur){
  const consignes={...ligne(s).consignes};
  if(valeur===neutreDe(axe))delete consignes[axe];else consignes[axe]=valeur;
  ecrire(s,{consignes});
 }
 const effectif=s=>s?.clubs?.[s.club]?.players||[];
 const joueur=(s,id)=>id===null?null:effectif(s).find(p=>p.id===id)||null;
 function leadership(p){
  try{
   if(Number.isFinite(p?.attributesV2?.leadership))return p.attributesV2.leadership;
   if(typeof nativeAttributeStore!=='undefined'&&typeof p?.nativeAttributesV1==='string'){const v=nativeAttributeStore.project(p).attributesV2?.leadership;if(Number.isFinite(v))return v;}
  }catch(e){}
  return null;
 }
 // Matchs joués en carrière (même compte que le courrier du club).
 const matchs=p=>(Array.isArray(p?.dev?.history)?p.dev.history.reduce((a,h)=>a+(Number(h?.appearances)||0),0):0)+(Number(p?.dev?.appearances)||0);
 const plusCape=liste=>[...liste].sort((a,b)=>matchs(b)-matchs(a)||(b.age||0)-(a.age||0)||(String(a.id)<String(b.id)?-1:1))[0]||null;
 // Ordre du brassard : capitaine, vice, suppléants.
 const ordre=b=>[b?.capitaine,b?.vice,...(Array.isArray(b?.suppleants)?b.suppleants:[])].filter(id=>typeof id==='string');
 function choisir(brassard,presents){
  const ids=ordre(brassard);
  if(!ids.length)return null;
  for(const id of ids){const p=presents.find(x=>x.id===id);if(p)return p;}
  return plusCape(presents);
 }
 // Capitaine du groupe hors match (courriers, réunion, presse) : le capitaine désigné, sinon le vice, s'il n'est pas blessé.
 function designe(s){
  const l=ligne(s);
  for(const id of ordre(l)){const p=joueur(s,id);if(p&&!p.injury)return p;}
  return null;
 }
 // Fréquence de nos pénalités si `p` porte le brassard au milieu de `presents` (lui compris s'il y est).
 function facteurDe(p,presents){
  const notes=presents.map(leadership).filter(Number.isFinite),sien=leadership(p);
  const ecart=sien===null||!notes.length?0:sien-notes.reduce((a,b)=>a+b,0)/notes.length;
  return 1-Math.max(-EFFET.plus,Math.min(EFFET.moins,ecart*EFFET.parPoint));
 }
 const enMatch=l=>!!(l&&l.pilotageVersion===1&&obj(l.pilotage?.brassard)&&l.userSide>=0);
 let CACHE={l:null,cle:'',v:null};
 function lecture(l){
  if(!enMatch(l))return null;
  const sh=l.sheets[l.userSide],cle=l.minute+'|'+sh.on.join(',')+'|'+(sh.cards||[]).map(c=>c.id).join(',');
  if(CACHE.l===l&&CACHE.cle===cle)return CACHE.v;
  const presents=activePlayers(l,l.userSide),p=choisir(l.pilotage.brassard,presents);
  let v=null;
  if(p){
   v={id:p.id,facteur:facteurDe(p,presents)};
  }
  CACHE={l,cle,v};
  return v;
 }
 const porteur=l=>lecture(l)?.id??null;
 // Fréquence de nos fautes : 1 pour l'adversaire, sans brassard et hors des carrières marquées.
 const facteur=(l,side)=>enMatch(l)&&side===l.userSide?lecture(l)?.facteur??1:1;

 function activer(s){if(s&&!etat(s))s.consignesCapitaine={version:1,clubs:{}};}
 // Coup d'envoi : consignes gardées posées à la minute 0 (l'usure d'un point faible visé part donc du coup d'envoi).
 function demarrer(l){
  if(typeof S==='undefined'||!etat(S)||!l||l.pilotageVersion!==1||!l.pilotage||l.pilotage.cotes||l.pair?.[l.userSide]!==S.club)return;
  const m=ligne(S);
  l.pilotage.brassard={capitaine:joueur(S,m.capitaine)?.id??null,vice:joueur(S,m.vice)?.id??null,suppleants:m.suppleants.filter(id=>joueur(S,id))};
  for(const [axe,valeur] of Object.entries(m.consignes)){
   if(!valide(axe,valeur))continue;
   if(axe!=='penalites')setConsigne(l,axe,valeur);
   else{l.penaltyPolicies=l.penaltyPolicies||['auto','auto'];l.penaltyPolicies[l.userSide]=valeur;}
  }
 }
 let installe=false;
 function installHooks(){
  globalThis.CDBrassard=api;
  if(installe||typeof initPilotage!=='function'||typeof setConsigne!=='function'||typeof pilotageFoul!=='function')return true;
  installe=true;
  const init=initPilotage,poser=setConsigne,faute=pilotageFoul;
  initPilotage=function(l){const r=init.apply(this,arguments);demarrer(l);return r;};
  setConsigne=function(l,axe,valeur,auteur='manager'){
   const r=poser.apply(this,arguments);
   if(r===true&&auteur!=='staff'&&typeof S!=='undefined'&&S&&S.live===l&&etat(S)&&l.pair?.[l.userSide]===S.club)retenir(S,axe,valeur);
   return r;
  };
  pilotageFoul=function(l,fautif){return faute.apply(this,arguments)*facteur(l,fautif);};
  // Direct : qui porte le brassard à cet instant (« C » sur le joueur), et le vice s'il est sur le terrain (« V »).
  if(typeof pilotageProjection==='function'){
   const projeter=pilotageProjection;
   pilotageProjection=function(l){
    const r=projeter.apply(this,arguments);
    if(r&&enMatch(l)){
     const id=porteur(l),vice=l.pilotage.brassard.vice;
     r.brassard={porteur:id,vice:vice&&vice!==id&&activePlayers(l,l.userSide).some(p=>p.id===vice)?vice:null};
    }
    return r;
   };
  }
  return true;
 }

 function project(){
  if(typeof S==='undefined'||!etat(S)||!S.clubs?.[S.club])return null;
  // Feuille du jour : les quinze titulaires valides (le brassard se porte sur le terrain).
  const m=ligne(S),equipe=effectif(S),feuille=(S.lineup||[]).slice(0,15).map(id=>joueur(S,id??null)).filter(p=>p&&!p.injury);
  const enCours=!!S.live&&!S.live.finished,surLeTerrain=enCours&&enMatch(S.live)?activePlayers(S.live,S.live.userSide):feuille;
  const idPorteur=enCours?porteur(S.live):choisir(m,feuille)?.id??null;
  // Effet sur nos pénalités, en pour cent (−8 à +4), si ce joueur portait le brassard avec la feuille du jour.
  const penalites=p=>{const avec=surLeTerrain.some(x=>x.id===p.id)?surLeTerrain:[...surLeTerrain,p];return Math.round((facteurDe(p,avec)-1)*100)||0;};
  let rangs=null,relais=null;
  try{if(typeof CDDiscussionJoueur!=='undefined'&&typeof CDRelationsV70!=='undefined'){relais=CDRelationsV70.leader(S)?.id??null;rangs=CDDiscussionJoueur.hierarchie(equipe,relais);}}catch(e){rangs=null;}
  const trait=p=>{try{return typeof CDLivingLockerRoom!=='undefined'?String(CDLivingLockerRoom.personality(p)?.trait||''):'';}catch(e){return '';}};
  return {
   capitaine:joueur(S,m.capitaine)?.id??null,vice:joueur(S,m.vice)?.id??null,
   suppleants:m.suppleants.filter(id=>joueur(S,id)),maxSuppleants:MAX_SUPPLEANTS,
   porteur:idPorteur,
   // Discipline du porteur du jour : nos pénalités en pour cent, bornes de l'effet (jauge de l'écran).
   discipline:idPorteur?{penalites:penalites(joueur(S,idPorteur)),min:-Math.round(EFFET.moins*100),max:Math.round(EFFET.plus*100)}:null,
   modifiable:!S.live&&S.phase!=='ended',
   // Effectif pour l'écran « Capitaines » : seulement ce que le jeu montre déjà ailleurs (hiérarchie et caractère du Vestiaire,
   // matchs joués) ; le Leadership et le jeu collectif se lisent sur le joueur (squad, fourchettes du staff comprises).
   candidats:equipe.map(p=>({id:p.id,matchs:matchs(p),xv:feuille.some(x=>x.id===p.id),hierarchie:rangs?.get(p.id)||'groupe',trait:trait(p),penalites:penalites(p)})),
   neutre:!Object.keys(m.consignes).length,
   consignes:{...CONSIGNES_NEUTRES,...m.consignes},
   groupes:CONSIGNES_GROUPES.map(([id,label])=>({id,label})),
   axes:Object.entries(CONSIGNES).map(([id,c])=>({id,groupe:c.groupe,label:c.label,neutre:CONSIGNES_NEUTRES[id],options:c.valeurs.map(([v,t])=>({id:v,label:t}))})),
   // Réglage du plan de jeu (pas une consigne collective) : quatre crans, mêmes libellés qu'en match.
   surPenalite:{id:'penalites',groupe:'conquete',label:'Pénalités',neutre:'auto',valeur:m.consignes.penalites||'auto',options:Object.entries(PENALTY_POLICIES).map(([v,t])=>({id:v,label:t}))}
  };
 }
 function execute(command,payload){
  check(typeof S!=='undefined'&&S&&etat(S)&&S.clubs?.[S.club],'Réglage indisponible dans cette carrière.');
  check(obj(payload),'Réglage invalide.');
  if(command==='brassard'){
   check(!S.live&&S.phase!=='ended','Le brassard se confie avant le coup d’envoi.');
   const m=ligne(S);
   if(payload.role==='suppleants'){
    // Liste entière, dans l'ordre voulu (ajout, retrait, monter, descendre : l'écran envoie la liste).
    check(listeValide(payload.playerIds)&&payload.playerIds.every(id=>joueur(S,id)&&id!==m.capitaine&&id!==m.vice),'Suppléants : liste invalide.');
    ecrire(S,{suppleants:[...payload.playerIds]});return;
   }
   check(['capitaine','vice'].includes(payload.role)&&idValide(payload.playerId)&&(payload.playerId===null||joueur(S,payload.playerId)),'Brassard : joueur absent de l’effectif.');
   const autre=payload.role==='capitaine'?'vice':'capitaine',change={[payload.role]:payload.playerId};
   // Le capitaine devient vice (ou l'inverse) : les deux échangent leur place.
   if(payload.playerId!==null&&m[autre]===payload.playerId)change[autre]=joueur(S,m[payload.role])?.id??null;
   // Un suppléant promu quitte la liste des suppléants.
   if(payload.playerId!==null&&m.suppleants.includes(payload.playerId))change.suppleants=m.suppleants.filter(id=>id!==payload.playerId);
   ecrire(S,change);return;
  }
  check(command==='consignes_match','Commande invalide.');
  if(payload.neutre===true){
   const l=S.live;
   if(l&&!l.finished&&l.pilotageVersion===1&&l.pilotage&&l.pair[l.userSide]===S.club){
    const A=typeof CDMatchArrets!=='undefined'&&CDMatchArrets.actif(l)?CDMatchArrets:null,attente=A?A.file(l):[];
    for(const [axe,valeur] of Object.entries(CONSIGNES_NEUTRES)){
     if(l.pilotage.consignes[axe]===valeur&&!attente.some(e=>e.cle==='consigne:'+axe))continue;
     if(A)A.ajouter(l,{type:'consigne',axe,valeur});else setConsigne(l,axe,valeur);
    }
   }
   ecrire(S,{consignes:{}});return;
  }
  check(!S.live&&S.phase!=='ended','Pendant le match, les consignes se règlent en direct.');
  check(valide(payload.axe,payload.valeur),'Consigne inconnue.');
  retenir(S,payload.axe,payload.valeur);
 }
 function validate(s){
  const b=s?.live?.pilotage?.brassard;
  if(b!==undefined)check(obj(b)&&Object.keys(b).length===3&&idValide(b.capitaine)&&idValide(b.vice)&&listeValide(b.suppleants),'Brassard du match invalide.');
  const st=s?.consignesCapitaine;
  if(st===undefined)return true;
  check(obj(st)&&st.version===1&&Object.keys(st).length===2&&obj(st.clubs),'Consignes gardées invalides.');
  for(const [club,l] of Object.entries(st.clubs))check(/^\d{1,6}$/.test(club)&&obj(l)&&Object.keys(l).length===4&&idValide(l.capitaine)&&idValide(l.vice)
   &&(l.capitaine===null||l.capitaine!==l.vice)&&listeValide(l.suppleants)&&!l.suppleants.includes(l.capitaine)&&!l.suppleants.includes(l.vice)&&obj(l.consignes)&&Object.entries(l.consignes).every(([a,v])=>valide(a,v)&&v!==neutreDe(a)),'Consignes gardées invalides.');
  return true;
 }
 const api=Object.freeze({designe,capitaine:s=>joueur(s,ligne(s).capitaine),porteur,facteur,leadership,EFFET});
 return {project,validate,execute,installHooks,activer};
}
module.exports={files,commands,factory};
