'use strict';
// Mode Monde : au chargement d'une partie plus ancienne, le nom du stade des 30 clubs français reprend celui
// du jeu ; les autres clubs gardent le leur ; un pack d'identités chargé reste prioritaire (noms de test seulement).
const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path'),os=require('node:os');
const {spawnSync}=require('node:child_process');
const media=require('../native/engine/media-packs.cjs');
const registry=require('../native/engine/world-registry.json');
const actuels=registry.clubs.map(c=>c.stadium);
const CLUB=1,FRANCAIS=30,ancien=id=>'Ancien terrain de test '+id;
// Processus « ancienne version » : le jeu porte d'autres noms de stades avant même de charger le moteur.
const ANCIENNE=process.argv[2]==='--ancienne';
if(ANCIENNE)for(const c of registry.clubs.slice(0,FRANCAIS))c.stadium=ancien(c.id);
const {createBridge}=require('../native/engine/worker.cjs');
const ext=require('../native/engine/world-pacific-registry.cjs'),engineJson=f=>JSON.parse(fs.readFileSync(path.join(__dirname,'../native/engine',f),'utf8'));
// Identifiant de la base complète du Monde (116 clubs), celui auquel un pack se rattache.
const CHAMP_ID=ext.extendChampRegistry(ext.extendNationaleRegistry(ext.extendJapanRegistry(ext.extendWorldRegistry(structuredClone(registry),engineJson('world-pacific-extension.json')),engineJson('world-japan-extension.json')),engineJson('world-nationale-extension.json')),engineJson('world-champ-extension.json')).id;
const root=ANCIENNE?process.argv[3]:fs.mkdtempSync(path.join(process.env.CD_TEST_ROOT||os.tmpdir(),'cd-stade-rafraichi-'));let seq=0;
function archive(manifest){
 const items=[['pack.json',Buffer.from(JSON.stringify(manifest))]];let offset=0;const blocks=[],central=[];
 for(const [name,data] of items){
  const n=Buffer.from(name),l=Buffer.alloc(30),c=Buffer.alloc(46),crc=media.crc32(data);
  l.writeUInt32LE(0x04034b50);l.writeUInt16LE(20,4);l.writeUInt16LE(0x800,6);l.writeUInt32LE(crc,14);l.writeUInt32LE(data.length,18);l.writeUInt32LE(data.length,22);l.writeUInt16LE(n.length,26);
  c.writeUInt32LE(0x02014b50);c.writeUInt16LE(20,4);c.writeUInt16LE(20,6);c.writeUInt16LE(0x800,8);c.writeUInt32LE(crc,16);c.writeUInt32LE(data.length,20);c.writeUInt32LE(data.length,24);c.writeUInt16LE(n.length,28);c.writeUInt32LE(offset,42);
  blocks.push(l,n,data);central.push(c,n);offset+=l.length+n.length+data.length;
 }
 const cd=Buffer.concat(central),end=Buffer.alloc(22);end.writeUInt32LE(0x06054b50);end.writeUInt16LE(items.length,8);end.writeUInt16LE(items.length,10);end.writeUInt32LE(cd.length,12);end.writeUInt32LE(offset,16);
 const file=path.join(root,'pack-'+(++seq)+'.zip');fs.writeFileSync(file,Buffer.concat([...blocks,cd,end]));return file;
}
function session(dir){
 let b=createBridge({dataDir:dir,seed:4242,now:1700000000000});
 const withMode=(command,payload)=>command.startsWith('pack_')?{mode:'world-champ',...payload}:payload;
 const good=(command,payload={})=>{const r=b.handle({id:++seq,command,payload:withMode(command,payload)});assert.equal(r.ok,true,command+': '+r.error);return r.model;};
 const text=()=>good('export').meta.exportText;
 return {good,text,state:()=>JSON.parse(text()).state,reopen(){good('shutdown');b.close();b=createBridge({dataDir:dir});},close:()=>b.close()};
}
const verifier=(state,libelle)=>{
 for(const c of state.clubs.slice(0,FRANCAIS))assert.equal(c.stadium,actuels[c.id],libelle+' : stade du jeu pour le club '+c.id);
 for(const c of state.clubs.slice(FRANCAIS,58))assert.equal(c.stadium,actuels[c.id],libelle+' : club étranger inchangé '+c.id);
};
const lieux=model=>(model.calendar||[]).filter(f=>!f.neutral&&f.home?.id===CLUB).map(f=>f.venue);
if(ANCIENNE){
 const v=session(path.join(root,'ancienne'));
 try{
  v.good('new_career',{mode:'world-champ',club:CLUB});
  assert.equal(v.state().clubs[CLUB].stadium,ancien(CLUB),'la partie enregistre le nom de son époque');
  fs.writeFileSync(path.join(root,'ancienne.json'),v.text());v.good('shutdown');
 }finally{v.close();}
 process.exit(0);
}
try{
 // Partie créée quand le jeu portait d'autres noms de stades.
 const cree=spawnSync(process.execPath,[__filename,'--ancienne',root],{encoding:'utf8',windowsHide:true,timeout:600000});
 assert.equal(cree.status,0,cree.stderr);
 const exporte=fs.readFileSync(path.join(root,'ancienne.json'),'utf8');
 assert.equal(JSON.parse(exporte).state.clubs[CLUB].stadium,ancien(CLUB));
 const a=session(path.join(root,'ancienne'));
 try{
  // 1. Reprise du profil.
  let m=a.good('snapshot');
  verifier(a.state(),'reprise');
  assert.equal(m.club.stadium,actuels[CLUB],'fiche du club : nom du jeu');
  assert.ok(lieux(m).length>0&&!lieux(m).includes(ancien(CLUB)),'calendrier : plus de nom périmé à domicile');
  // 2. Un pack chargé reste prioritaire, avant comme après une reprise ; la partie ne l'enregistre pas.
  const manifest={schema:'cd-identity-pack-v2',id:'stade-test',name:'Pack de stade de test',version:'1',databaseId:CHAMP_ID,rightsStatus:'test-local',clubs:[{id:CLUB,stadium:'Terrain du pack de test'}],players:[],staff:[],assets:[]};
  const preview=a.good('pack_inspect',{path:archive(manifest)}).packs.preview;
  a.good('pack_install',{path:archive(manifest),digest:preview.digest});
  m=a.good('pack_select',{id:preview.id,scope:'career'});
  assert.equal(m.club.stadium,'Terrain du pack de test','pack : son nom de stade affiché');
  a.reopen();m=a.good('snapshot');
  assert.equal(m.club.stadium,'Terrain du pack de test','pack : le rafraîchissement ne l’écrase pas');
  assert.ok(lieux(m).includes('Terrain du pack de test'),'pack : lieu des rencontres à domicile');
  assert.equal(a.state().clubs[CLUB].stadium,actuels[CLUB],'la partie garde le nom du jeu, pas celui du pack');
 }finally{a.close();}
 // 3. Import d'une sauvegarde ancienne.
 const b=session(path.join(root,'import'));
 try{
  const m=b.good('import',{text:exporte});
  verifier(b.state(),'import');
  assert.equal(m.club.stadium,actuels[CLUB],'import : fiche du club');
 }finally{b.close();}
 console.log('world-stade-rafraichi PASS');
}finally{fs.rmSync(root,{recursive:true,force:true});}
