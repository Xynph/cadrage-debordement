'use strict';
// Liste européenne validée par le manager (écran « Préparer l'Europe », choix B de Léo du 08/12/2026).
// État facultatif S.listeEurope={version:1,season,club,competitionId,ids} : une seule liste, celle de la dernière
// validation. Absente des carrières d'avant (rien n'est écrit sans la commande `epcr_validate`). Elle ne vaut que pour
// sa saison, son club et sa coupe : la saison suivante, la liste est à refaire. Aucun effet sur la composition ni les
// matchs ; aucun tirage. Règles : celles du validateur 2026/27 (CDEpcr, epcr-eligibility.cjs : 42 au plus, dix
// premières lignes), reconduites par le jeu aux saisons suivantes. Faute de données de qualification, comptent comme
// premières lignes les piliers et talonneurs (par poste) ; un effectif qui en a moins de dix doit les inscrire tous.
// Un refus n'écrit rien.
const files=Object.freeze([]),commands=Object.freeze(['epcr_validate']);
function factory(){
 const VERSION=1,COUPES=['champions','challenge'],MAX=42;
 const obj=x=>!!x&&typeof x==='object'&&!Array.isArray(x);
 const check=(ok,msg)=>{if(!ok)throw Error(msg);};
 const etat=()=>typeof S==='undefined'?null:S;
 const effectif=s=>s.clubs?.[s.club]?.players||[];
 // Pilier ou talonneur : poste principal comme position-aptitudes.cjs (poste, sinon famille ; familles 0 et 1).
 const premiereLigne=p=>{const n=POS.indexOf(p.pos),f=n>=0?FAMILIES[n]:p.fam;return f===0||f===1;};
 // Même appartenance que la préparation européenne (epcr-preparation.cjs, memberships).
 const engage=(s,id)=>{const c=s.worldMode?.europe?.[id];return !!c&&((c.pools||[]).some(p=>p.includes(s.club))||(c.transfers||[]).includes(s.club));};
 function validate(s){
  const l=s?.listeEurope;if(l===undefined)return true;
  check(obj(l)&&l.version===VERSION&&Object.keys(l).length===5&&Number.isSafeInteger(l.season)&&l.season>=1&&l.season<=s.season&&
   Number.isSafeInteger(l.club)&&l.club>=0&&COUPES.includes(l.competitionId)&&Array.isArray(l.ids)&&l.ids.length<=MAX&&
   l.ids.every(id=>typeof id==='string'&&id.length>0&&id.length<=256)&&new Set(l.ids).size===l.ids.length,'Liste européenne : état invalide.');
  return true;
 }
 // Liste de la saison et du club courants, sans les joueurs partis depuis ; sinon rien n'est ajouté au modèle.
 function project(){
  const s=etat(),l=s?.listeEurope;
  if(!l||l.season!==s.season||l.club!==s.club)return undefined;
  const presents=new Set(effectif(s).map(p=>p.id));
  return {competitionId:l.competitionId,ids:l.ids.filter(id=>presents.has(id))};
 }
 function execute(command,payload){
  const s=etat();
  check(command==='epcr_validate','Commande de liste européenne inconnue.');
  check(obj(payload)&&Object.keys(payload).every(k=>k==='registeredIds'||k==='competitionId'),'Liste européenne : paramètres invalides.');
  check(!!s?.worldMode&&Number.isSafeInteger(s.club)&&s.national?.role?.club!==false&&engage(s,payload.competitionId),'Hors coupe européenne');
  check(!s.live,'Match en cours');
  const {registeredIds:ids,competitionId}=payload,presents=new Set(effectif(s).map(p=>p.id));
  check(Array.isArray(ids)&&ids.length<=100&&ids.every(id=>typeof id==='string'&&presents.has(id))&&new Set(ids).size===ids.length,'Joueur hors de l’effectif');
  const verdict=CDEpcr.registration(ids.map(id=>({id,frontRow:null})),{season:'2026/27',competitionId});
  const codes=verdict.violations.map(v=>v.code);
  check(!codes.includes('registration-size'),'42 joueurs maximum');
  const avants=effectif(s).filter(premiereLigne).map(p=>p.id),choisis=new Set(ids);
  check(!codes.includes('registration-front-row')&&avants.filter(id=>choisis.has(id)).length>=Math.min(10,avants.length),'10 premières lignes minimum');
  check(codes.length===0,'Liste refusée');
  s.listeEurope={version:VERSION,season:s.season,club:s.club,competitionId,ids:ids.slice()};
 }
 return {project,validate,execute,installHooks(){return true;}};
}
module.exports={files,commands,factory};
