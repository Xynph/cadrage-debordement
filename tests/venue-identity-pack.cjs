'use strict';
// Rubrique facultative `venues` des packs d'identités : enceintes sans club
// (identifiant stable `venue:…`), nom et photo créditée. Aucun nom réel ici :
// les noms de base viennent du modèle de jeu à l'exécution, ceux du pack sont
// manifestement des noms de test.
const {settleClubMeetings}=require('./helpers/club-meetings.cjs');
const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path'),os=require('node:os'),crypto=require('node:crypto');
const media=require('../native/engine/media-packs.cjs'),venueIds=require('../native/engine/venue-identities.cjs');
const legacyDb=require('../dist/rugby-common-rosters.js'),{createBridge}=require('./../native/engine/worker.cjs');
const tempBase=process.env.CD_TEST_ROOT&&fs.existsSync(process.env.CD_TEST_ROOT)?process.env.CD_TEST_ROOT:os.tmpdir();
const root=fs.mkdtempSync(path.join(tempBase,'cd-venue-pack-'));let seq=0;

function archive(manifest,extra=[]){
 const items=[['pack.json',Buffer.from(JSON.stringify(manifest))],...extra];let offset=0;const blocks=[],central=[];
 for(const [name,data]of items){const n=Buffer.from(name),l=Buffer.alloc(30),c=Buffer.alloc(46),crc=media.crc32(data);l.writeUInt32LE(0x04034b50);l.writeUInt16LE(20,4);l.writeUInt16LE(0x800,6);l.writeUInt32LE(crc,14);l.writeUInt32LE(data.length,18);l.writeUInt32LE(data.length,22);l.writeUInt16LE(n.length,26);c.writeUInt32LE(0x02014b50);c.writeUInt16LE(20,4);c.writeUInt16LE(20,6);c.writeUInt16LE(0x800,8);c.writeUInt32LE(crc,16);c.writeUInt32LE(data.length,20);c.writeUInt32LE(data.length,24);c.writeUInt16LE(n.length,28);c.writeUInt32LE(offset,42);blocks.push(l,n,data);central.push(c,n);offset+=30+n.length+data.length;}
 const cd=Buffer.concat(central),end=Buffer.alloc(22);end.writeUInt32LE(0x06054b50);end.writeUInt16LE(items.length,8);end.writeUInt16LE(items.length,10);end.writeUInt32LE(cd.length,12);end.writeUInt32LE(offset,16);
 const file=path.join(root,'pack-'+(++seq)+'.zip');fs.writeFileSync(file,Buffer.concat([...blocks,cd,end]));return file;
}
// En-tête PNG minimal (IHDR) : seules les dimensions et l'empreinte sont lues.
function png(width,height){const b=Buffer.alloc(33);Buffer.from([137,80,78,71,13,10,26,10]).copy(b);b.writeUInt32BE(13,8);b.write('IHDR',12,'ascii');b.writeUInt32BE(width,16);b.writeUInt32BE(height,20);b[24]=8;b[25]=2;return b;}
const asset=(id,data,file='lieux/'+id+'.png')=>({entry:[file,data],row:{id,path:file,sha256:crypto.createHash('sha256').update(data).digest('hex'),bytes:data.length}});
const photoOk=asset('photo-lieu',png(640,320)),photoSmall=asset('photo-petite',png(200,100));
const credit={credit:'Photographe Test',source:'https://example.org/source-test',license:'https://example.org/licence-test'};

const ext=require('../native/engine/world-pacific-registry.cjs'),engineDir=path.join(__dirname,'../native/engine'),readJson=f=>{const file=path.join(engineDir,f);return fs.existsSync(file)?JSON.parse(fs.readFileSync(file,'utf8')):null;};
const pacific=ext.extendWorldRegistry(require('../native/engine/world-registry.json'),readJson('world-pacific-extension.json'));
const champ=ext.extendChampRegistry(ext.extendNationaleRegistry(ext.extendJapanRegistry(pacific,readJson('world-japan-extension.json')),readJson('world-nationale-extension.json')),readJson('world-champ-extension.json'));

