'use strict';
// Schéma `cd-identity-pack-v5` : un pack renomme aussi les internationales, les compétitions de jeunes, l'équipe invitée
// de la tournée et le trophée. À l'affichage seulement : ni la sauvegarde ni le journal ne changent.
// Tous les noms de ce pack sont inventés.
const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path'),os=require('node:os'),crypto=require('node:crypto');
const media=require('../native/engine/media-packs.cjs'),identities=require('../native/engine/competition-identities.cjs');
const champ=require('../native/engine/world-pacific-registry.cjs');
const {ouvrir,creer}=require('./helpers/carriere-monde.cjs');
const root=fs.mkdtempSync(path.join(os.tmpdir(),'cd-pack-v5-'));

function archive(manifest,extra=[]){
 const items=[['pack.json',Buffer.from(JSON.stringify(manifest))],...extra];let offset=0;const blocks=[],central=[];
 for(const [name,data]of items){const n=Buffer.from(name),l=Buffer.alloc(30),c=Buffer.alloc(46),crc=media.crc32(data);l.writeUInt32LE(0x04034b50);l.writeUInt16LE(20,4);l.writeUInt16LE(0x800,6);l.writeUInt32LE(crc,14);l.writeUInt32LE(data.length,18);l.writeUInt32LE(data.length,22);l.writeUInt16LE(n.length,26);c.writeUInt32LE(0x02014b50);c.writeUInt16LE(20,4);c.writeUInt16LE(20,6);c.writeUInt16LE(0x800,8);c.writeUInt32LE(crc,16);c.writeUInt32LE(data.length,20);c.writeUInt32LE(data.length,24);c.writeUInt16LE(n.length,28);c.writeUInt32LE(offset,42);blocks.push(l,n,data);central.push(c,n);offset+=30+n.length+data.length;}
 const cd=Buffer.concat(central),end=Buffer.alloc(22);end.writeUInt32LE(0x06054b50);end.writeUInt16LE(items.length,8);end.writeUInt16LE(items.length,10);end.writeUInt32LE(cd.length,12);end.writeUInt32LE(offset,16);
 const file=path.join(root,crypto.randomUUID()+'.zip');fs.writeFileSync(file,Buffer.concat([...blocks,cd,end]));return file;
}
const rename=(database,competitions,version=2)=>new Map(identities.replacements(database,{meta:{competitionIdentityVersion:version},competitions}));
const applique=(map,texte)=>{const keys=[...map.keys()].sort((a,b)=>b.length-a.length).map(s=>s.replace(/[.*+?^${}()|[\]\\]/g,'\\$&'));return keys.length?texte.replace(new RegExp(keys.join('|'),'gu'),s=>map.get(s)):texte;};
const tournoi=identities.nameOf('six-nations'),tournoiJeunes=identities.nameOf('u20-six-nations'),pacifique=identities.nameOf('srp');

// 1. Table de remplacement.
{
 const database={leagues:[{id:'srp',name:pacifique}]};
 // v4 : comme avant, un seul remplacement (le nom contenu dans un nom de jeunes le suit toujours).
 assert.deepEqual(identities.replacements(database,{meta:{competitionIdentityVersion:1},competitions:{srp:{name:'Ligue des Vagues'}}}),[[pacifique,'Ligue des Vagues']]);
 const seul=rename(database,{'six-nations':{name:'Joutes des Clochers'},srp:{name:'Ligue des Vagues'}});
 assert.equal(applique(seul,tournoi+' 2027'),'Joutes des Clochers 2027','nom suivi de son année');
 assert.equal(applique(seul,tournoiJeunes+' · vainqueur du '+tournoiJeunes),tournoiJeunes+' · vainqueur du '+tournoiJeunes,'nom plus long non renommé : intact');
 assert.equal(applique(seul,identities.nameOf('nz-su20')),identities.nameOf('nz-su20'),'championnat renommé : la compétition de jeunes reste intacte');
 const deux=rename(database,{'six-nations':{name:'Joutes des Clochers',article:'de la'},'u20-six-nations':{name:'Joutes des Cadets'}});
 assert.equal(applique(deux,tournoiJeunes+' et '+tournoi),'Joutes des Cadets et Joutes des Clochers');
 assert.equal(applique(deux,'Vainqueur du '+tournoi+', inscrit au '+tournoi+'. Le '+tournoi+' arrive.'),'Vainqueur de la Joutes des Clochers, inscrit à la Joutes des Clochers. La Joutes des Clochers arrive.','article du pack');
 assert.equal(applique(deux,'Finale du '+identities.nameOf('u18-six-nations')),'Finale du '+identities.nameOf('u18-six-nations'));
 // Trophée : « Le … » en titre, dans la phrase, et sans article.
 const trophee=rename(database,{trophy:{name:'La Vasque des Moulins',shortName:'Vasque des Moulins'}});
 assert.equal(applique(trophee,identities.TROPHY.name+' · champion'),'La Vasque des Moulins · champion');
 assert.equal(applique(trophee,'la finale du '+identities.TROPHY.short+', puis un troisième '+identities.TROPHY.short),'la finale de la Vasque des Moulins, puis un troisième Vasque des Moulins');
 // Noms courts génériques jamais remplacés ; sans pack : rien.
 assert.equal(applique(deux,identities.shortOf('six-nations')+' contre Sud'),identities.shortOf('six-nations')+' contre Sud');
 assert.deepEqual(identities.replacements(database,null),[]);
 assert.equal(identities.renamer(database,null),null);
 assert.equal(identities.renamer(database,{meta:{competitionIdentityVersion:1},competitions:{srp:{name:'Ligue des Vagues'}}}),null);
 assert.equal(identities.deChampionnat('Ligue des Vagues'),'de la Ligue des Vagues');
 assert.equal(identities.deChampionnat('Grand Prix des Vagues','du'),'du Grand Prix des Vagues');
 assert.deepEqual(identities.extras({meta:{competitionIdentityVersion:1},competitions:{srp:{name:'Ligue des Vagues'}}}),identities.extras(),'pack v4 : identités internationales inchangées');
}

