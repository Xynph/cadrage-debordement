'use strict';
// Rubrique facultative `records` des packs d'identités : remplace des noms de
// personnes figurant dans les records et légendes d'avant carrière
// (records-historiques.json). La sauvegarde ne reçoit jamais ces noms : ils sont
// appliqués à l'affichage, comme les autres rubriques. Sans la rubrique, rien ne change.
const MAX_ENTRIES=4000;
const MAX_NAME=80;
const object=v=>v!==null&&typeof v==='object'&&!Array.isArray(v);
function ensure(ok,message){if(!ok)throw Error('Fichier refusé : '+message);}

let known=null;
// Noms de personnes du fichier : records et légendes des clubs, puis des sélections.
function baseNames(){
 if(known)return known;
 const data=require('./records-historiques.json'),set=new Set();
 const from=entry=>{
  if(!object(entry))return;
  for(const record of Object.values(entry.records||{}))if(object(record)&&typeof record.nom==='string')set.add(record.nom);
  for(const legend of entry.legendes||[])if(object(legend)&&typeof legend.nom==='string')set.add(legend.nom);
 };
 for(const group of [data.clubs,data.selections])if(object(group))for(const entry of Object.values(group))from(entry);
 return known=set;
}
function label(value){
 ensure(typeof value==='string'&&value===value.trim()&&value.length>0&&value.length<=MAX_NAME
  &&!/[<>[\]{}\\\x00-\x1f\x7f]/u.test(value)&&!/[a-z][a-z0-9+.-]*:\/\/|www\./iu.test(value),'records : nom invalide.');
 return value.normalize('NFC');
}
function entries(list,installed){
 ensure(object(list)&&Object.keys(list).length===1&&Array.isArray(list.noms),'records : rubrique invalide.');
 const rows=list.noms,names=baseNames(),seen=new Set(),out=[];
 ensure(rows.length>0&&rows.length<=MAX_ENTRIES,'records : liste invalide.');
 for(const row of rows){
  ensure(object(row)&&Object.keys(row).length===2&&Object.hasOwn(row,'de')&&Object.hasOwn(row,'vers'),'records : entrée invalide.');
  ensure(typeof row.de==='string'&&names.has(row.de),'records : nom de départ inconnu.');
  ensure(!seen.has(row.de),'records : nom dupliqué.');
  seen.add(row.de);
  out.push({de:row.de,vers:label(row.vers)});
 }
 return out;
}
function ingest(raw){
 const noms=entries(raw);
 return {records:{noms},counts:{records:noms.length}};
}
function validateInstalled(records){
 const noms=entries(records);
 ensure(noms.every((n,i)=>n.vers===records.noms[i].vers),'records installés invalides.');
 return records;
}
// Paires (nom de base, nom du pack) pour la projection d'affichage.
function replacements(records){
 if(!records)return [];
 return records.noms.filter(n=>n.de!==n.vers).map(n=>[n.de,n.vers]);
}
module.exports={ingest,validateInstalled,replacements,baseNames,MAX_ENTRIES,MAX_NAME};
