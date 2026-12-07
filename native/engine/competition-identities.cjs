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

// Pack `cd-identity-pack-v5` : en plus des championnats de clubs, il peut renommer les internationales (sauf les trois
// libellés génériques), les compétitions de jeunes, l'équipe invitée de la tournée (`lions`) et le trophée (`trophy`).
const GENERIQUES=['amical','test-matches','tournee-ete'];
const HORS_CLUBS=Object.freeze([...Object.keys(EXTRA).filter(id=>!GENERIQUES.includes(id)),...Object.keys(YOUTH),'lions','trophy']);
// Article facultatif d'une entrée v5 : formes « de », sujet et « à » écrites devant le nom.
const FORMES={'du':['du ','le ','au '],'de la':['de la ','la ','à la '],'de l’':['de l’','l’','à l’']};
const ARTICLES=Object.freeze(Object.keys(FORMES));
const etendu=pack=>pack?.meta?.competitionIdentityVersion===2;
const sansArticle=nom=>nom.replace(/^(?:Le |La |L’)/u,'');
const majuscule=texte=>texte.charAt(0).toUpperCase()+texte.slice(1);
const echappe=texte=>texte.replace(/[.*+?^${}()|[\]\\]/g,'\\$&');
function nomDeBase(id){
 return nameOf(id)??(id==='trophy'?TROPHY.name:Object.hasOwn(TEAMS,id)?TEAMS[id]:undefined);
}
function articleDeBase(nom){
 if(/^Élite(?:\s|$)/u.test(nom))return 'de l’';
 if(/^(?:Ligue|Division|Coupe|Conférence|Tournée|Sélection|Semaine)(?:\s|$)/u.test(nom))return 'de la';
 if(/^(?:Le|Championnat|Circuit|Tournoi|Trophée|Mondial|Barrage|Grand)(?:\s|$)/u.test(nom))return 'du';
}

// Identités visuelles des compétitions hors championnats de clubs (internationales et match amical).
// Un pack v5 donne son nom et son logo ; la couleur reste celle du jeu.
function extras(pack){
 const custom=id=>etendu(pack)?pack.competitions?.[id]:undefined;
 const result=Object.fromEntries(Object.entries(EXTRA).map(([id,row])=>{
  const c=custom(id),out={name:c?.name??row[0],shortName:c?.shortName??c?.name??row[1],color:row[2],logo:id};
  if(c?.logo)out.logoPath=path.join(pack.folder,c.logo);
  return [id,out];
 }));
 // Jeunes, équipe invitée et trophée : publiés seulement quand le pack les renomme.
 for(const id of HORS_CLUBS){
  const c=Object.hasOwn(EXTRA,id)?undefined:custom(id);
  if(c)result[id]={name:c.name,shortName:c.shortName??c.name,...(c.logo?{logoPath:path.join(pack.folder,c.logo)}:{})};
 }
 return result;
}

// Tous les ids portant une couleur et un logo (clubs, internationaux, amical).
function allIds(){return [...Object.keys(BASE),...Object.keys(EXTRA)];}

function baseName(id){
 return Object.hasOwn(BASE,id)?BASE[id][0]:undefined;
}

function deChampionnat(nom,article){
 if(article)return FORMES[article][0]+sansArticle(nom);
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

// Ids qu'un pack peut renommer ; `v5` ajoute ceux qui ne sont pas des championnats de clubs.
function allowedPack(database,v5){
 const result=allowed(database);
 if(v5)for(const id of HORS_CLUBS)result.add(id);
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

// Noms complets de base (tables ci-dessus et nom du registre de l'édition) → nom fourni par le pack.
// Les noms courts ne sont pas remplacés : trop génériques pour un remplacement dans du texte libre.
function replacements(database,pack){
 const result=new Map(),formes=new Map(),renommes=[],v5=etendu(pack);
 for(const id of allowedPack(database,v5)){
  const entry=pack?.competitions?.[id],name=entry?.name;
  if(typeof name!=='string'||!name)continue;
  const sources=new Set([nomDeBase(id)]);
  for(const row of database.leagues||[])if(row.id===id&&typeof row.name==='string'&&row.name)sources.add(row.name);
  for(const from of sources){
   if(from!==name)result.set(from,name);
   if(!v5)continue;
   renommes.push(from);
   // « du / de la / de l’ » devant le nom : seulement si le pack donne un article, ou pour un nom en « Le … ».
   const le=/^Le /u.test(from),source=articleDeBase(from);
   const cible=entry.article??(le?(/^La /u.test(name)?'de la':/^L’/u.test(name)?'de l’':'du'):undefined);
   if(source&&cible)FORMES[source].forEach((prefix,i)=>{
    const avant=prefix+sansArticle(from),apres=FORMES[cible][i]+sansArticle(name);
    formes.set(avant,apres);formes.set(majuscule(avant),majuscule(apres));
   });
   // Le trophée se cite aussi sans article (« un troisième … ») : son nom court n'a rien de générique.
   if(id==='trophy')formes.set(TROPHY.short,entry.shortName??sansArticle(name));
  }
 }
 if(!v5)return [...result];
 // Un nom de base qui en contient un renommé (l'équipe U20 d'un tournoi…) mais n'est pas renommé reste intact :
 // plus long, il passe avant dans le remplacement.
 const gardes=new Map(),prefixes=['',...Object.values(FORMES).flat().flatMap(p=>[p,majuscule(p)])];
 const connus=[...Object.values(BASE).map(row=>row[0]),...Object.values(EXTRA).map(row=>row[0]),...Object.values(YOUTH),...Object.values(TEAMS),TROPHY.name];
 for(const nom of connus){
  if(renommes.includes(nom)||!renommes.some(from=>nom.includes(from)))continue;
  for(const prefix of prefixes)gardes.set(prefix+nom,prefix+nom);
 }
 return [...new Map([...gardes,...formes,...result])];
}

// Pack v5 : remplace les seuls noms de compétitions dans une donnée composée hors du parcours du modèle (catalogues
// de création, ajouts après la projection). Rend une copie ; `null` sans pack v5. Exemple : renamer(base,pack)?.(vue).
function renamer(database,pack){
 const pairs=new Map(etendu(pack)?replacements(database,pack):[]);
 if(!pairs.size)return null;
 const pattern=new RegExp([...pairs.keys()].sort((a,b)=>b.length-a.length).map(echappe).join('|'),'gu');
 const walk=value=>{
  if(typeof value==='string')return value.replace(pattern,s=>pairs.get(s));
  if(!value||typeof value!=='object'||value[Symbol.for('cd.sectionSentinel')])return value;
  if(Array.isArray(value))return value.map(walk);
  return Object.fromEntries(Object.entries(value).map(([key,item])=>[key,walk(item)]));
 };
 return walk;
}

function apply(model,identities,pack){
 // Internationaux et match amical : toujours présents, jamais écrasés par une compétition de club.
 model.meta.competitionIdentities={...extras(pack),...identities};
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

module.exports={extras,allIds,allowed,allowedPack,presentation,apply,replacements,renamer,ARTICLES,HORS_CLUBS,baseName,deChampionnat,nameOf,shortOf,YOUTH,TEAMS,TROPHY,QUOTAS,ORGS};