// 1. Registre public : présent, valide, sans entrée réelle imposée.
{const registry=require('../native/engine/venue-identities.json');
 assert.equal(registry.schema,'rl27-venue-identities-v1');
 const cat=venueIds.defaultCatalogue();for(const id of cat.venues.keys())assert.match(id,venueIds.ID);
 const good={schema:'rl27-venue-identities-v1',venues:{'venue:test-un':'Enceinte Test Base Un','venue:test-deux':'Enceinte Test Base Deux'}};
 assert.equal(venueIds.catalogue(good).venues.size,2);
 for(const [label,bad]of [
  ['schéma',{...good,schema:'autre'}],
  ['clé en trop',{...good,notes:'x'}],
  ['identifiant',{...good,venues:{'stade-un':'Enceinte Test Base Un'}}],
  ['doublon de nom',{...good,venues:{'venue:a':'Enceinte Test Base','venue:b':'Enceinte Test Base'}}],
  ['nom contenu dans un autre',{...good,venues:{'venue:a':'Enceinte Test','venue:b':'Enceinte Test Base'}}],
  ['nom balisé',{...good,venues:{'venue:a':'<b>Enceinte Test</b>'}}],
 ])assert.throws(()=>venueIds.catalogue(bad),/^Error: Fichier refusé : /,'registre refusé : '+label);
}

// 2. Lecture du manifeste avec un registre de test.
const testCat=venueIds.catalogue({schema:'rl27-venue-identities-v1',venues:{'venue:test-un':'Enceinte Test Base Un','venue:test-deux':'Enceinte Test Base Deux','venue:test-trois':'Enceinte Test Base Trois'}});
const v4={schema:'cd-identity-pack-v4',id:'lieux-test',name:'Lieux de réception',version:'1',databaseId:champ.id,rightsStatus:'test-local',clubs:[],players:[],staff:[],competitions:[],assets:[photoOk.row]};
const rubric=[{id:'venue:test-un',name:'Enceinte Test Remise Un',photo:{asset:'photo-lieu',...credit}},{id:'venue:test-deux',name:'Enceinte Test Remise Deux'}];
const analyse=(manifest,extra=[photoOk.entry],cat=testCat)=>media.analyse(archive(manifest,extra),champ,undefined,cat);
{const meta=analyse({...v4,venues:rubric}).meta;
 assert.equal(meta.venueIdentityVersion,1);assert.equal(meta.counts.venues,2);assert.equal(meta.counts.venueNames,2);assert.equal(meta.counts.venuePhotos,1);
 const plain=analyse({...v4,assets:[],clubs:[{id:3,stadium:'Stade Test Club'}]},[]).meta;
 assert.ok(!('venueIdentityVersion' in plain)&&!('venues' in plain.counts)&&!('venuePhotos' in plain.counts),'pack sans rubrique : métadonnées inchangées');
 const photoOnly=analyse({...v4,venues:[{id:'venue:test-trois',photo:{asset:'photo-lieu',...credit}}]}).meta;
 assert.equal(photoOnly.counts.venueNames,0);assert.equal(photoOnly.counts.venuePhotos,1);
 // Registre public actuel : tout identifiant non publié est refusé.
 assert.throws(()=>media.analyse(archive({...v4,assets:[],venues:[{id:'venue:test-inconnu',name:'Enceinte Test'}]}),champ),/^Error: Fichier refusé : lieux : /);
 // Rubrique réservée aux packs Monde personnalisés.
 const legacy={schema:'cd-identity-pack-v2',id:'lieux-ancien',name:'Ancien',version:'1',databaseId:legacyDb.id,rightsStatus:'test-local',clubs:[],players:[],staff:[],assets:[],venues:[{id:'venue:test-deux',name:'Enceinte Test'}]};
 assert.throws(()=>media.analyse(archive(legacy),legacyDb,undefined,testCat),/champ non autorisé/);
 // Photo d'enceinte : exige un pack atlas (v3 ou v4).
 const v2={...v4,schema:'cd-identity-pack-v2'};delete v2.competitions;
 assert.throws(()=>analyse({...v2,venues:[rubric[0]]}),/^Error: Fichier refusé : /,'photo sans atlas');
 assert.equal(analyse({...v2,assets:[],venues:[rubric[1]]},[]).meta.counts.venues,1,'nom seul accepté hors atlas');
}
const refusals=[
 ['identifiant inconnu',r=>r.push({id:'venue:test-quatre',name:'Enceinte Test'})],
 ['identifiant prototype',r=>r.push({id:'__proto__',name:'Enceinte Test'})],
 ['identifiant de club',r=>r.push({id:3,name:'Enceinte Test'})],
 ['doublon',r=>r.push({...r[1]})],
 ['vide',r=>r.push({id:'venue:test-trois'})],
 ['HTML',r=>r[1].name='<b>Enceinte Test</b>'],
 ['lien',r=>r[1].name='https://example.org/lieu'],
 ['BBCode',r=>r[1].name='[b]Enceinte Test[/b]'],
 ['trop long',r=>r[1].name='Enceinte Test '+'x'.repeat(venueIds.MAX_NAME)],
 ['espaces',r=>r[1].name=' Enceinte Test '],
 ['champ en trop',r=>r[1].city='Ville Test'],
 ['photo sans crédit',r=>{delete r[0].photo.credit;}],
 ['source non HTTPS',r=>r[0].photo.source='http://example.org/source-test'],
 ['licence absente',r=>{delete r[0].photo.license;}],
 ['photo inconnue',r=>r[0].photo.asset='photo-absente'],
 ['photo trop petite',r=>r[0].photo.asset='photo-petite'],
 ['champ de photo en trop',r=>r[0].photo.width=640],
];
for(const [label,mutate]of refusals){const venues=structuredClone(rubric);mutate(venues);assert.throws(()=>analyse({...v4,assets:[photoOk.row,photoSmall.row],venues},[photoOk.entry,photoSmall.entry]),/^Error: Fichier refusé : /,label);}
for(const venues of [[],{},null,'Enceinte Test'])assert.throws(()=>analyse({...v4,venues}),/^Error: Fichier refusé : /,'rubrique invalide ou vide');
assert.throws(()=>analyse({...v4,assets:[],venues:[rubric[1]]},[photoOk.entry]),/fichier supplémentaire interdit|média/,'photo déclarée sans identité refusée');