// 2. Manifeste : schéma, refus.
const registry=(()=>{const dossier=path.join(__dirname,'..','native','engine'),lire=n=>require(path.join(dossier,n));return champ.extendChampRegistry(champ.extendNationaleRegistry(champ.extendJapanRegistry(champ.extendWorldRegistry(lire('world-registry.json'),lire('world-pacific-extension.json')),lire('world-japan-extension.json')),lire('world-nationale-extension.json')),lire('world-champ-extension.json'));})();
const png=Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhWpLjwAAAABJRU5ErkJggg==','base64');
const base={schema:'cd-identity-pack-v5',id:'noms-v5',name:'Noms de test',version:'1',databaseId:registry.id,rightsStatus:'test-local',clubs:[],players:[],staff:[],assets:[],competitions:[]};
const NOMS={
 'six-nations':'Joutes des Clochers','nations-championship':'Grand Parcours des Phares','nations-cup':'Rencontres des Cimes',
 'greatest-rivalry':'La Querelle des Falaises','rugby-world-cup':'Rendez-vous des Méridiens','u20-six-nations':'Joutes des Cadets',
 lions:'Les Voyageurs du Brouillard',trophy:'La Vasque des Moulins',champions:'Couronne des Estuaires',
};
{
 const tous={...base,competitions:identities.HORS_CLUBS.map((id,i)=>({id,name:'Épreuve inventée '+i}))};
 const meta=media.analyse(archive(tous),registry).meta;
 assert.equal(meta.competitionIdentityVersion,2);assert.equal(meta.counts.competitions,identities.HORS_CLUBS.length);
 assert.ok(['six-nations','lions','trophy','u20-trophy','fr-crabos'].every(id=>identities.HORS_CLUBS.includes(id)));
 for(const id of ['amical','test-matches','tournee-ete','inconnue'])assert.throws(()=>media.analyse(archive({...base,competitions:[{id,name:'Épreuve inventée'}]}),registry),/compétition inconnue/,id);
 assert.throws(()=>media.analyse(archive({...base,schema:'cd-identity-pack-v4',competitions:[{id:'six-nations',name:'Épreuve inventée'}]}),registry),/compétition inconnue/,'v4 : championnats de clubs seulement');
 assert.throws(()=>media.analyse(archive({...base,schema:'cd-identity-pack-v4',competitions:[{id:'prem',name:'Épreuve inventée',article:'du'}]}),registry),/champ non autorisé/,'v4 : pas d’article');
 assert.throws(()=>media.analyse(archive({...base,competitions:[{id:'prem',name:'Épreuve inventée',article:'des'}]}),registry),/article de compétition invalide/);
 const v4=media.analyse(archive({...base,schema:'cd-identity-pack-v4',competitions:[{id:'prem',name:'Épreuve inventée'}]}),registry).meta;
 assert.equal(v4.competitionIdentityVersion,1,'v4 inchangé');
}

// Intitulé de staff qui abrégeait une vraie compétition : présenté sans l’abréviation, donnée du registre intacte.
{
 const staff=require('../native/engine/staff.cjs'),membre='staff:67:0538a1475ac7f8dd';
 const brut=staff.forDatabase(registry.id).registry.clubs.flatMap(c=>c.members).find(p=>p.id===membre);
 const vu=staff.project({meta:{mode:'world',database:{id:registry.id},catalogue:[]}}).staff.teams.flatMap(t=>t.members).find(p=>p.id===membre);
 assert.equal(vu.role,'Assistant Strength & Conditioning Coach');
 assert.notEqual(brut.role,vu.role,'registre non modifié');
}

