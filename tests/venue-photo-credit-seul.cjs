'use strict';
// Photo d'une enceinte sans club : une image créée n'a ni adresse de source ni licence en ligne, un crédit
// seul est accepté (les deux champs absents ensemble). Même règle pour la photo du stade d'un club (03/12).
const {settleClubMeetings}=require('./helpers/club-meetings.cjs');
const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path'),os=require('node:os'),crypto=require('node:crypto');
const media=require('../native/engine/media-packs.cjs'),venueIds=require('../native/engine/venue-identities.cjs');
const {createBridge}=require('../native/engine/worker.cjs');
const tempBase=process.env.CD_TEST_ROOT&&fs.existsSync(process.env.CD_TEST_ROOT)?process.env.CD_TEST_ROOT:os.tmpdir();
const root=fs.mkdtempSync(path.join(tempBase,'cd-credit-seul-'));let seq=0;
function archive(manifest,extra=[]){
 const items=[['pack.json',Buffer.from(JSON.stringify(manifest))],...extra];let offset=0;const blocks=[],central=[];
 for(const [name,data]of items){const n=Buffer.from(name),l=Buffer.alloc(30),c=Buffer.alloc(46),crc=media.crc32(data);l.writeUInt32LE(0x04034b50);l.writeUInt16LE(20,4);l.writeUInt16LE(0x800,6);l.writeUInt32LE(crc,14);l.writeUInt32LE(data.length,18);l.writeUInt32LE(data.length,22);l.writeUInt16LE(n.length,26);c.writeUInt32LE(0x02014b50);c.writeUInt16LE(20,4);c.writeUInt16LE(20,6);c.writeUInt16LE(0x800,8);c.writeUInt32LE(crc,16);c.writeUInt32LE(data.length,20);c.writeUInt32LE(data.length,24);c.writeUInt16LE(n.length,28);c.writeUInt32LE(offset,42);blocks.push(l,n,data);central.push(c,n);offset+=30+n.length+data.length;}
 const cd=Buffer.concat(central),end=Buffer.alloc(22);end.writeUInt32LE(0x06054b50);end.writeUInt16LE(items.length,8);end.writeUInt16LE(items.length,10);end.writeUInt32LE(cd.length,12);end.writeUInt32LE(offset,16);
 const file=path.join(root,'pack-'+(++seq)+'.zip');fs.writeFileSync(file,Buffer.concat([...blocks,cd,end]));return file;
}
// En-tête PNG minimal (IHDR) : seules les dimensions et l'empreinte sont lues.
const png=Buffer.alloc(33);Buffer.from([137,80,78,71,13,10,26,10]).copy(png);png.writeUInt32BE(13,8);png.write('IHDR',12,'ascii');png.writeUInt32BE(640,16);png.writeUInt32BE(320,20);png[24]=8;png[25]=2;
const entry=['lieux/photo.png',png],row={id:'photo-lieu',path:entry[0],sha256:crypto.createHash('sha256').update(png).digest('hex'),bytes:png.length};
const SOURCE='https://example.org/source-test',LICENCE='https://example.org/licence-test';
const ext=require('../native/engine/world-pacific-registry.cjs'),engineJson=f=>require('../native/engine/'+f);
const champ=ext.extendChampRegistry(ext.extendNationaleRegistry(ext.extendJapanRegistry(ext.extendWorldRegistry(structuredClone(engineJson('world-registry.json')),engineJson('world-pacific-extension.json')),engineJson('world-japan-extension.json')),engineJson('world-nationale-extension.json')),engineJson('world-champ-extension.json'));
const testCat=venueIds.catalogue({schema:'rl27-venue-identities-v1',venues:{'venue:test-un':'Enceinte Test Base Un'}});
const v4={schema:'cd-identity-pack-v4',id:'credit-seul',name:'Pack de test',version:'1',databaseId:champ.id,rightsStatus:'test-local',clubs:[],players:[],staff:[],competitions:[],assets:[row]};
const analyse=manifest=>media.analyse(archive(manifest,[entry]),champ,undefined,testCat);
const lieu=photo=>({...v4,venues:[{id:'venue:test-un',photo:{asset:'photo-lieu',...photo}}]});
let b;
try{
 // 1. Enceinte sans club : crédit seul accepté ; tout le reste reste contrôlé.
 assert.equal(analyse(lieu({credit:'Vue du stade'})).meta.counts.venuePhotos,1,'crédit seul accepté');
 assert.equal(analyse(lieu({credit:'Vue du stade',source:SOURCE,license:LICENCE})).meta.counts.venuePhotos,1,'photo complète toujours acceptée');
 for(const [label,photo]of [
  ['sans crédit',{}],['crédit vide',{credit:'  '}],['crédit balisé',{credit:'<b>x</b>'}],
  ['source sans licence',{credit:'Vue du stade',source:SOURCE}],['licence sans source',{credit:'Vue du stade',license:LICENCE}],
  ['adresses vides',{credit:'Vue du stade',source:'',license:''}],['adresses nulles',{credit:'Vue du stade',source:null,license:null}],
  ['source non HTTPS',{credit:'Vue du stade',source:'http://example.org/x',license:LICENCE}],
 ])assert.throws(()=>analyse(lieu(photo)),/^Error: Fichier refusé : /,'enceinte : '+label);
 // 2. Photo de stade de club : crédit seul accepté (les deux adresses absentes ensemble) ; une adresse sans l'autre reste refusée.
 // Décision de Léo du 03/12 sur le mod, test ajusté avec l'accord du directeur.
 assert.ok(analyse({...v4,clubs:[{id:3,photos:{stadium:{asset:'photo-lieu',credit:'Vue du stade'}}}]}).meta,'club : crédit seul accepté');
 for(const photo of [{credit:'Vue du stade',source:SOURCE},{credit:'Vue du stade',license:LICENCE}])
  assert.throws(()=>analyse({...v4,clubs:[{id:3,photos:{stadium:{asset:'photo-lieu',...photo}}}]}),/^Error: Fichier refusé : /,'club : '+Object.keys(photo).join('+'));
 assert.ok(analyse({...v4,clubs:[{id:3,photos:{stadium:{asset:'photo-lieu',credit:'Vue du stade',source:SOURCE,license:LICENCE}}}]}).meta,'club : photo complète acceptée');
 // 3. Carrière réelle : le pack installé est relu, la photo exposée ne porte que le crédit.
 const mode='world-champ',dir=path.join(root,'career');
 const good=(command,payload={})=>{const r=b.handle({id:++seq,command,payload});assert.equal(r.ok,true,command+': '+r.error);return r.model;};
 const settle=m=>settleClubMeetings(m,(command,payload)=>good(command,payload));
 b=createBridge({testVm:true,dataDir:dir,seed:4242,now:1700000000000});
 let m=settle(good('new_career',{mode,club:71}));
 const secondary=m.calendar.find(f=>typeof f.venue==='string'&&Number.isInteger(f.home?.id)&&f.venue!==f.home.stadium);
 assert.ok(secondary,'un lieu publié différent du stade du club');
 good('shutdown');b.close();
 const registry={schema:'rl27-venue-identities-v1',venues:{'venue:test-un':secondary.venue.split(' · ')[0]}};
 const open=()=>createBridge({testVm:true,dataDir:dir,now:1700000000000,venueRegistry:registry});
 b=open();good('snapshot');
 const zip=archive(lieu({credit:'Vue du stade'}),[entry]),preview=good('pack_inspect',{path:zip,mode}).packs.preview;
 good('pack_install',{path:zip,digest:preview.digest,mode});m=settle(good('pack_select',{id:preview.id,scope:'career',mode}));
 const verifier=(model,why)=>{
  const f=model.calendar.find(x=>x.id===secondary.id);
  assert.deepEqual(Object.keys(f.venuePhoto).sort(),['credit','path'],why+' : crédit seul exposé');
  assert.equal(f.venuePhoto.credit,'Vue du stade',why);assert.ok(fs.existsSync(f.venuePhoto.path),why+' : fichier présent');
  assert.equal(model.packs.career,preview.id,why+' : pack reconnu et actif');
  assert.ok(!Object.hasOwn(model.packs,'missing'),why+' : aucune alerte');
 };
 verifier(m,'pack actif');
 good('shutdown');b.close();b=open();verifier(settle(good('snapshot')),'reprise');
 console.log('venue-photo-credit-seul PASS');
}finally{b?.close();fs.rmSync(root,{recursive:true,force:true});}
