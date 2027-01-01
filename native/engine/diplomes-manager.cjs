'use strict';
// Diplômes du manager (décision de Léo du 31/12/2026 : « on doit pouvoir le sélectionner au début ou passer des diplômes dans notre
// carrière comme dans FM, sauf si on a déjà le diplôme max »). Réglages : diplomes-manager.json.
//
//  - Le diplôme se choisit à la création. Tant qu'il n'est pas le plus haut, on demande le suivant au président, qui accepte ou
//    refuse et dit pourquoi ; le club paie (montant montré avant de demander). Aucun diplôme n'est exigé pour garder son poste.
//  - Formation de plusieurs mois : quelques séances prises sur le temps du manager. Ces semaines-là, l'adjoint dirige
//    l'entraînement et le groupe progresse un peu moins. Un examen à la fin ; ajourné, un rattrapage six semaines plus tard.
//  - Effet d'un diplôme : le groupe progresse un peu mieux à l'entraînement (part d'XP de la séance, programme-semaine.cjs).
//  - Partir avec un haut diplôme n'est pas gratuit : la presse et les joueurs attendent davantage, toute la carrière. Le même
//    diplôme passé en route ne porte pas ce poids, et un débutant est soutenu plus volontiers par son président.
//  Jamais le score, l'argent du manager, la confiance du président ou le renvoi. Aucun tirage dans le hasard de la carrière
//  (empreintes de la graine).
//
// Sauvegarde, posée à la création seulement (worker.cjs, marque de journal `diplomesManager`) ; une carrière d'avant n'a rien :
//  S.diplomesManager = {version:1, depart:niveau, niveau, formation:null|{cible, debut, fin, seances:[date], suivies:n, essai:1|2,
//   club, cout}, refus:null|{date, raison}, obtenus:[{niveau, date, saison, club}], lettres:n}.
// Commande : diplome_demander {cible, confirmed:true} -> meta.diplome {accorde, raison, message}.
// Projection : clubLife.diplomesManager (voir project).
const files=Object.freeze([]),commands=Object.freeze(['diplome_demander']);
const prelude='const nativeDiplomesReglages='+JSON.stringify(require('./diplomes-manager.json'))+';';
function factory(){
 const R=()=>nativeDiplomesReglages,JOUR=86400000;
 const obj=x=>!!x&&typeof x==='object'&&!Array.isArray(x),int=(x,a,b)=>Number.isSafeInteger(x)&&x>=a&&x<=b;
 const date=x=>typeof x==='string'&&/^\d{4}-\d{2}-\d{2}$/.test(x);
 const check=(ok,msg)=>{if(!ok)throw Error('Diplômes du manager : '+msg+'.');};
 const etat=()=>typeof S==='undefined'?null:S;
 const present=s=>obj(s?.diplomesManager)&&s.diplomesManager.version===1;
 const monde=s=>typeof CDWorldCareer!=='undefined'&&CDWorldCareer.active(s)&&!!s.worldMode;
 const sansClub=s=>s.national?.role?.club===false;
 const hash=t=>{let h=2166136261;for(const c of String(t)){h^=c.charCodeAt(0);h=Math.imul(h,16777619);}h^=h>>>13;h=Math.imul(h,1540483477);return (h^h>>>15)>>>0;};
 const graine=s=>String(s.careerVariation?.seed??0);
 const jourDe=s=>{try{const d=CDWorldCareer.calendarToday(s);return date(d)?d:null;}catch(e){return null;}};
 const plus=(d,n)=>new Date(Date.parse(d+'T12:00:00Z')+n*JOUR).toISOString().slice(0,10);
 const rang=n=>R().niveaux.indexOf(n),suivantDe=n=>R().niveaux[rang(n)+1]??null;
 const jolie=d=>{const M=['janvier','février','mars','avril','mai','juin','juillet','août','septembre','octobre','novembre','décembre'],[a,m,j]=d.split('-').map(Number);return (j===1?'1er':j)+' '+M[m-1]+' '+a;};
 const euros=n=>String(Math.round(n)).replace(/\B(?=(\d{3})+$)/g,' ')+' €';
 function activer(s){
  const n=s?.identiteManager?.diplome;
  if(monde(s)&&rang(n)>=0&&!obj(s.diplomesManager))s.diplomesManager={version:1,depart:n,niveau:n,formation:null,refus:null,obtenus:[],lettres:0};
  return present(s);
 }

 // ------------------------------------------------------------------ effets (lectures pures)
 // Part ajoutée à la progression de la séance de cette semaine (en %) ; `lundi` : semaine simulée.
 function progression(s,lundi){
  if(!present(s))return 0;const d=s.diplomesManager,f=d.formation;
  const absent=!!f&&date(lundi)&&f.seances.some(x=>x>=lundi&&x<=plus(lundi,6));
  // Avec les attributs du manager (attributs-manager.cjs), le diplôme passe par eux.
  return (s.attributsManager?0:R().progression[d.niveau])-(absent?R().absence:0);
 }
 const patience=s=>present(s)?R().patience[s.diplomesManager.depart]:0;
 // Relation avec la presse après une conférence qui tourne mal.
 const presse=(s,avant,apres)=>present(s)&&Number.isFinite(avant)&&apres<avant?Math.max(0,apres-R().presse[s.diplomesManager.depart]):apres;

 // ------------------------------------------------------------------ demande au président
 // Semaines passées au club cette saison (99 : arrivé une autre saison).
 const dep=s=>{const x=s.renvoi?.depuis??{saison:1,semaine:0};return x.saison===s.season?(s.worldMode.week??0)-x.semaine:99;};
 // Ce qui empêche de demander aujourd'hui (dit sur le bouton) ; null sinon.
 function empeche(s){
  const d=s.diplomesManager,j=jourDe(s);
  if(!suivantDe(d.niveau))return 'Tu as le plus haut diplôme.';
  if(d.formation)return 'Une formation est déjà en cours.';
  if(sansClub(s))return 'Il te faut un club : c’est lui qui paie la formation.';
  if(s.live)return 'Pas pendant un match.';
  if(s.phase==='ended'||!j)return 'La saison est finie : redemande à la reprise.';
  if(dep(s)<R().conseil.arrivee)return 'Le président veut d’abord te voir travailler. Redemande dans quelques semaines.';
  if(d.refus&&j<plus(d.refus.date,R().conseil.silence))return 'Le président a déjà répondu. Redemande à partir du '+jolie(plus(d.refus.date,R().conseil.silence))+'.';
  return null;
 }
 // Raison du refus du président ; null : il accepte.
 function refus(s,cible){
  const C=R().conseil,F=R().formations[cible];
  if((s.trust??50)<(rang(s.diplomesManager.depart)<=1?C.confianceDebutant:C.confiance))return 'confiance';
  if(!((s.clubs[s.club].cash??0)>=F.cout*C.caisse))return 'caisse';
  return null;
 }
 const RAISONS={confiance:'les résultats doivent d’abord remonter',caisse:'la caisse du club est trop basse en ce moment'};
 const president=s=>s.clubDirections?.clubs?.[s.club]?.president?.name||'Le président';
 function lettre(s,type,cle,vars={}){
  if(!obj(s.clubMail)||s.clubMail.last===null||s.worldMode?.day===undefined)return false;
  const d=s.diplomesManager,ok=nativeSystems.domain('clubMail').deposer(s,type,cle,{...vars,diplome_bas:String(vars.diplome).toLowerCase()},{tournure:hash(graine(s)+type)%97+d.lettres});
  if(ok)d.lettres++;return ok;
 }
 function demander(s,p){
  if(!present(s))throw Error('Diplômes indisponibles dans cette carrière.');
  const d=s.diplomesManager,cible=suivantDe(d.niveau),non=empeche(s);
  if(non)throw Error(non);
  if(p?.cible!==cible||p.confirmed!==true||Object.keys(p).some(k=>!['cible','confirmed'].includes(k)))throw Error('Demande de diplôme invalide.');
  const F=R().formations[cible],nom=R().noms[cible],j=jourDe(s),raison=refus(s,cible);
  if(raison){
   d.refus={date:j,raison};
   lettre(s,'diplome_refus',j+':'+cible,{president:president(s),diplome:nom,raison:RAISONS[raison],retour:jolie(plus(j,R().conseil.silence))});
   return {accorde:false,raison,message:'Refusé : '+RAISONS[raison]+'.'};
  }
  const fin=plus(j,F.semaines*7),pas=F.semaines*7/(F.seances+1);
  // Séances un mardi, réparties sur la formation.
  const seances=Array.from({length:F.seances},(_,k)=>{const x=plus(j,Math.round(pas*(k+1))),dow=(new Date(x+'T12:00:00Z').getUTCDay()+6)%7;return plus(x,1-dow);});
  ledgerEntry('Formation du manager · '+nom,-F.cout);
  d.refus=null;d.formation={cible,debut:j,fin,seances,suivies:0,essai:1,club:s.club,cout:F.cout};
  lettre(s,'diplome_accord',j+':'+cible,{president:president(s),diplome:nom,cout:euros(F.cout),seances:F.seances,fin:jolie(fin)});
  if(typeof news==='function')news('Formation : le club finance ton '+nom.toLowerCase()+' ('+euros(F.cout)+').');
  return {accorde:true,raison:null,message:'Accordé : examen le '+jolie(fin)+'.'};
 }
 // ------------------------------------------------------------------ chaque jour
 function observe(){
  const s=etat();if(!present(s)||!monde(s)||s.live)return 0;
  const d=s.diplomesManager,f=d.formation,j=jourDe(s);if(!f||!j)return 0;
  const nom=R().noms[f.cible],passees=f.seances.filter(x=>x<=j).length;
  if(passees>f.suivies){
   f.suivies=passees;
   if(!sansClub(s)&&f.seances[passees-1]===j)lettre(s,'diplome_seance',j,{diplome:nom,numero:passees,total:f.seances.length,reste:f.seances.length-passees===0?'C’était la dernière avant l’examen.':'Prochain cours le '+jolie(f.seances[passees])+'.'});
  }
  if(j<f.fin)return 1;
  const reussi=f.essai>1||hash([graine(s),f.cible,f.debut].join('|'))%100<R().formations[f.cible].reussite;
  if(reussi){
   d.niveau=f.cible;d.obtenus=[...d.obtenus,{niveau:f.cible,date:j,saison:s.season,club:s.club}];d.formation=null;
   if(!sansClub(s)&&Number.isFinite(s.morale))s.morale=Math.max(s.morale,Math.min(98,s.morale+R().moral));
   lettre(s,'diplome_obtenu',j,{diplome:nom,suite:suivantDe(d.niveau)?'Le suivant existe, quand tu voudras : '+R().noms[suivantDe(d.niveau)]+'.':'Au-dessus, il n’y a plus rien à passer.'});
   if(typeof news==='function')news('Formation : '+nom.toLowerCase()+' obtenu.');
  }else{
   f.essai=2;f.fin=plus(j,R().rattrapage*7);
   lettre(s,'diplome_ajourne',j,{diplome:nom,fin:jolie(f.fin)});
  }
  return 1;
 }
 // ------------------------------------------------------------------ projection, validation
 function project(){
  const s=etat();if(!present(s)||!monde(s))return null;
  const d=s.diplomesManager,c=suivantDe(d.niveau),T=R(),f=d.formation;
  return {niveau:d.niveau,nom:T.noms[d.niveau],depart:d.depart,progression:T.progression[d.niveau],
   suivant:c?{cible:c,nom:T.noms[c],progression:T.progression[c],...T.formations[c]}:null,
   formation:f?{cible:f.cible,nom:T.noms[f.cible],debut:f.debut,fin:f.fin,seances:[...f.seances],suivies:f.suivies,rattrapage:f.essai>1}:null,
   bloque:f?null:empeche(s),refus:d.refus?RAISONS[d.refus.raison]:null,obtenus:d.obtenus.map(x=>({...x,nom:T.noms[x.niveau]}))};
 }
 function validate(s){
  const d=s?.diplomesManager;if(d===undefined)return true;
  const cles=(x,l)=>obj(x)&&Object.keys(x).length===l.length&&l.every(k=>Object.hasOwn(x,k)),N=R().niveaux,club=x=>int(x,0,s.clubs.length-1);
  check(cles(d,['version','depart','niveau','formation','refus','obtenus','lettres'])&&d.version===1&&N.includes(d.depart)&&N.includes(d.niveau)&&int(d.lettres,0,1e6),'état invalide');
  check(Array.isArray(d.obtenus)&&d.obtenus.length===rang(d.niveau)-rang(d.depart)&&d.obtenus.every((x,i)=>cles(x,['niveau','date','saison','club'])&&x.niveau===N[rang(d.depart)+1+i]&&date(x.date)&&int(x.saison,1,s.season)&&club(x.club)),'diplômes obtenus invalides');
  check(d.refus===null||cles(d.refus,['date','raison'])&&date(d.refus.date)&&Object.hasOwn(RAISONS,d.refus.raison),'refus invalide');
  const f=d.formation;
  check(f===null||cles(f,['cible','debut','fin','seances','suivies','essai','club','cout'])&&f.cible===suivantDe(d.niveau)&&date(f.debut)&&date(f.fin)&&f.fin>f.debut&&Array.isArray(f.seances)&&f.seances.length===R().formations[f.cible].seances&&f.seances.every(date)&&int(f.suivies,0,f.seances.length)&&[1,2].includes(f.essai)&&club(f.club)&&int(f.cout,0,1e6),'formation invalide');
  return true;
 }
 function execute(command,p){
  if(command!=='diplome_demander')throw Error('Commande de diplôme inconnue.');
  return {diplome:demander(etat(),p)};
 }
 return {project,validate,execute,activer,observe,progression,patience,presse,installHooks(){return true;}};
}
module.exports={files,commands,factory,prelude};
