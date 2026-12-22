'use strict';
// Liste de suivi des joueurs (maquette A de Léo, 14/12/2026) : n'importe quel joueur du Monde, rangé dans une catégorie
// (Cibles, Jeunes, À vendre, Adversaires), avec son dernier mouvement.
//
// Trois sources, une seule liste affichée :
//  - S.listeSuivi (ce module, créée au premier épinglage) : joueurs épinglés depuis l'étoile de n'importe quel écran ;
//  - S.manager.watch : l'ancienne étoile du Recrutement (commande manager_recruitment_watch, inchangée) ;
//  - S.interclubSuivis : l'étoile du Marché entre clubs (commande interclub_follow, inchangée).
// Les deux anciennes listes ne sont pas converties : elles sont lues telles quelles (catégorie « Cibles » par défaut), et
// un relevé, après chaque commande qui peut toucher les clubs, les « adopte » (entrée sans `ep`) pour tenir leur journal ;
// une entrée adoptée disparaît d'elle-même quand son étoile d'origine est retirée. Une carrière sans suivi n'écrit rien.
//
// Dernier mouvement (S.listeSuivi.entries[].mv) : relevé par comparaison avec l'état noté la fois d'avant (club, fin de
// contrat, blessure, libre, retraite) ; un seul mouvement gardé, le plus lourd. Aucun tirage de hasard, aucune horloge :
// même état, même résultat ; le relevé est rejoué avec les commandes du journal.
//
// Départ du circuit (14/12/2026, version B de Léo) : un joueur suivi qui n'est plus nulle part (retraite, départ à l'étranger,
// sortie du marché des libres, quelle qu'en soit la raison) sort proprement des trois sources ; le responsable du recrutement
// écrit UNE lettre (club-mail.cjs, type depart_suivi) avec une carte par joueur parti au même relevé. Les cartes viennent de
// `fiche`, relevée à chaque passage tant que le joueur existe (il n'existe plus au moment du départ). Marque de journal
// `departSuivi` : sans elle (rejeu d'un ancien journal), ni fiche, ni lettre, ni sortie de la liste, comme avant. Une entrée
// déjà marquée « parti » avant cette règle (ligne fantôme d'une ancienne sauvegarde) sort sans lettre : aucune lettre rétroactive.
//
// Sauvegarde : S.listeSuivi = {version:1, entries:[{id, nom, cat, ep, since:[saison, semaine],
//  snap:{club:int|null, fin:int|null, bl:int, lib:bool, parti:bool}, mv:null|{k, s, w, d},
//  fiche?:{s:saison, pos, age, niv:number|null, look:{portraitIndex, …}}}]}.
// Projection : clubLife.listeSuivi = {available, max, ids, rows:[…]} ; la lettre « Niv. » reste celle du staff
// (niveau-calcule.cjs, masquée en mode « fourchette » comme partout).
const files=Object.freeze([]),commands=Object.freeze(['suivi_epingler','suivi_retirer']);
function factory(){
 const VERSION=1,MAX=60;
 const CATS=Object.freeze(['cibles','jeunes','a_vendre','adversaires']);
 const MOUVEMENTS=Object.freeze(['ajoute','transfert','libre','retraite','prolonge','blesse','retabli']);
 const obj=x=>!!x&&typeof x==='object'&&!Array.isArray(x);
 const int=(x,a,b)=>Number.isSafeInteger(x)&&x>=a&&x<=b;
 const shape=(x,keys)=>obj(x)&&Object.keys(x).length===keys.length&&Object.keys(x).every(k=>keys.includes(k));
 const check=(ok,m)=>{if(!ok)throw Error('Liste de suivi : '+m+'.');};
 const etat=()=>typeof S==='undefined'?null:S;
 const monde=s=>!!s&&typeof CDWorldCareer!=='undefined'&&CDWorldCareer.active(s)&&!!s.clubs?.[s.club];
 const semaine=s=>s.worldMode?.week??s.franceMode?.week??s.round??0;
 const idOk=id=>typeof id==='string'&&id.length>0&&id.length<=120;
 // Tous les joueurs du Monde par identifiant : [joueur, club|null]. Libres et marché : sans club.
 function annuaire(s){
  const m=new Map();
  for(const c of s.clubs||[])for(const p of c.players||[])m.set(p.id,[p,c]);
  for(const p of [...(s.economy?.freeAgents||[]),...(s.market||[])])if(!m.has(p.id))m.set(p.id,[p,null]);
  return m;
 }
 const ancienDepart=()=>globalThis.nativeAncienDepartSuivi===true;
 const LOOK=Object.freeze(['appearanceBankVersion','appearanceId','appearanceAge','appearanceBuild','sourcePlayerId','portraitPath']);
 const semainesBlessure=p=>{const n=Number(p?.injury);return Number.isFinite(n)&&n>0?Math.max(1,Math.ceil(n)):0;};
 const releve=(p,c)=>({club:c?c.id:null,fin:Number.isSafeInteger(p?.contractEnd)?p.contractEnd:null,bl:semainesBlessure(p),lib:!c,parti:false});
 const ancien=s=>(Array.isArray(s.manager?.watch)?s.manager.watch:[]).filter(idOk);
 const marche=s=>(Array.isArray(s.interclubSuivis)?s.interclubSuivis:[]).filter(idOk);
 // Joueurs suivis par l'une des trois sources, dans l'ordre : épinglés, ancienne étoile du Recrutement, Marché entre clubs.
 const identifiants=s=>{const vivants=new Set([...ancien(s),...marche(s)]);return [...new Set([...(s.listeSuivi?.entries||[]).filter(e=>e.ep||vivants.has(e.id)).map(e=>e.id),...vivants])];};
 function niveau(p){
  if(typeof CDNiveauCalcule==='undefined'||!CDNiveauCalcule||S.qualitesJoueurs?.mode==='fourchette')return null;
  if(p.roleId&&typeof niveauMatch==='function')return Math.round(niveauMatch(p)*10)/10;
  try{const q=typeof recrueNiveauJoueur==='function'?recrueNiveauJoueur(p):CDNiveauCalcule.niveauJoueur(p);return q&&Number.isFinite(q.niveau)?Math.round(q.niveau*10)/10:null;}catch(e){return null;}
 }
 // Ce que la carte du courrier montre d'un joueur : poste, âge, Niveau du staff (null masqué en mode « fourchette »), visage
 // (mêmes champs que la fiche : indice de portrait puis apparence). Relevé tant que le joueur existe.
 function fiche(p,s){
  let h=2166136261;for(const ch of p.id){h^=ch.charCodeAt(0);h=Math.imul(h,16777619);}
  const natif=/^p\d+-(\d+)-\d+$/.exec(p.id),look={portraitIndex:natif?Number(natif[1])%32:(h>>>0)%32};
  for(const k of LOOK)if(p[k]!==undefined&&p[k]!==null)look[k]=p[k];
  return {s:s.season,pos:String(p.pos||''),age:Number.isFinite(p.age)?Math.round(p.age):0,niv:niveau(p),look};
 }
 // Carte d'un joueur parti : l'âge suit les saisons écoulées depuis le dernier relevé.
 function carte(e,s){
  const f=e.fiche||null;
  return {id:e.id,name:e.nom,pos:f?f.pos:'',age:f&&f.age>0?f.age+Math.max(0,s.season-f.s):0,niveau:f?f.niv:null,look:f?JSON.parse(JSON.stringify(f.look)):{}};
 }
 function oublier(s,ids){
  const out=new Set(ids);
  if(s.listeSuivi)s.listeSuivi.entries=s.listeSuivi.entries.filter(e=>!out.has(e.id));
  if(s.manager&&Array.isArray(s.manager.watch))s.manager.watch=s.manager.watch.filter(id=>!out.has(id));
  if(Array.isArray(s.interclubSuivis))s.interclubSuivis=s.interclubSuivis.filter(id=>!out.has(id));
 }
 function mouvementEntre(avant,apres,nomClub){
  if(avant.parti)return null;
  if(apres.parti)return {k:'retraite',d:''};
  if(apres.lib&&!avant.lib)return {k:'libre',d:''};
  if(apres.club!==null&&apres.club!==avant.club)return {k:'transfert',d:nomClub(apres.club)};
  if(apres.fin!==null&&avant.fin!==null&&apres.fin>avant.fin)return {k:'prolonge',d:String(apres.fin)};
  if(apres.bl>0&&avant.bl===0)return {k:'blesse',d:String(apres.bl)};
  if(apres.bl===0&&avant.bl>0)return {k:'retabli',d:''};
  return null;
 }
 const textes={ajoute:()=>'Ajouté au suivi',transfert:d=>d?'Rejoint '+d:'Transféré',libre:()=>'Libre',retraite:()=>'Retraité',prolonge:d=>'Prolongé '+d,blesse:d=>'Blessé '+d+' sem.',retabli:()=>'Rétabli'};
 const tons={ajoute:'vert',transfert:'or',libre:'or',retraite:'rouge',prolonge:'vert',blesse:'rouge',retabli:'vert'};
 // Relevé après une commande : adopte les anciennes étoiles, retire les adoptées dont l'étoile a été retirée, note le
 // dernier mouvement de chaque joueur suivi. N'écrit rien sans joueur suivi.
 function observer(s){
  if(!s||!s.clubs||!monde(s))return false;
  const ids=identifiants(s);
  if(!ids.length&&!s.listeSuivi?.entries?.length)return false;
  const dir=annuaire(s),nom=id=>s.clubs[id]?.name||'';
  const vivants=new Set([...ancien(s),...marche(s)]);
  let liste=s.listeSuivi,change=false;
  if(liste){
   const garde=liste.entries.filter(e=>e.ep||vivants.has(e.id));
   if(garde.length!==liste.entries.length){liste.entries=garde;change=true;}
  }
  for(const id of ids){
   if(liste?.entries.some(e=>e.id===id))continue;
   if((liste?.entries.length||0)>=MAX)break;
   const hit=dir.get(id);if(!hit)continue;
   liste=s.listeSuivi=liste||{version:VERSION,entries:[]};
   liste.entries.push({id,nom:hit[0].name,cat:'cibles',ep:false,since:[s.season,semaine(s)],snap:releve(hit[0],hit[1]),mv:null,...(ancienDepart()?{}:{fiche:fiche(hit[0],s)})});change=true;
  }
  const nouveau=!ancienDepart(),partis=[],fantomes=[];
  if(nouveau)for(const id of ids)if(!dir.has(id)&&!liste?.entries.some(e=>e.id===id))fantomes.push(id);
  if(!liste){if(fantomes.length){oublier(s,fantomes);return true;}return false;}
  for(const e of liste.entries){
   const hit=dir.get(e.id),apres=hit?releve(hit[0],hit[1]):{...e.snap,parti:true};
   if(nouveau){
    // Ligne fantôme d'avant la règle : elle sort sans lettre. Joueur disparu à ce relevé : lettre, puis sortie.
    if(e.snap.parti){fantomes.push(e.id);continue;}
    if(!hit){partis.push(e);continue;}
    const f=fiche(hit[0],s);
    if(JSON.stringify(f)!==JSON.stringify(e.fiche)){e.fiche=f;change=true;}
   }
   const mv=mouvementEntre(e.snap,apres,nom);
   if(mv){e.mv={k:mv.k,s:s.season,w:semaine(s),d:mv.d};change=true;}
   if(JSON.stringify(apres)!==JSON.stringify(e.snap)){e.snap=apres;change=true;}
  }
  if(fantomes.length){oublier(s,fantomes);change=true;}
  if(partis.length){
   // Une seule lettre pour tous ceux qui partent au même relevé. Sans date de courrier valable, ils restent (relevé suivant).
   const courrier=typeof nativeSystems!=='undefined'?nativeSystems.domain('clubMail'):null;
   // Faux : pas encore de date de courrier, les joueurs restent suivis. Sans courrier possible (sélection seule, cadence
   // hebdomadaire d'avant), ils sortent sans lettre : jamais de ligne fantôme.
   const ecrit=s.national?.role?.club===false||!courrier||typeof courrier.deposerDeparts!=='function'?null:courrier.deposerDeparts(s,partis.map(e=>carte(e,s)));
   if(ecrit!==false){oublier(s,partis.map(e=>e.id));change=true;}
  }
  return change;
 }
 function validate(s){
  if(!s||s.listeSuivi===undefined)return true;
  const l=s.listeSuivi;
  check(shape(l,['version','entries'])&&l.version===VERSION&&Array.isArray(l.entries)&&l.entries.length<=MAX,'schéma ou limite de '+MAX+' joueurs invalide');
  const vus=new Set();
  for(const e of l.entries){
   check(shape(e,e.fiche===undefined?['id','nom','cat','ep','since','snap','mv']:['id','nom','cat','ep','since','snap','mv','fiche'])&&idOk(e.id)&&!vus.has(e.id)&&typeof e.nom==='string'&&e.nom.length<=120&&CATS.includes(e.cat)&&typeof e.ep==='boolean','entrée invalide ou répétée');vus.add(e.id);
   check(Array.isArray(e.since)&&e.since.length===2&&int(e.since[0],1,9999)&&int(e.since[1],0,200),'date d\'ajout invalide');
   check(shape(e.snap,['club','fin','bl','lib','parti'])&&(e.snap.club===null||int(e.snap.club,0,s.clubs?.length??100000))&&(e.snap.fin===null||int(e.snap.fin,0,9999))&&int(e.snap.bl,0,1000)&&typeof e.snap.lib==='boolean'&&typeof e.snap.parti==='boolean','état noté invalide');
   check(e.fiche===undefined||(shape(e.fiche,['s','pos','age','niv','look'])&&int(e.fiche.s,1,9999)&&typeof e.fiche.pos==='string'&&e.fiche.pos.length<=40&&int(e.fiche.age,0,80)&&(e.fiche.niv===null||Number.isFinite(e.fiche.niv))&&obj(e.fiche.look)&&Object.keys(e.fiche.look).length<=8&&Object.values(e.fiche.look).every(v=>typeof v==='number'?Number.isFinite(v):typeof v==='string'&&v.length<=300)),'fiche du joueur invalide');
   check(e.mv===null||shape(e.mv,['k','s','w','d'])&&MOUVEMENTS.includes(e.mv.k)&&int(e.mv.s,1,9999)&&int(e.mv.w,0,200)&&typeof e.mv.d==='string'&&e.mv.d.length<=120,'dernier mouvement invalide');
  }
  return true;
 }
 function ligne(s,id,e,dir){
  const hit=dir.get(id),p=hit?.[0],c=hit?.[1]||null,since=e?.since||null;
  const m=e?.mv||null,mv=m?{k:m.k,texte:textes[m.k](m.d),ton:tons[m.k],season:m.s,week:m.w}:null;
  const source=e?.ep?'epingle':ancien(s).includes(id)?'recrutement':marche(s).includes(id)?'marche':'epingle';
  if(!p)return {id,name:e?.nom||'',available:false,categorie:e?.cat||'cibles',source,mouvement:mv||{k:'retraite',texte:textes.retraite(''),ton:'rouge',season:s.season,week:semaine(s)},since};
  const own=!!c&&c.id===s.club;
  // Drapeau : même source que la fiche (player-facts.cjs), code seul.
  let drapeau=null;try{if(typeof nativeFacts!=='undefined')drapeau=nativeFacts.project(p.id,undefined,p)?.flagCode??null;}catch(e){drapeau=null;}
  return {id,name:p.name,available:true,pos:p.pos,family:p.fam,age:p.age,clubId:c?c.id:null,club:c?c.name:'',own,libre:!c,...(drapeau?{playerFacts:{flagCode:drapeau}}:{}),contractEnd:Number.isSafeInteger(p.contractEnd)?p.contractEnd:null,blesse:semainesBlessure(p),...(niveau(p)!==null?{niveauCalcule:{niveau:niveau(p)}}:{}),categorie:e?.cat||'cibles',source,mouvement:mv,since};
 }
 function project(){
  const s=etat();
  const base={available:false,max:MAX,ids:[],rows:[],categories:CATS.slice()};
  if(!s||!monde(s))return base;
  base.available=true;
  const ids=identifiants(s);
  if(!ids.length)return base;
  const dir=annuaire(s),entrees=new Map((s.listeSuivi?.entries||[]).map(e=>[e.id,e]));
  base.ids=ids.slice();
  base.rows=ids.slice(0,MAX).map(id=>ligne(s,id,entrees.get(id),dir));
  return base;
 }
 function execute(command,p){
  const s=etat();
  check(!!s&&monde(s),'aucune carrière Monde');
  check(command==='suivi_epingler'||command==='suivi_retirer','commande inconnue');
  if(command==='suivi_retirer'){
   check(shape(p,['playerId'])&&idOk(p.playerId),'joueur invalide');
   const avant=identifiants(s).length;
   if(s.listeSuivi)s.listeSuivi.entries=s.listeSuivi.entries.filter(e=>e.id!==p.playerId);
   if(s.manager&&Array.isArray(s.manager.watch))s.manager.watch=s.manager.watch.filter(id=>id!==p.playerId);
   if(Array.isArray(s.interclubSuivis))s.interclubSuivis=s.interclubSuivis.filter(id=>id!==p.playerId);
   return {listeSuivi:{playerId:p.playerId,suivi:false,retire:identifiants(s).length<avant}};
  }
  check(shape(p,['playerId','categorie'])&&idOk(p.playerId)&&CATS.includes(p.categorie),'joueur ou catégorie invalide');
  const dir=annuaire(s),hit=dir.get(p.playerId);
  check(!!hit,'joueur introuvable');
  const deja=identifiants(s).includes(p.playerId);
  check(deja||identifiants(s).length<MAX,MAX+' joueurs suivis au plus');
  const liste=s.listeSuivi=s.listeSuivi||{version:VERSION,entries:[]};
  const prec=liste.entries.find(e=>e.id===p.playerId);
  if(prec){prec.cat=p.categorie;prec.ep=true;}
  else liste.entries.push({id:p.playerId,nom:hit[0].name,cat:p.categorie,ep:true,since:[s.season,semaine(s)],snap:releve(hit[0],hit[1]),mv:{k:'ajoute',s:s.season,w:semaine(s),d:''},...(ancienDepart()?{}:{fiche:fiche(hit[0],s)})});
  // Un joueur d'un autre club allume aussi l'étoile du Marché entre clubs (même liste de lecture, 60 au plus).
  if(hit[1]&&hit[1].id!==s.club){
   const m=Array.isArray(s.interclubSuivis)?s.interclubSuivis:[];
   if(!m.includes(p.playerId)&&m.length<MAX)s.interclubSuivis=[...m,p.playerId];
  }
  return {listeSuivi:{playerId:p.playerId,suivi:true,categorie:p.categorie}};
 }
 return {project,execute,validate,installHooks:()=>true,observe(){return observer(etat());},observer,CATS};
}
module.exports={files,commands,factory};
