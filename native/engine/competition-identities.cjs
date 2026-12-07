'use strict';
const path=require('node:path');
const FORMATS=require('./competition-formats.json');

const BASE={
 elite:['Élite française','Élite','#5b9bd5'],
 accession:['Division d’accession française','Accession','#64e1e5'],
 nationale:['Division fédérale française','Fédérale','#bccb55'],
 prem:['Élite anglaise','Élite anglaise','#e0604f'],
 champ:['Division d’accession anglaise','Accession anglaise','#c77dba'],
 urc:['Ligue intercontinentale','Intercontinentale','#4fb3a9'],
 srp:['Ligue du Pacifique','Pacifique','#a88bd6'],
 'jlo-d1':['Élite japonaise','Japon D1','#d19a2a'],
 'jlo-d2':['Division d’accession japonaise','Japon D2','#fa91ba'],
 champions:['Coupe continentale Élite','Coupe Élite','#7fbf7a'],
 challenge:['Coupe continentale Accession','Coupe Accession','#e08a73'],
 access:['Barrage d’accession','Barrage','#86c5ff'],
 'access-nationale':['Barrage Accession / Fédérale','Barrage fédéral','#aba135'],
 'jlo-d1-d2':['Barrage Japon D1 / D2','Barrage Japon','#c1beff'],
};

// Couleur (3e valeur de BASE) et logo (fichier native/godot/art/competitions/<id>.png, nommé comme l'id) :
// source unique, valeurs de la planche validée par Léo le 05/12/2026. Un logo de pack d'identité (logoPath) garde la priorité.
// Compétitions hors championnats de clubs : mêmes champs, ids sans année pour l'international (six-nations-2027 → six-nations).
const EXTRA={
 'six-nations':['Tournoi du Nord','Nord','#7f8ff0'],
 'nations-championship':['Championnat des Hémisphères','Hémisphères','#25bddc'],
 'rugby-championship':['Championnat du Sud','Sud','#bada9b'],
 'rugby-world-cup':['Mondial des Nations','Mondial','#f7d35a'],
 'nations-cup':['Coupe des Nations émergentes','Nations émergentes','#2cdab0'],
 'pacific-nations-cup':['Coupe des Îles du Pacifique','Îles du Pacifique','#38b6f2'],
 'rugby-europe-championship':['Championnat des Nations européennes','Nations européennes','#fdbf92'],
 'lions-tour':['Tournée des Îles britanniques','Îles britanniques','#e55c83'],
 'greatest-rivalry':['Le Grand Duel','Grand Duel','#eda7f5'],
 'tournee-ete':['Tournée d’été','Tournée d’été','#ffb3a0'],
 'test-matches':['Tests internationaux','Tests','#b4c0cc'],
 amical:['Match amical','Amical','#f08a3c'],
};

// Noms inventés (décision de Léo, 06/12/2026) : le jeu de base ne porte aucun nom réel de compétition ; les vrais noms
// n'existent que dans un pack privé. Tout texte visible lit ces noms ici (nameOf, shortOf, TEAMS, TROPHY, QUOTAS), jamais une chaîne en dur.
// Noms des compétitions de jeunes (ids de native/engine/youth-matches.cjs et youth-national.cjs).
const YOUTH={
 'fr-crabos':'Élite Juniors',
 'fr-crabos7':'Juniors à 7',
 'eng-nextgen':'Élite anglaise Relève U18',
 'eng-premcup':'Coupe de l’Élite anglaise',
 'eng-rosslyn':'Grand tournoi scolaire à 7',
 'rsa-craven':'Semaine des lycéens du Cap',
 'nz-su20':'Ligue du Pacifique U20',
 'aus-nextgen':'Ligue du Pacifique Relève',
 'u20-six-nations':'Tournoi du Nord U20',
 'u18-six-nations':'Tournoi du Nord U18',
 'u20-rugby-championship':'Championnat du Sud U20',
 'u20-world-championship':'Mondial U20',
 'u20-trophy':'Trophée U20',
};
// Équipe invitée de la tournée (compétition « lions-tour »), trophée des clubs français, quotas de joueurs.
const TEAMS={lions:'Sélection des Îles britanniques'};
const TROPHY={name:'Le Grand Bouclier',short:'Grand Bouclier'};
const QUOTAS={formes:'quota de joueurs formés',qualifies:'quota de joueurs qualifiés'};
// Fédérations et organismes du jeu de base (lot N2) : noms inventés, jamais les vrais sigles. `sigle` sert aux libellés courts.
const ORGS=Object.freeze({
 fr_federation:{nom:'Fédération nationale de rugby',court:'la Fédération',sigle:'FNR'},
 fr_ligue:{nom:'Ligue professionnelle de rugby',court:'la Ligue',sigle:'LPR'},
 eng_federation:{nom:'Fédération anglaise de rugby',court:'la Fédération anglaise',sigle:'FAR'},
 coupes_continentales:{nom:'Commission des coupes continentales',court:'la Commission',sigle:'CCC'}
});