// 3. Carrière réelle, comparée à sa jumelle sans pack.
const jeu=ouvrir({dataDir:path.join(root,'profil'),journal:true}),jumelle=ouvrir({dataDir:path.join(root,'jumelle'),journal:true});
const sansPacks=m=>{const {packs,...reste}=m;return JSON.parse(JSON.stringify(reste));};
const etat=j=>{const doc=JSON.parse(j.call('export').meta.exportText);delete doc.state.identityPack;return doc.state;};
try{
 const mode='world-champ';
 let avant=creer(jeu,2),temoin=creer(jumelle,2);
 assert.ok(avant.epcrPreparation?.competitionName,'club engagé en coupe');
 const manifest={...base,assets:[{id:'logo',path:'logo.png',sha256:crypto.createHash('sha256').update(png).digest('hex'),bytes:png.length}],
  competitions:Object.entries(NOMS).map(([id,name])=>({id,name,...(id==='six-nations'?{shortName:'Clochers',logo:'logo'}:{}),...(id==='champions'?{article:'de la'}:{})}))};
 const zip=archive(manifest,[['logo.png',png]]);
 const preview=jeu.call('pack_inspect',{path:zip,mode}).packs.preview;
 jeu.call('pack_install',{path:zip,digest:preview.digest,mode});
 jeu.call('pack_select',{id:preview.id,scope:'creation',mode});
 let m=jeu.regler(jeu.call('pack_select',{id:preview.id,scope:'career',mode}));
 assert.equal(m.packs.career,preview.id,'pack installé et relu');
 // Les catalogues des autres éditions restent au jeu de base : ce pack ne vaut que pour la sienne.
 const texte=JSON.stringify({...m,meta:{...m.meta,worldCatalogue:null,legacyCatalogue:null,pacificCatalogue:null,japanCatalogue:null,nationaleCatalogue:null,creationCompetitions:m.meta.creationCompetitions[mode]}});
 for(const [id,nom]of Object.entries(NOMS)){
  const ancien=identities.nameOf(id)??(id==='lions'?identities.TEAMS.lions:identities.TROPHY.short);
  if(id==='u20-six-nations')continue;
  assert.ok(!texte.includes(ancien),'nom de base encore lisible : '+ancien);
 }
 assert.ok(m.international.editions.some(e=>e.name==='Joutes des Clochers 2027'),'édition « <nom> <année> »');
 assert.ok(m.international.availability.seasonWindows.some(w=>w.competition==='Grand Parcours des Phares 2026'),'fenêtres de la saison');
 assert.equal(m.international.teamNames.BIL,'Les Voyageurs du Brouillard','équipe invitée');
 assert.ok(m.meta.catalogue.some(c=>c.history?.bio?.includes('Vasque des Moulins')),'trophée dans les histoires de clubs');
 assert.equal(m.epcrPreparation.competitionName,'Couronne des Estuaires','ajout après la projection');
 const six=m.meta.competitionIdentities['six-nations'],couleur=identities.extras()['six-nations'].color;
 assert.deepEqual([six.name,six.shortName,six.color,six.logo],['Joutes des Clochers','Clochers',couleur,'six-nations']);
 assert.ok(six.logoPath&&fs.existsSync(six.logoPath),'logo du pack');
 assert.equal(m.meta.competitionIdentities['rugby-world-cup'].shortName,'Rendez-vous des Méridiens');
 assert.equal(m.meta.competitionIdentities['u20-six-nations'].name,'Joutes des Cadets');
 // La carrière avance comme sa jumelle : mêmes états, aucun nom du pack dans la sauvegarde ni le journal.
 for(let n=0;n<4;n++){m=jeu.regler(jeu.call('advance_day',{fromDate:m.meta.calendarToday}));temoin=jumelle.regler(jumelle.call('advance_day',{fromDate:temoin.meta.calendarToday}));}
 assert.deepEqual(etat(jeu),etat(jumelle),'état identique avec et sans pack');
 const ecrits=['profil','jumelle'].map(d=>fs.readdirSync(path.join(root,d)).filter(f=>/\.(json|jsonl)$/.test(f)).map(f=>fs.readFileSync(path.join(root,d,f),'utf8')).join('\n'));
 for(const nom of Object.values(NOMS))assert.ok(!ecrits[0].includes(nom),'sauvegarde ou journal avec un nom du pack : '+nom);
 // Retour au jeu de base : même modèle que la jumelle.
 jeu.call('pack_select',{id:'base',scope:'creation',mode});
 m=jeu.regler(jeu.call('pack_select',{id:'base',scope:'career',mode}));
 const retour=jeu.call('snapshot'),reference=jumelle.call('snapshot');
 for(const cle of ['international','calendar','leagues','epcrPreparation'])assert.deepEqual(retour[cle],reference[cle],'sans pack : '+cle);
 for(const cle of ['competitionIdentities','creationCompetitions','catalogue','champCatalogue','continuePlan'])assert.deepEqual(sansPacks(retour).meta[cle],sansPacks(reference).meta[cle],'sans pack : meta.'+cle);
 console.log('pack-noms-competitions-v5 PASS');
}finally{jeu.fermer();jumelle.fermer();fs.rmSync(root,{recursive:true,force:true});}
