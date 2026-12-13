'use strict';
// Rubrique facultative `boards` des packs d'identités des clubs. Le jeu de base
// donne au président et au directeur sportif un nom inventé (générateur de noms du
// staff) ; la sauvegarde ne reçoit jamais les noms du pack : ils sont appliqués
// à l'affichage, comme ceux des joueurs, du staff, des clubs et de la presse.
// coach-<club> désigne l'entraîneur de départ même sans membre du staff correspondant.
// Les traits des directions restent ceux du jeu ; une version future de la
// rubrique pourra les préciser (champ refusé tant qu'il n'est pas défini).
const completion=require('./staff-completion.cjs');
const staff=require('./staff.cjs');
const nomsNationalite=require('./noms-nationalite.cjs');
// Même instance que la VM pour les dirigeants (noms réservés du jeu de base) ; nation donnée par le club ci-dessous.
let noms=null;

const ID=/^(pres|ds|coach)-(0|[1-9]\d{0,2})$/;
const MAX_NAME=80;
const object=v=>v!==null&&typeof v==='object'&&!Array.isArray(v);
function ensure(ok,message){if(!ok)throw Error('Fichier refusé : '+message);}

// Texte brut : ni balise, ni balisage, ni adresse.
function label(value,what){
 ensure(typeof value==='string'&&value===value.trim()&&value.length>0&&value.length<=MAX_NAME
  &&!/[<>[\]{}\\\x00-\x1f\x7f]/u.test(value)&&!/[a-z][a-z0-9+.-]*:\/\/|www\./iu.test(value),'directions : '+what+' invalide.');
 return value.normalize('NFC');
}
function clubOf(id,database){
 const m=ID.exec(id);if(!m)return null;
 const clubId=Number(m[2]);return database.clubs.find(c=>c.id===clubId)||null;
}
// Nom inventé du jeu de base : même formule que le moteur (club-directions.cjs).
function baseName(id,database){
 const club=clubOf(id,database);if(!club)return null;
 if(id.startsWith('coach-'))return null; // Ce nom vient du staff de la carrière.
 return completion.profile('board:'+id,{function:'teamManager',country:club.country||'FR'}).name;
}
// Nom inventé des carrières créées après le 07/12/2026 (noms du pays du club, club-directions.cjs).
function baseNameNation(id,database){
 const club=clubOf(id,database);if(!club||id.startsWith('coach-'))return null;
 noms??=nomsNationalite({[club.id]:nomsNationalite.nationDuClubRegistre(club)},null,nomsNationalite.reservesDeBase());
 return noms.nom(nomsNationalite.nationDuClubRegistre(club),'board:'+id,null,'bureau');
}
function coachMember(database,clubId,staffId){
 const club=staff.forDatabase(database.id).referenceRegistry.clubs.find(c=>c.id===clubId);
 return club?.members.find(p=>p.id===staffId);
}
function designation(id,fields,database,resolvePortrait){
 const club=clubOf(id,database);
 ensure(!!club,'directions : identifiant de club inconnu.');
 if(object(fields)&&Object.hasOwn(fields,'portrait')){
  ensure(id.startsWith('coach-')&&staff.isWorld(database.id)&&Object.hasOwn(fields,'name')&&!Object.hasOwn(fields,'staffId'),
   'directions : portrait réservé à un entraîneur désigné par son nom.');
  ensure(Object.keys(fields).length===2,'directions : champ non autorisé.');
  return {name:label(fields.name,'nom'),portrait:resolvePortrait(fields.portrait)};
 }
 ensure(object(fields)&&Object.keys(fields).length===1,'directions : fournir uniquement un nom ou un identifiant de staff.');
 if(Object.hasOwn(fields,'name'))return {name:label(fields.name,'nom')};
 ensure(id.startsWith('coach-')&&Object.hasOwn(fields,'staffId')&&staff.isWorld(database.id),'directions : champ non autorisé.');
 ensure(coachMember(database,club.id,fields.staffId),'directions : identifiant de staff inconnu pour le club '+club.id+'.');
 return {staffId:fields.staffId};
}
function ingest(raw,database,assets,referenced){
 ensure(Array.isArray(raw)&&raw.length>0&&raw.length<=2*database.clubs.length,'directions : liste invalide.');
 const resolvePortrait=id=>{
  ensure(assets?.has(id),'directions : portrait inconnu.');
  referenced.add(id);
  return assets.get(id);
 };
 const out=Object.create(null);
 for(const item of raw){
  ensure(object(item)&&Object.hasOwn(item,'id')&&typeof item.id==='string','directions : identifiant requis.');
  const {id,...fields}=item;
  ensure(!Object.hasOwn(out,id),'directions : identifiant dupliqué.');
  out[id]=designation(id,fields,database,resolvePortrait);
 }
 return {boards:{...out},counts:{boards:Object.keys(out).length}};
}
function validateInstalled(boards,database){
 ensure(object(boards)&&Object.keys(boards).length>0,'directions installées invalides.');
 const installedPortrait=file=>{
  ensure(typeof file==='string'&&/^[0-9a-f]{64}\.(png|jpg|webp)$/.test(file),'directions : portrait installé invalide.');
  return file;
 };
 for(const [id,item]of Object.entries(boards))designation(id,item,database,installedPortrait);
 return boards;
}
// Paires (nom de base, nom du pack) pour la projection d'affichage.
function replacements(boards,database,parNation=false){
 if(!boards)return [];
 // Nom de base selon la carrière : tiré au pays du club pour une carrière créée après le 07/12/2026, sinon d'origine.
 return Object.entries(boards).map(([id,item])=>[parNation?baseNameNation(id,database):baseName(id,database),item.name]).filter(([from])=>from);
}
// Conversion du fichier de collecte des directions réelles (dépôt privé de
// données, `pack/directions.json`, format `rugby-legacy-directions-reelles`
// version 1 : { clubs: [{ clubId, president:{name,role,…}, directeurSportif:
// {name,role,…}, entraineur:{…} }] }) vers la rubrique `boards` du manifeste.
// Seuls `name` du président et du directeur sportif passent ; rôle, source,
// date et `cree` restent dans le fichier de collecte. Le producteur peut ajouter
// une désignation coach-<club> à la liste obtenue.
function fromDirections(file){
 ensure(object(file)&&file.format==='rugby-legacy-directions-reelles'&&file.version===1&&Array.isArray(file.clubs),'directions : fichier de collecte inconnu.');
 const out=[];
 for(const c of file.clubs){
  ensure(object(c)&&Number.isInteger(c.clubId)&&c.clubId>=0,'directions : club sans identifiant.');
  for(const [prefix,key]of [['pres','president'],['ds','directeurSportif']]){
   const name=c[key]?.name;if(typeof name==='string'&&name.trim())out.push({id:prefix+'-'+c.clubId,name:name.trim()});
  }
 }
 return out;
}
module.exports={ingest,validateInstalled,replacements,baseName,coachMember,fromDirections,ID,MAX_NAME};