// Nom complet / court d'un id de compétition (clubs, internationales, jeunes) ; undefined si inconnu.
function nameOf(id){
 if(Object.hasOwn(BASE,id))return BASE[id][0];
 if(Object.hasOwn(EXTRA,id))return EXTRA[id][0];
 if(Object.hasOwn(YOUTH,id))return YOUTH[id];
}
function shortOf(id){
 if(Object.hasOwn(BASE,id))return BASE[id][1];
 if(Object.hasOwn(EXTRA,id))return EXTRA[id][1];
 if(Object.hasOwn(YOUTH,id))return YOUTH[id];
}

// Identités visuelles des compétitions hors championnats de clubs (internationales et match amical).
function extras(){
 return Object.fromEntries(Object.entries(EXTRA).map(([id,row])=>[id,{name:row[0],shortName:row[1],color:row[2],logo:id}]));
}

// Tous les ids portant une couleur et un logo (clubs, internationaux, amical).
function allIds(){return [...Object.keys(BASE),...Object.keys(EXTRA)];}

function baseName(id){
 return Object.hasOwn(BASE,id)?BASE[id][0]:undefined;
}

function deChampionnat(nom){
 if(/^Élite(?:\s|$)/iu.test(nom))return 'de l’'+nom;
 if(/^(?:Ligue|Division|Coupe|Conférence)(?:\s|$)/iu.test(nom))return 'de la '+nom;
 if(/^(?:Championnat|Circuit|Tournoi|Trophée)(?:\s|$)/iu.test(nom))return 'du '+nom;
 // Les noms des packs ne comportent pas de métadonnée grammaticale.
 return 'du championnat « '+nom+' »';
}

function allowed(database){
 const result=new Set((database.leagues||[]).map(row=>row.id).filter(id=>Object.hasOwn(BASE,id)));
 if(database.leagues){result.add('champions');result.add('challenge');result.add('access');}
 if(result.has('nationale'))result.add('access-nationale');
 if(result.has('jlo-d2'))result.add('jlo-d1-d2');
 return result;
}

function presentation(database,pack){
 const ids=allowed(database);
 if(!database.leagues){ids.add('elite');ids.add('accession');ids.add('access');}
 return Object.fromEntries([...ids].map(id=>{
  const custom=pack?.competitions?.[id],base=BASE[id];
  const row={name:custom?.name??base[0],shortName:custom?.shortName??custom?.name??base[1],color:base[2],logo:id};
  if(custom?.logo)row.logoPath=path.join(pack.folder,custom.logo);
  // Saison de départ et format lus dans les données ; compétition absente du fichier : rien d'ajouté.
  const facts=FORMATS.competitions?.[id];
  if(facts){
   const start=Number(FORMATS.anneeDepart);
   if(Number.isInteger(start))row.startSeasonLabel=facts.saison==='civile'?String(start+1):start+'-'+(start+1);
   if(Array.isArray(facts.format)&&facts.format.length)row.formatLines=facts.format.filter(line=>typeof line==='string'&&line);
  }
  return [id,row];
 }));
}

// Noms complets de base (table ci-dessus et nom du registre de l'édition) → nom fourni par le pack.
// Les noms courts ne sont pas remplacés : trop génériques pour un remplacement dans du texte libre.
function replacements(database,pack){
 const result=[];
 for(const id of allowed(database)){
  const name=pack?.competitions?.[id]?.name;
  if(typeof name!=='string'||!name)continue;
  const sources=new Set([BASE[id][0]]);
  for(const row of database.leagues||[])if(row.id===id&&typeof row.name==='string'&&row.name)sources.add(row.name);
  for(const from of sources)if(from!==name)result.push([from,name]);
 }
 return result;
}

function apply(model,identities){
 // Internationaux et match amical : toujours présents, jamais écrasés par une compétition de club.
 model.meta.competitionIdentities={...extras(),...identities};
 const oldNames={
  'jlo-d1-d2':'Barrage Japon D1 / D2',
  'access-nationale':'Barrage Accession / Fédérale',
 };
 for(const league of model.leagues??[]){
  if(!Object.hasOwn(identities,league.id))continue;
  oldNames[league.id]=league.name;
  Object.assign(league,identities[league.id]);
 }
 for(const division of model.clubLife?.press?.journal?.divisions??[]){
  if(Object.hasOwn(identities,division.id))division.label=identities[division.id].name;
 }
 const relabel=match=>{
  const id=match.competitionId,identity=identities[id],previous=oldNames[id];
  if(identity&&typeof previous==='string'&&match.label?.startsWith(previous+' · ')){
   match.label=identity.name+match.label.slice(previous.length);
  }
 };
 for(const match of model.calendar??[])relabel(match);
 if(model.next){
  const prior=model.next.label;
  relabel(model.next);
  if(model.meta.roundLabel===prior)model.meta.roundLabel=model.next.label;
 }
}

module.exports={extras,allIds,allowed,presentation,apply,replacements,baseName,deChampionnat,nameOf,shortOf,YOUTH,TEAMS,TROPHY,QUOTAS,ORGS};
