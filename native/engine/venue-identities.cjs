'use strict';
// Rubrique facultative `venues` des packs d'identités : enceintes sans club
// (terrains neutres, finales, sélections, stades secondaires), par identifiant
// stable `venue:…` du registre public venue-identities.json. Le jeu de base y
// donne un nom inventé ; le pack remet un nom et, s'il le veut, une photo
// créditée. La sauvegarde ne reçoit jamais ces noms : ils sont appliqués à
// l'affichage, comme ceux des clubs, des joueurs et de la presse.
const path=require('node:path');
const photos=require('./venue-media.cjs');

const ID=/^venue:[a-z0-9][a-z0-9-]{0,62}$/;
const MAX_NAME=120;
const object=v=>v!==null&&typeof v==='object'&&!Array.isArray(v);
function ensure(ok,message){if(!ok)throw Error('Pack refusé : '+message);}

// Nom d'enceinte : texte brut, ni balise, ni balisage, ni adresse.
function label(value,what){
 ensure(typeof value==='string'&&value===value.trim()&&value.length>0&&value.length<=MAX_NAME
  &&!/[<>[\]{}\\\x00-\x1f\x7f]/u.test(value)&&!/[a-z][a-z0-9+.-]*:\/\/|www\./iu.test(value),'lieux : '+what+' invalide.');
 return value.normalize('NFC');
}

// Registre de base : identifiant → nom inventé affiché par le jeu public.
// Noms uniques, et aucun n'est contenu dans un autre (remplacement par texte).
function catalogue(registry){
 ensure(object(registry)&&registry.schema==='rl27-venue-identities-v1'&&object(registry.venues)&&Object.keys(registry).length===2,'lieux : registre de base invalide.');
 const venues=new Map();
 for(const [id,baseName]of Object.entries(registry.venues)){
  ensure(ID.test(id),'lieux : identifiant de base invalide.');
  venues.set(id,label(baseName,'nom de base'));
 }
 const names=[...venues.values()];
 ensure(new Set(names).size===names.length,'lieux : nom de base dupliqué.');
 for(const a of names)for(const b of names)ensure(a===b||!b.includes(a),'lieux : nom de base contenu dans un autre.');
 return Object.freeze({venues});
}
let fallback=null;
function defaultCatalogue(){return fallback||(fallback=catalogue(require('./venue-identities.json')));}

// Manifeste importé : `venues`, liste de { id, name?, photo? }, au moins l'un
// des deux. La photo suit exactement les contrôles des photos de stade des
// clubs (venue-media.cjs), sauf le crédit seul admis ici : elle exige un pack atlas (schéma v3 ou v4).
function ingest(raw,cat,photoAssets,referenced){
 ensure(Array.isArray(raw)&&raw.length>0&&raw.length<=cat.venues.size,'lieux : liste invalide.');
 const out=Object.create(null);let named=0,pictured=0;
 for(const item of raw){
  ensure(object(item)&&Object.keys(item).every(k=>['id','name','photo'].includes(k)),'lieux : champ non autorisé.');
  ensure(typeof item.id==='string'&&cat.venues.has(item.id)&&!Object.hasOwn(out,item.id),'lieux : identifiant inconnu ou dupliqué.');
  ensure(item.name!==undefined||item.photo!==undefined,'lieux : identité vide.');
  const entry={};
  if(item.name!==undefined){entry.name=label(item.name,'nom');named++;}
  if(item.photo!==undefined){
   ensure(photoAssets,'lieux : photo réservée aux packs atlas.');
   entry.photo=photos.ingest({stadium:item.photo},photoAssets,referenced,{creditSeul:true}).stadium;pictured++;
  }
  out[item.id]=entry;
 }
 return {venues:{...out},counts:{venues:Object.keys(out).length,venueNames:named,venuePhotos:pictured}};
}

// Pack déjà installé : même contrôle, sur la forme normalisée.
function validateInstalled(venues,cat){
 ensure(object(venues)&&Object.keys(venues).length>0,'lieux installés invalides.');
 for(const [id,item]of Object.entries(venues)){
  ensure(cat.venues.has(id)&&object(item)&&Object.keys(item).length>0&&Object.keys(item).every(k=>['name','photo'].includes(k)),'lieu installé inconnu.');
  if(item.name!==undefined)label(item.name,'nom installé');
  if(item.photo!==undefined)photos.validateInstalled({stadium:item.photo},{creditSeul:true});
 }
 return venues;
}

function* files(venues){for(const item of Object.values(venues||{}))if(item.photo?.file)yield item.photo.file;}

// Paires (nom de base, nom du pack) pour la projection d'affichage.
function replacements(venues,cat){
 if(!venues)return [];
 const pairs=[];
 for(const [id,item]of Object.entries(venues))if(item.name&&cat.venues.has(id))pairs.push([cat.venues.get(id),item.name]);
 return pairs;
}

// Présentation : par identifiant, nom affiché et photo (chemin absolu + crédit).
function presentation(venues,cat,folder){
 const out={};
 for(const [id,baseName]of cat.venues){
  const item=venues?.[id];if(!item)continue;
  const row={id,name:item.name||baseName};
  if(item.photo){const {file,...text}=item.photo;row.photo={...text,path:path.join(folder,file)};}
  out[id]=row;
 }
 return out;
}

// Lieu de base cité par une chaîne `venue` : nom exact, ou « Nom · Ville ».
function idOf(venue,cat){
 if(typeof venue!=='string')return null;
 for(const [id,baseName]of cat.venues)if(venue===baseName||venue.startsWith(baseName+' · '))return id;
 return null;
}

module.exports={catalogue,defaultCatalogue,ingest,validateInstalled,files,replacements,presentation,idOf,ID,MAX_NAME};
