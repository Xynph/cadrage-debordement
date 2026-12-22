'use strict';
// Consignes de match gardées et brassard (22/12/2026, trouvaille 4 de l'audit) : une mémoire par club dirigé.
//
//  - Consignes : les 11 consignes collectives (CONSIGNES, dist/match-pilotage.js) choisies par le manager, en direct (posées
//    au prochain arrêt de jeu) ou avant le match, sont celles du coup d'envoi suivant. Une consigne posée par le staff
//    (match confié) n'est jamais retenue. « Revenir au neutre » vide la mémoire ; en match, les crans repartent aussi au
//    neutre au prochain arrêt.
//  - Brassard : capitaine et vice-capitaine désignés avant le match. Porteur : le capitaine, sinon le vice, sinon le joueur
//    qui a le plus de matchs en carrière (puis le plus âgé) parmi ceux qui sont sur le terrain. Sans désignation :
//    personne, aucun effet (match d'avant au bit près).
//  - Effet : le capitaine est l'interlocuteur de l'arbitre. Son Leadership (qualité visible sur sa fiche) comparé à la
//    moyenne des joueurs du club sur le terrain règle un peu la fréquence de nos pénalités (EFFET). Rien d'autre.
//
// Actif seulement si S.consignesCapitaine existe : posé à la création d'une carrière (marque `consignesCapitaine` du journal,
// worker.cjs) ; les carrières d'avant n'ont ni mémoire, ni brassard, ni effet. Aucun tirage, aucune horloge.
//
// Sauvegarde : S.consignesCapitaine = {version:1, clubs:{[club]:{consignes:{[axe]:valeur}, capitaine:id|null, vice:id|null}}}
// (consignes : seulement les crans hors du neutre) ; match : live.pilotage.brassard = {capitaine, vice}.
// Projection : clubLife.consignesCapitaine (null sans la marque). Fonctions de la VM : CDBrassard.{designe, capitaine, porteur, facteur}.
const files=Object.freeze([]),commands=Object.freeze(['brassard','consignes_match']);
function factory(){
 // Points de Leadership d'écart avec la moyenne de l'équipe → pénalités ×(1 − parPoint × écart), borné.
 const EFFET=Object.freeze({parPoint:.004,moins:.08,plus:.04});
 const obj=x=>!!x&&typeof x==='object'&&!Array.isArray(x);
 const check=(ok,m)=>{if(!ok)throw Error(m);};
 const idValide=x=>x===null||typeof x==='string'&&x.length>0&&x.length<=180;
 const etat=s=>s?.consignesCapitaine?.version===1?s.consignesCapitaine:null;
 const VIDE=Object.freeze({consignes:Object.freeze({}),capitaine:null,vice:null});
 const ligne=s=>etat(s)?.clubs[s.club]||VIDE;
 function ecrire(s,change){
  const st=etat(s),l={...ligne(s),...change};
  if(!Object.keys(l.consignes).length&&!l.capitaine&&!l.vice)delete st.clubs[s.club];else st.clubs[s.club]=l;
 }
 const valide=(axe,valeur)=>typeof CONSIGNES!=='undefined'&&Object.hasOwn(CONSIGNES,axe)&&CONSIGNES[axe].valeurs.some(v=>v[0]===valeur);
 function retenir(s,axe,valeur){
  const consignes={...ligne(s).consignes};
  if(valeur===CONSIGNES_NEUTRES[axe])delete consignes[axe];else consignes[axe]=valeur;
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
 const choisir=(brassard,presents)=>!brassard||!(brassard.capitaine||brassard.vice)?null:
  presents.find(p=>p.id===brassard.capitaine)||presents.find(p=>p.id===brassard.vice)||plusCape(presents);
 // Capitaine du groupe hors match (courriers, réunion, presse) : le capitaine désigné, sinon le vice, s'il n'est pas blessé.
 function designe(s){
  const l=ligne(s);
  for(const id of [l.capitaine,l.vice]){const p=joueur(s,id);if(p&&!p.injury)return p;}
  return null;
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
   const notes=presents.map(leadership).filter(Number.isFinite),sien=leadership(p);
   const ecart=sien===null||!notes.length?0:sien-notes.reduce((a,b)=>a+b,0)/notes.length;
   v={id:p.id,facteur:1-Math.max(-EFFET.plus,Math.min(EFFET.moins,ecart*EFFET.parPoint))};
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
  l.pilotage.brassard={capitaine:joueur(S,m.capitaine)?.id??null,vice:joueur(S,m.vice)?.id??null};
  for(const [axe,valeur] of Object.entries(m.consignes))if(valide(axe,valeur))setConsigne(l,axe,valeur);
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
  return true;
 }

 function project(){
  if(typeof S==='undefined'||!etat(S)||!S.clubs?.[S.club])return null;
  const m=ligne(S),equipe=effectif(S),feuille=(S.lineup||[]).map(id=>joueur(S,id??null)).filter(p=>p&&!p.injury);
  const enCours=!!S.live&&!S.live.finished;
  return {
   capitaine:joueur(S,m.capitaine)?.id??null,vice:joueur(S,m.vice)?.id??null,
   porteur:enCours?porteur(S.live):choisir(m,feuille)?.id??null,
   modifiable:!S.live&&S.phase!=='ended',
   // Liste de choix : inutile pendant un match (brassard déjà confié).
   candidats:S.live?[]:equipe.map(p=>({id:p.id,name:p.name,pos:p.pos,leadership:leadership(p),matchs:matchs(p),xv:(S.lineup||[]).includes(p.id)}))
    .sort((a,b)=>(b.leadership??-1)-(a.leadership??-1)||(a.id<b.id?-1:1)),
   neutre:!Object.keys(m.consignes).length,
   consignes:{...CONSIGNES_NEUTRES,...m.consignes},
   groupes:CONSIGNES_GROUPES.map(([id,label])=>({id,label})),
   axes:Object.entries(CONSIGNES).map(([id,c])=>({id,groupe:c.groupe,label:c.label,neutre:CONSIGNES_NEUTRES[id],options:c.valeurs.map(([v,t])=>({id:v,label:t}))}))
  };
 }
 function execute(command,payload){
  check(typeof S!=='undefined'&&S&&etat(S)&&S.clubs?.[S.club],'Réglage indisponible dans cette carrière.');
  check(obj(payload),'Réglage invalide.');
  if(command==='brassard'){
   check(!S.live&&S.phase!=='ended','Le brassard se confie avant le coup d’envoi.');
   check(['capitaine','vice'].includes(payload.role)&&idValide(payload.playerId)&&(payload.playerId===null||joueur(S,payload.playerId)),'Brassard : joueur absent de l’effectif.');
   const m=ligne(S),autre=payload.role==='capitaine'?'vice':'capitaine',change={[payload.role]:payload.playerId};
   // Le capitaine devient vice (ou l'inverse) : les deux échangent leur place.
   if(payload.playerId!==null&&m[autre]===payload.playerId)change[autre]=joueur(S,m[payload.role])?.id??null;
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
  if(b!==undefined)check(obj(b)&&Object.keys(b).length===2&&idValide(b.capitaine)&&idValide(b.vice),'Brassard du match invalide.');
  const st=s?.consignesCapitaine;
  if(st===undefined)return true;
  check(obj(st)&&st.version===1&&Object.keys(st).length===2&&obj(st.clubs),'Consignes gardées invalides.');
  for(const [club,l] of Object.entries(st.clubs))check(/^\d{1,6}$/.test(club)&&obj(l)&&Object.keys(l).length===3&&idValide(l.capitaine)&&idValide(l.vice)
   &&(l.capitaine===null||l.capitaine!==l.vice)&&obj(l.consignes)&&Object.entries(l.consignes).every(([a,v])=>valide(a,v)&&v!==CONSIGNES_NEUTRES[a]),'Consignes gardées invalides.');
  return true;
 }
 const api=Object.freeze({designe,capitaine:s=>joueur(s,ligne(s).capitaine),porteur,facteur,leadership,EFFET});
 return {project,validate,execute,installHooks,activer};
}
module.exports={files,commands,factory};
