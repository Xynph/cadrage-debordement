'use strict';
// Compétitions en couleur avec leur logo : une seule source (native/engine/competition-identities.cjs, lot C1 du 05/12/2026).
// Chaque compétition connue du monde (clubs, internationales, match amical) a une couleur et un logo qui existe ;
// un logo de pack d'identité garde la priorité ; la carrière Monde transmet le tout à Godot (meta.competitionIdentities).
const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path'),os=require('node:os');
const identities=require('../native/engine/competition-identities.cjs');
const {FAMILY_IDS}=require('../native/engine/international-tests.cjs');
const ART=path.join(__dirname,'..','native','godot','art','competitions');

// Ids connus du monde : championnats, coupes et barrages de clubs + familles internationales + match amical.
const CONNUS=[
 'elite','accession','nationale','prem','champ','urc','srp','jlo-d1','jlo-d2','champions','challenge','access','access-nationale','jlo-d1-d2',
 'six-nations','nations-championship','rugby-championship','rugby-world-cup','tournee-ete',...FAMILY_IDS,'amical'];

function verifier(id,ligne){
 assert.match(String(ligne?.color),/^#[0-9a-f]{6}$/,`${id} : couleur`);
 assert.ok(ligne.logo,`${id} : logo`);
 const fichier=path.join(ART,ligne.logo+'.png');
 assert.ok(fs.existsSync(fichier),`${id} : fichier de logo ${ligne.logo}.png absent`);
 const png=fs.readFileSync(fichier);
 assert.equal(png.subarray(1,4).toString(),'PNG',`${id} : PNG valide`);
 assert.equal(png.readUInt32BE(16),128,`${id} : largeur 128`);
 assert.equal(png.readUInt32BE(20),128,`${id} : hauteur 128`);
 assert.equal(png[25],6,`${id} : fond transparent (RGBA)`);
}

// 1. Table du moteur : tout id connu a couleur et logo, teintes toutes différentes.
{
 const ligues=['elite','accession','nationale','prem','champ','urc','srp','jlo-d1','jlo-d2'].map(id=>({id}));
 const table={...identities.presentation({leagues:ligues},null),...identities.extras()};
 for(const id of new Set(CONNUS))verifier(id,table[id]);
 assert.equal(identities.allIds().length,26,'26 compétitions dans la source (14 de clubs, 11 internationales, amical)');
 const couleurs=identities.allIds().map(id=>table[id].color);
 assert.equal(new Set(couleurs).size,couleurs.length,'chaque compétition a sa propre couleur');
 assert.equal(table.amical.color,'#f08a3c');assert.equal(table.elite.color,'#5b9bd5');assert.equal(table['six-nations'].logo,'six-nations');
}

// 2. Pack d'identité : son logo reste prioritaire, couleur et logo du jeu restent présents pour le repli.
{
 const pack={folder:'/pack',competitions:{elite:{name:'Ligue des Brumes',logo:'logos/brumes.png'}}};
 const ligne=identities.presentation({leagues:[{id:'elite'}]},pack).elite;
 assert.equal(ligne.name,'Ligue des Brumes');
 assert.ok(ligne.logoPath.endsWith('brumes.png'),'logoPath du pack gardé');
 assert.equal(ligne.color,'#5b9bd5');assert.equal(ligne.logo,'elite');
}

// 3. Carrière Monde : tout ce que Godot lit dans meta.competitionIdentities porte couleur et logo.
const {ouvrir,creer}=require('./helpers/carriere-monde.cjs');
const racine=fs.mkdtempSync(path.join(os.tmpdir(),'rl27-couleurs-logos-'));
const jeu=ouvrir({dataDir:path.join(racine,'profil'),seed:4242});
try{
 const m=creer(jeu,102);
 const lues=m.meta.competitionIdentities;
 for(const id of ['amical',...FAMILY_IDS,'six-nations','rugby-world-cup','champ','champions'])verifier(id,lues[id]);
 for(const [id,ligne] of Object.entries(lues))verifier(id,ligne);
 for(const ligue of m.leagues){
  assert.equal(ligue.color,lues[ligue.id].color,`${ligue.id} : la ligue du modèle reprend la couleur de la source`);
 }
 for(const id of new Set((m.calendar||[]).map(x=>x.competitionId).filter(Boolean)))verifier(id,lues[id]);
}finally{
 fs.rmSync(racine,{recursive:true,force:true});
 setImmediate(()=>process.exit(process.exitCode||0));
}
console.log('competitions-couleurs-logos : OK');
