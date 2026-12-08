'use strict';
const fs=require('node:fs'),path=require('node:path');
const registry=require('./staff-registry.json');
const worldRegistry=require('./world-staff-registry.json');
const completion=require('./staff-completion.cjs');
// Présentation des fonctions : d'anciennes sauvegardes ont recopié des intitulés d'un registre antérieur, propres à une
// organisation. Leurs données restent intactes (validation et rejeu identiques) ; seul l'affichage est remplacé, partout où
// le moteur les recopie (fiches, avis, courriers, phrases). Les intitulés d'origine sont reconnus par leur empreinte, jamais
// écrits en clair ici : [longueur, empreinte des 4 premiers caractères, empreinte entière, fonction affichée], en minuscules.
const ANTERIEURS=[
 [50,3871160139,5434250,'Responsable de la détection – Entraîneur adjoint'],
 [87,3871160139,1836684292,'Entraîneur adjoint – Responsable des rucks et attitudes au contact'],
 [25,1990897139,3155326580,'PERFORMANCE ANALYST'],
 [40,3972229236,2856767310,'Defence and Transition Coach'],
 [30,845761475,2673197433,'Head of the Academy'],
 [42,3972229236,2139498981,'Skills and Transition Coach'],
 [24,845761475,2345227980,'Head Coach'],
 [28,3972229236,2828755952,'Attack Coach'],
 [34,3203418485,1420436253,'Personal Development Manager'],
 [30,3661505062,1580967029,'Player Development Manager'],
 [45,502224585,2356097025,'Assistant Strength & Conditioning Coach'],
 [48,502224585,178449098,'Assistant Strength & Conditioning Coach'],
 [46,502224585,3054050532,'Assistant Strength & Conditioning Coach'],
 [23,502224585,2931122856,'Assistant Analyst'],
];
const fnv=x=>{let n=2166136261;for(let i=0;i<x.length;i++)n=Math.imul(n^x.charCodeAt(i),16777619);return n>>>0;};
const plis=x=>x.toLowerCase().replace(/’/g,"'");
const signature=(ancien,affiche)=>{const t=plis(ancien);return [t.length,fnv(t.slice(0,4)),fnv(t),affiche];};
let debuts=null,connus=0,court=0;
// Les mêmes libellés reviennent à chaque commande : résultat gardé par texte court.
const memo=new Map();
function indexer(){
 debuts=new Map();memo.clear();connus=ANTERIEURS.length;court=Math.min(...ANTERIEURS.map(e=>e[0]));
 for(const e of [...ANTERIEURS].sort((a,b)=>b[0]-a[0])){if(!debuts.has(e[1]))debuts.set(e[1],[]);debuts.get(e[1]).push(e);}
}
// Remplace chaque intitulé d'origine trouvé en début de mot, seul ou dans une phrase.
function roleAffiche(texte){
 if(typeof texte!=='string')return texte;
 if(connus!==ANTERIEURS.length)indexer();
 if(texte.length<court)return texte;
 if(texte.length>200)return remplacer(texte);
 let sortie=memo.get(texte);
 if(sortie===undefined){if(memo.size>=8192)memo.clear();memo.set(texte,sortie=remplacer(texte));}
 return sortie;
}
function remplacer(texte){
 const t=plis(texte);if(t.length!==texte.length)return texte;
 let sortie='',fait=0;
 for(let i=0;i<=t.length-court;i++){
  if(i>0&&t[i-1]!==t[i-1].toUpperCase())continue;
  const e=debuts.get(fnv(t.slice(i,i+4)))?.find(e=>i+e[0]<=t.length&&fnv(t.slice(i,i+e[0]))===e[2]);
  if(!e)continue;
  const trouve=texte.slice(i,i+e[0]);
  sortie+=texte.slice(fait,i)+(trouve===trouve.toLowerCase()?e[3].toLowerCase():e[3]);
  fait=i+e[0];i=fait-1;
 }
 return fait?sortie+texte.slice(fait):texte;
}
// Une branche d'une réponse du moteur, sur place. L'export de la carrière (texte de sauvegarde) n'est jamais touché.
function presenterAnciens(valeur){
 if(!valeur||typeof valeur!=='object')return valeur;
 for(const cle of Object.keys(valeur)){
  const v=valeur[cle];
  if(typeof v==='string'){if(cle==='exportText')continue;const w=roleAffiche(v);if(w!==v)valeur[cle]=w;}
  else if(v&&typeof v==='object')presenterAnciens(v);
 }
 return valeur;
}
function presenterRoles(model){for(const team of model.staff?.teams||[])for(const p of team.members||[]){if(p.roleLabel!==undefined)p.roleLabel=roleAffiche(p.roleLabel);if(p.role!==undefined)p.role=roleAffiche(p.role);}return model;}
// Branches d'une réponse qui recopient une fonction hors des fiches du staff (déjà présentées par applyCareerPresentation).
const BRANCHES_MODELE=['live','tactics','decisions','lastReport','news'];
const BRANCHES_CLUB=['clubMail','conversationsStaff','conversations','conversationsGroupe','discussionJoueur','staffServices','sceneInvitations','matchTalks','clubMeetings','staffMentoring','performanceAnalysis','testsPhysiques','santeLisible','conseilJeu','avantMatch','matchArrets','weekProgram','reprise','preseason','clubSupport','clubStrategy','managerCareer','press'];
function presenterReponse(reponse){
 const modele=reponse?.model;
 for(const cle of BRANCHES_MODELE)presenterAnciens(modele?.[cle]);
 for(const cle of BRANCHES_CLUB)presenterAnciens(modele?.clubLife?.[cle]);
 presenterAnciens(reponse?.progress);presenterAnciens(reponse?.stop);
 return reponse;
}
// Textes de la carrière qui ont pu recopier une fonction : fiches enregistrées, lots du directeur sportif, courriers qui les
// résument. Évalué dans la VM ; null sans carrière.
const TEXTES_ENREGISTRES='S?[...new Set((S.staffCareer?.people??[]).flat().map(p=>p.roleLabel))].concat((S.manager?.staffDesk?.lots??[]).flatMap(l=>[...l.prolonges,...l.departs,...l.recrues].map(x=>x.role)),(S.clubMail?.mails??[]).map(m=>m.vars?.resume).filter(Boolean)):null';
const concernee=textes=>textes.some(t=>roleAffiche(t)!==t);
const COMMON_ID='rugby-common-2026-10-31-v1';
const WORLD_ID='rugby-world-2026-11-08-v1';
const PACIFIC_ID='rugby-world-2026-11-09-pacific-v2';
const JAPAN_ID='rugby-world-2026-11-09-japan-v3';
const NATIONALE_ID='rugby-world-2026-11-09-nationale-v4';
const CHAMP_ID='rugby-world-2026-11-09-champ-v5';
const collectIds=r=>new Set(r.clubs.flatMap(c=>c.members.map(p=>p.id)));
const worldIds=collectIds(worldRegistry);
const ids=collectIds(registry);
const extension=path.join(__dirname,'world-pacific-staff-extension.json');
let pacificRegistry=null,pacificIds=null;
if(fs.existsSync(extension)){
 const delta=JSON.parse(fs.readFileSync(extension,'utf8'));
 const used=new Set(worldIds);
 const valid=(yes,label)=>{if(!yes)throw Error('Registre de staff Pacifique invalide : '+label+'.');};
 valid(delta?.baseId===WORLD_ID&&delta.databaseId===PACIFIC_ID&&Array.isArray(delta.clubs)&&delta.clubs.length===10,'édition');
 for(const [i,c] of delta.clubs.entries()){
  valid(c?.id===58+i&&Array.isArray(c.members)&&c.members.length>0,'club');
  for(const p of c.members){
   valid(p?.clubId===c.id&&typeof p.id==='string'&&p.id.length<=100&&!used.has(p.id)&&typeof p.name==='string'&&typeof p.role==='string','identité');
   used.add(p.id);
  }
 }
 pacificRegistry={...worldRegistry,observedAt:delta.observedAt,clubs:worldRegistry.clubs.concat(delta.clubs)};
 pacificIds=used;
}
const japanExtension=path.join(__dirname,'world-japan-staff-extension.json');
let japanRegistry=null,japanIds=null;
if(fs.existsSync(japanExtension)){
 const delta=JSON.parse(fs.readFileSync(japanExtension,'utf8')),used=new Set(pacificIds);
 const valid=(yes,label)=>{if(!yes)throw Error('Registre de staff Japon invalide : '+label+'.');};
 valid(pacificRegistry&&delta?.baseId===PACIFIC_ID&&delta.databaseId===JAPAN_ID&&Array.isArray(delta.clubs)&&delta.clubs.length===20,'édition');
 for(const [i,c] of delta.clubs.entries()){
  valid(c?.id===68+i&&Array.isArray(c.members)&&c.members.length>0,'club');
  for(const p of c.members){
   valid(p?.clubId===c.id&&typeof p.id==='string'&&p.id.startsWith('world:staff:jlo:')&&p.id.length<=100&&!used.has(p.id)&&typeof p.name==='string'&&typeof p.role==='string','identité');
   used.add(p.id);
  }
 }
 japanRegistry={...pacificRegistry,observedAt:delta.observedAt,clubs:pacificRegistry.clubs.concat(delta.clubs)};
 japanIds=used;
}
const nationaleExtension=path.join(__dirname,'world-nationale-staff-extension.json');
let nationaleRegistry=null,nationaleIds=null;
if(fs.existsSync(nationaleExtension)){
 const delta=JSON.parse(fs.readFileSync(nationaleExtension,'utf8')),used=new Set(japanIds);
 const valid=(yes,label)=>{if(!yes)throw Error('Registre de staff de la Division fédérale française invalide : '+label+'.');};
 valid(japanRegistry&&delta?.baseId===JAPAN_ID&&delta.databaseId===NATIONALE_ID&&Array.isArray(delta.clubs)&&delta.clubs.length===14,'édition');
 for(const [i,c] of delta.clubs.entries()){
  valid(c?.id===88+i&&Array.isArray(c.members)&&c.members.length>0,'club');
  for(const p of c.members){
   valid(p?.clubId===c.id&&typeof p.id==='string'&&p.id.startsWith('world:staff:nat:')&&p.id.length<=100&&!used.has(p.id)&&typeof p.name==='string'&&typeof p.role==='string','identité');
   used.add(p.id);
  }
 }
 nationaleRegistry={...japanRegistry,observedAt:delta.observedAt,clubs:japanRegistry.clubs.concat(delta.clubs)};
 nationaleIds=used;
}
const champExtension=path.join(__dirname,'world-champ-staff-extension.json');
let champRegistry=null,champIds=null;
if(fs.existsSync(champExtension)){
 const delta=JSON.parse(fs.readFileSync(champExtension,'utf8')),used=new Set(nationaleIds);
 const valid=(yes,label)=>{if(!yes)throw Error('Registre de staff de la Division d’accession anglaise invalide : '+label+'.');};
 valid(nationaleRegistry&&delta?.baseId===NATIONALE_ID&&delta.databaseId===CHAMP_ID&&Array.isArray(delta.clubs)&&delta.clubs.length===14,'édition');
 for(const [i,c] of delta.clubs.entries()){
  valid(c?.id===102+i&&Array.isArray(c.members)&&c.members.length>0,'club');
  for(const p of c.members){
   valid(p?.clubId===c.id&&typeof p.id==='string'&&p.id.startsWith('world:staff:champ:')&&p.id.length<=100&&!used.has(p.id)&&typeof p.name==='string'&&typeof p.role==='string','identité');
   used.add(p.id);
  }
 }
 champRegistry={...nationaleRegistry,observedAt:delta.observedAt,clubs:nationaleRegistry.clubs.concat(delta.clubs)};
 champIds=used;
}
const isWorld=id=>[WORLD_ID,PACIFIC_ID,JAPAN_ID,NATIONALE_ID,CHAMP_ID].includes(id);
function referenceForDatabase(id){
 if(id===WORLD_ID)return {registry:worldRegistry,ids:worldIds};
 if(id===CHAMP_ID){
  if(!champRegistry)throw Error('Registre de staff de la Division d’accession anglaise indisponible.');
  return {registry:champRegistry,ids:champIds};
 }
 if(id===NATIONALE_ID){
  if(!nationaleRegistry)throw Error('Registre de staff de la Division fédérale française indisponible.');
  return {registry:nationaleRegistry,ids:nationaleIds};
 }
 if(id===JAPAN_ID){
  if(!japanRegistry)throw Error('Registre de staff Japon indisponible.');
  return {registry:japanRegistry,ids:japanIds};
 }
 if(id===PACIFIC_ID){
  if(!pacificRegistry)throw Error('Registre de staff Pacifique indisponible.');
  return {registry:pacificRegistry,ids:pacificIds};
 }
 return {registry,ids};
}
const completed=new Map();
function forDatabase(id){
 const key=isWorld(id)?id:COMMON_ID;
 if(!completed.has(key)){
  const selected=referenceForDatabase(key),fields=c=>({id:c.id,base:c.base,country:c.country});
  let clubs=require('./world-registry.json').clubs.map(fields);
  const additions=[[PACIFIC_ID,'world-pacific-extension.json'],[JAPAN_ID,'world-japan-extension.json'],[NATIONALE_ID,'world-nationale-extension.json'],[CHAMP_ID,'world-champ-extension.json']];
  for(const [edition,file] of additions){if(!isWorld(key)||key===WORLD_ID)break;clubs=clubs.concat(require('./'+file).clubs.map(fields));if(edition===key)break;}
  clubs=clubs.slice(0,selected.registry.clubs.length);
  completed.set(key,{registry:completion.completeRegistry({databaseId:key,clubs,registry:selected.registry}),referenceRegistry:selected.registry,ids:selected.ids});
 }
 return completed.get(key);
}
function project(model){
 const mode=model.meta?.mode,id=model.meta?.database?.id,selected=mode==='world'?forDatabase(id??WORLD_ID).registry:mode==='common'?forDatabase(COMMON_ID).registry:null;
 const career=model.clubLife?.staffCareer;
 if(career?.active&&Array.isArray(career.teams))return presenterRoles({...model,staff:{version:career.version,observedAt:null,teams:career.teams.map(c=>({...c,name:model.meta.catalogue.find(x=>x.id===c.id)?.name||'Club '+c.id,members:c.members.map(p=>({...p,personState:'career',portraitStatus:p.portraitStatus??'anonymous',identityStatus:p.identityStatus??'base'}))})),notice:career.notice||'Encadrement de carrière : contrats et passages de saison suivis. Aucun bonus sportif ni salaire ajouté au budget.'}});
 const teams=selected?selected.clubs.map(c=>({id:c.id,name:model.meta.catalogue.find(x=>x.id===c.id)?.name||'Club '+c.id,members:c.members.map(p=>/^\s*directeur sportif\s*$/i.test(String(p.roleLabel??p.role??''))?{...p,roleLabel:'Responsable du recrutement'}:{...p})})):[];
 return presenterRoles({...model,staff:{version:registry.version,observedAt:[PACIFIC_ID,JAPAN_ID,NATIONALE_ID,CHAMP_ID].includes(id)?selected.observedAt:registry.observedAt,teams,notice:'Retrouve les membres du staff et leurs fonctions. Les anciens membres restent consultables dans les archives.'}});
}
function applyCareerPresentation(model){
 for(const list of [model.clubLife?.staffEmployment?.own,model.clubLife?.staffEmployment?.candidates])for(const p of list||[])if(p&&typeof p.roleLabel==='string')p.roleLabel=roleAffiche(p.roleLabel);
 for(const avis of Object.values(model.tactics?.roles?.avis||{}))if(avis&&typeof avis.roleLabel==='string')avis.roleLabel=roleAffiche(avis.roleLabel);
 const career=model.clubLife?.staffCareer;if(!career?.active)return model;
 const person=p=>{if(p&&typeof p.roleLabel==='string')p.roleLabel=roleAffiche(p.roleLabel);const identity=p?.identity;if(!identity)return;p.personState='career';for(const key of ['name','portraitPath','portraitStatus','identityStatus'])if(identity[key]!==undefined)p[key]=identity[key];if(identity.role!==undefined)p.roleLabel=roleAffiche(identity.role);if(p.portraitStatus===undefined)p.portraitStatus='anonymous';};
 for(const team of model.staff?.teams||[])for(const p of team.members)person(p);
 for(const team of career.teams||[])for(const p of team.members)person(p);
 for(const list of [career.candidates,career.market])for(const p of list||[])person(p);
 return model;
}
module.exports={project,applyCareerPresentation,presenterAnciens,presenterReponse,TEXTES_ENREGISTRES,concernee,anterieurs:ANTERIEURS,signature,ids,registry,worldIds,worldRegistry,isWorld,forDatabase};