// 3. Parcours réel du worker (carrière Monde). Les noms de base sont lus dans
// le calendrier : un lieu publié différent du stade du club hôte, et le stade
// principal d'un club hôte.
let b;const profile=path.join(root,'career'),mode='world-champ';
const handle=(command,payload={})=>b.handle({id:++seq,command,payload});
const good=(command,payload={})=>{const r=handle(command,payload);assert.equal(r.ok,true,command+': '+r.error);return r.model;};
const settle=m=>settleClubMeetings(m,(command,payload)=>good(command,payload));
const state=()=>JSON.parse(good('export').meta.exportText).state,withoutPack=s=>{const v=structuredClone(s);delete v.identityPack;return v;};
const SHOWN=['calendar','messages','next','clubNext','calendarMail','seasonRecap','monde','club','league','leagues','epcrPreparation','calendarPlanning'];
const shownText=m=>JSON.stringify(SHOWN.map(k=>m[k]));
try{
 b=createBridge({testVm:true,dataDir:profile,seed:4242,now:1700000000000});
 let m=settle(good('new_career',{mode,club:71}));
 const secondary=m.calendar.find(f=>typeof f.venue==='string'&&Number.isInteger(f.home?.id)&&f.venue!==f.home.stadium);
 const atHome=m.calendar.find(f=>typeof f.venue==='string'&&Number.isInteger(f.home?.id)&&!f.neutral&&f.venue===f.home.stadium&&f.home.id!==secondary?.home.id);
 assert.ok(secondary&&atHome,'calendrier Monde : un lieu publié et un stade de club');
 const baseVenue=secondary.venue.split(' · ')[0],baseStadium=atHome.venue,clubId=atHome.home.id;
 assert.ok(!baseVenue.includes('Test')&&!baseStadium.includes(baseVenue)&&!baseVenue.includes(baseStadium));
 const before=state();good('shutdown');

 const registry={schema:'rl27-venue-identities-v1',venues:{'venue:test-secondaire':baseVenue,'venue:test-sans-pack':'Enceinte Test Absente'}};
 b=createBridge({testVm:true,dataDir:profile,now:1700000000000,venueRegistry:registry});
 m=settle(good('snapshot'));
 const fixture=(model,f)=>model.calendar.find(x=>x.id===f.id);
 assert.equal(fixture(m,secondary).venue,secondary.venue,'jeu de base : lieu de base');assert.ok(!('venues' in m.packs));

 // Ancien pack sans rubrique : comportement d'avant (seul le stade du club au domicile change).
 const club={id:clubId,stadium:'Stade Test Club'};
 const plainManifest={...v4,id:'sans-lieux',assets:[],clubs:[club]};
 const plainZip=archive(plainManifest),plain=good('pack_inspect',{path:plainZip,mode}).packs.preview;
 assert.ok(!('venueIdentityVersion' in plain));
 good('pack_install',{path:plainZip,digest:plain.digest,mode});m=settle(good('pack_select',{id:plain.id,scope:'career',mode}));
 assert.equal(fixture(m,secondary).venue,secondary.venue,'pack sans rubrique : lieu publié inchangé');
 assert.equal(fixture(m,atHome).venue,'Stade Test Club','pack sans rubrique : stade du club au domicile');
 assert.ok(!('venuePhoto' in fixture(m,secondary))&&!('venueId' in fixture(m,secondary))&&!('venues' in m.packs),'pack sans rubrique : aucune donnée de lieu');

 // Pack avec rubrique : nom et photo du lieu, stade du club repris dans les textes.
 const manifest={...v4,id:'avec-lieux',clubs:[club],venues:[{id:'venue:test-secondaire',name:'Enceinte Test Remise',photo:{asset:'photo-lieu',...credit}}]};
 const zip=archive(manifest,[photoOk.entry]),preview=good('pack_inspect',{path:zip,mode}).packs.preview;
 assert.equal(preview.venueIdentityVersion,1);assert.equal(preview.counts.venuePhotos,1);
 good('pack_install',{path:zip,digest:preview.digest,mode});m=settle(good('pack_select',{id:preview.id,scope:'career',mode}));
 const expectPack=(model,why)=>{
  const f=fixture(model,secondary);
  assert.equal(f.venue,secondary.venue.replace(baseVenue,'Enceinte Test Remise'),why+' : lieu publié remplacé');
  assert.equal(f.venueId,'venue:test-secondaire',why);
  assert.deepEqual(Object.keys(f.venuePhoto).sort(),['credit','license','path','source'],why+' : photo exposée');
  assert.equal(f.venuePhoto.credit,'Photographe Test');assert.ok(fs.existsSync(f.venuePhoto.path),why+' : fichier de la photo');
  assert.equal(fixture(model,atHome).venue,'Stade Test Club',why+' : stade du club');
  const listed=model.packs.venues['venue:test-secondaire'];
  assert.equal(listed.name,'Enceinte Test Remise');assert.equal(listed.photo.credit,'Photographe Test');assert.equal(listed.photo.path,f.venuePhoto.path);
  assert.ok(!('venue:test-sans-pack' in model.packs.venues),why+' : lieu absent du pack non listé');
  const text=shownText(model);
  assert.ok(!text.includes(baseVenue),why+' : plus aucun nom de lieu de base affiché');
  assert.ok(!text.includes(baseStadium),why+' : plus aucun stade de base du club affiché');
 };
 expectPack(m,'pack actif');
 // La partie enregistrée n'est jamais modifiée par le pack.
 const packed=state();assert.deepEqual(withoutPack(packed),withoutPack(before),'sauvegarde sans nom du pack');
 assert.ok(!JSON.stringify(packed).includes('Enceinte Test')&&!JSON.stringify(packed).includes('Stade Test Club'));

 // Bascule pack → base → pack, puis reprise du worker.
 m=settle(good('pack_select',{id:'base',scope:'career',mode}));
 assert.equal(fixture(m,secondary).venue,secondary.venue,'retour à la base');assert.ok(!('venuePhoto' in fixture(m,secondary)));
 m=settle(good('pack_select',{id:preview.id,scope:'career',mode}));expectPack(m,'pack rétabli');
 good('shutdown');b=createBridge({testVm:true,dataDir:profile,now:1700000000000,venueRegistry:registry});m=settle(good('snapshot'));expectPack(m,'reprise avec pack');

 // Manifeste installé altéré : le pack devient indisponible, la base s'affiche.
 {const installed=path.join(fs.realpathSync(m.meta.dataDir),'packs',preview.id,'manifest.json'),original=fs.readFileSync(installed);
  for(const alter of [x=>x.venues['venue:test-secondaire'].name='<i>Enceinte Test</i>',x=>x.venues['venue:test-inconnu']={name:'Enceinte Test'},x=>delete x.meta.venueIdentityVersion,x=>{delete x.venues;},x=>{delete x.venues['venue:test-secondaire'].photo.credit;}]){
   const doc=JSON.parse(original);alter(doc);fs.writeFileSync(installed,JSON.stringify(doc));
   m=good('snapshot');assert.equal(m.packs.career,'base','pack altéré refusé');assert.ok(!Object.hasOwn(m.packs,'missing'),'repli sans alerte');
   assert.equal(fixture(m,secondary).venue,secondary.venue,'pack altéré : base');
  }
  fs.writeFileSync(installed,original);m=good('snapshot');expectPack(m,'pack restauré');}
 // Registre public réel (sans les entrées de test) : le pack installé n'est plus reconnu.
 good('shutdown');b=createBridge({testVm:true,dataDir:profile,now:1700000000000});m=good('snapshot');
 assert.equal(m.packs.career,'base','lieu inconnu du registre : pack écarté');assert.ok(!Object.hasOwn(m.packs,'missing'),'repli sans alerte');
 assert.equal(fixture(m,secondary).venue,secondary.venue);
 console.log('Lieux et packs : registre, rubrique facultative, refus stricts, photo créditée, projection, sauvegarde intacte, bascule et reprise PASS.');
}finally{b?.close();fs.rmSync(root,{recursive:true,force:true});}
