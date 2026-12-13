'use strict';
// Mode Monde : au chargement d'une partie plus ancienne, le nom du stade des 28 clubs étrangers (ids 30 à 57)
// reprend celui du jeu ; un pack d'identités chargé reste prioritaire et n'entre jamais dans la partie.
// Les deux clubs renommés (ids 34 et 81) reprennent aussi le nom et l'abréviation du jeu : la sauvegarde les exige.
// Noms de test inventés seulement.
const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path'),os=require('node:os');
const {spawnSync}=require('node:child_process');
const moteur=f=>path.join(__dirname,'../native/engine',f);
const CLUB=34,ETRANGERS=[30,58],ancien=id=>'Ancien terrain de test '+id;
// Processus « ancienne version » : les fichiers du jeu sont lus avec d'autres noms avant de charger le moteur.
const ANCIENNE=process.argv[2]==='--ancienne';
const RENOMMES=[34,81],ancienNom=id=>'Ancien club de test '+id,ancienneAbbr=id=>'T'+id;
const vieillir=club=>{if(RENOMMES.includes(club.id)){club.name=ancienNom(club.id);club.abbr=ancienneAbbr(club.id);}if(club.id>=ETRANGERS[0]&&club.id<ETRANGERS[1])club.stadium=ancien(club.id);};
if(ANCIENNE){
 const lire=fs.readFileSync;
 fs.readFileSync=function(file,...args){
  const lu=lire.call(this,file,...args);
  if(!/world-(registry|[a-z]+-extension)\.json$/.test(String(file)))return lu;
  const data=JSON.parse(String(lu));for(const c of data.clubs||[])vieillir(c);
  const text=JSON.stringify(data);return typeof lu==='string'?text:Buffer.from(text);
 };
}
const media=require(moteur('media-packs.cjs'));
const {createBridge}=require(moteur('worker.cjs'));
const registry=require(moteur('world-registry.json'));
const ext=require(moteur('world-pacific-registry.cjs')),engineJson=f=>JSON.parse(fs.readFileSync(moteur(f),'utf8'));
// Identifiant de la base complète du Monde, celui auquel un pack se rattache.
const CHAMP=ext.extendChampRegistry(ext.extendNationaleRegistry(ext.extendJapanRegistry(ext.extendWorldRegistry(structuredClone(registry),engineJson('world-pacific-extension.json')),engineJson('world-japan-extension.json')),engineJson('world-nationale-extension.json')),engineJson('world-champ-extension.json'));
const actuel=id=>CHAMP.clubs[id];
const root=ANCIENNE?process.argv[3]:fs.mkdtempSync(path.join(process.env.CD_TEST_ROOT||os.tmpdir(),'cd-etrangers-rafraichis-'));let seq=0;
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
 for(const id of RENOMMES){
  assert.equal(state.clubs[id].name,actuel(id).name,libelle+' : nom du jeu pour le club '+id);
  assert.equal(state.clubs[id].abbr,actuel(id).abbr,libelle+' : abréviation du jeu pour le club '+id);
 }
 for(let id=ETRANGERS[0];id<ETRANGERS[1];id++)assert.equal(state.clubs[id].stadium,actuel(id).stadium,libelle+' : stade du jeu pour le club étranger '+id);
};
const lieux=model=>(model.calendar||[]).filter(f=>!f.neutral&&f.home?.id===CLUB).map(f=>f.venue);
if(ANCIENNE){
 const v=session(path.join(root,'ancienne'));
 try{
  v.good('new_career',{mode:'world-champ',club:CLUB});
  assert.equal(v.state().clubs[CLUB].stadium,ancien(CLUB),'la partie enregistre le stade de son époque');
  for(const id of RENOMMES)assert.deepEqual([v.state().clubs[id].name,v.state().clubs[id].abbr],[ancienNom(id),ancienneAbbr(id)],'la partie enregistre le nom de son époque');
  fs.writeFileSync(path.join(root,'ancienne.json'),v.text());v.good('shutdown');
 }finally{v.close();}
 process.exit(0);
}
try{
 // Partie créée quand le jeu portait d'autres noms.
 const cree=spawnSync(process.execPath,[__filename,'--ancienne',root],{encoding:'utf8',windowsHide:true,timeout:600000});
 assert.equal(cree.status,0,cree.stderr);
 const exporte=fs.readFileSync(path.join(root,'ancienne.json'),'utf8');
 assert.equal(JSON.parse(exporte).state.clubs[CLUB].stadium,ancien(CLUB));
 for(const id of RENOMMES)assert.equal(JSON.parse(exporte).state.clubs[id].name,ancienNom(id));
 const a=session(path.join(root,'ancienne'));
 try{
  // 1. Reprise du profil.
  let m=a.good('snapshot');
  assert.equal(m.meta.profileError,'','reprise : profil lisible');
  verifier(a.state(),'reprise');
  assert.equal(m.club.stadium,actuel(CLUB).stadium,'fiche du club : stade du jeu');
  assert.deepEqual([m.club.name,m.club.abbr],[actuel(CLUB).name,actuel(CLUB).abbr],'fiche du club : nom et abréviation du jeu');
  assert.ok(lieux(m).length>0&&!lieux(m).includes(ancien(CLUB)),'calendrier : plus de nom périmé à domicile');
  // 2. Un pack chargé reste prioritaire, avant comme après une reprise ; la partie ne l'enregistre pas.
  const manifest={schema:'cd-identity-pack-v2',id:'etrangers-test',name:'Pack étranger de test',version:'1',databaseId:CHAMP.id,rightsStatus:'test-local',clubs:[{id:CLUB,name:'Club du pack de test',abbr:'PQT',stadium:'Terrain du pack de test'}],players:[],staff:[],assets:[]};
  const preview=a.good('pack_inspect',{path:archive(manifest)}).packs.preview;
  a.good('pack_install',{path:archive(manifest),digest:preview.digest});
  m=a.good('pack_select',{id:preview.id,scope:'career'});
  assert.equal(m.club.stadium,'Terrain du pack de test','pack : son nom de stade affiché');
  assert.deepEqual([m.club.name,m.club.abbr],['Club du pack de test','PQT'],'pack : son nom de club affiché');
  a.reopen();m=a.good('snapshot');
  assert.equal(m.club.stadium,'Terrain du pack de test','pack : le rafraîchissement ne l’écrase pas');
  assert.deepEqual([m.club.name,m.club.abbr],['Club du pack de test','PQT'],'pack : le nom du club n’est pas écrasé');
  assert.ok(lieux(m).includes('Terrain du pack de test'),'pack : lieu des rencontres à domicile');
  assert.equal(a.state().clubs[CLUB].stadium,actuel(CLUB).stadium,'la partie garde le nom du jeu, pas celui du pack');
  assert.deepEqual([a.state().clubs[CLUB].name,a.state().clubs[CLUB].abbr],[actuel(CLUB).name,actuel(CLUB).abbr],'la partie n’enregistre pas le nom de club du pack');
 }finally{a.close();}
 // 3. Import d'une sauvegarde ancienne.
 const b=session(path.join(root,'import'));
 try{
  const m=b.good('import',{text:exporte});
  assert.equal(m.meta.profileError,'','import : profil lisible');
  verifier(b.state(),'import');
  assert.equal(m.club.stadium,actuel(CLUB).stadium,'import : fiche du club');
 }finally{b.close();}
 console.log('world-clubs-etrangers-rafraichis PASS');
}finally{fs.rmSync(root,{recursive:true,force:true});}
