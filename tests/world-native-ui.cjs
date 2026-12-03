'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const {createHash} = require('node:crypto');
const {spawnSync} = require('node:child_process');
const {test} = require('node:test');
const {crc32} = require('../native/engine/media-packs.cjs');
const {createBridge} = require('../native/engine/worker.cjs');

const godot = process.env.CD_GODOT_EXECUTABLE;
const project = process.env.CD_WORLD_UI_PROJECT || path.resolve(__dirname, '../native/godot');
const proofRoot = process.env.CD_WORLD_UI_PROOF || os.tmpdir();

function writePack(file, databaseId, id, name, club, clubName, abbr, competitions = []) {
 const manifest = {schema:'cd-identity-pack-v1', id, name, version:'1', databaseId,
  rightsStatus:'test-local', clubs:[{id:club, name:clubName, abbr}], players:[], assets:[]};
 const images = [];
 if (competitions.length) {
  const logo = Buffer.from('iVBORw0KGgoAAAANSUhEUgAAACAAAAAgCAIAAAD8GO2jAAAAKklEQVR4nGNYkGBAU8QwasGoBaMWjFowasGoBaMWjFowasGoBaMWDBULAHxBwD2hjr+gAAAAAElFTkSuQmCC','base64');
  manifest.schema = 'cd-identity-pack-v4';
  manifest.staff = [];
  manifest.competitions = competitions.map(([id,name,shortName])=>({id,name,shortName,logo:'logo'}));
  manifest.assets.push({id:'logo',path:'logo.png',sha256:createHash('sha256').update(logo).digest('hex'),bytes:logo.length});
  images.push(['logo.png',logo]);
 }
 const entries = [['pack.json',Buffer.from(JSON.stringify(manifest))],...images];
 const locals = [], directory = [];
 let offset = 0;
 for (const [name, bytes] of entries) {
  const filename = Buffer.from(name), local = Buffer.alloc(30), central = Buffer.alloc(46), crc = crc32(bytes);
  local.writeUInt32LE(0x04034b50); local.writeUInt16LE(20,4); local.writeUInt32LE(crc,14);
  local.writeUInt32LE(bytes.length,18); local.writeUInt32LE(bytes.length,22); local.writeUInt16LE(filename.length,26);
  central.writeUInt32LE(0x02014b50); central.writeUInt16LE(20,4); central.writeUInt16LE(20,6); central.writeUInt32LE(crc,16);
  central.writeUInt32LE(bytes.length,20); central.writeUInt32LE(bytes.length,24); central.writeUInt16LE(filename.length,28);
  central.writeUInt32LE(offset,42);
  locals.push(local,filename,bytes);
  directory.push(central,filename);
  offset += local.length+filename.length+bytes.length;
 }
 const listing = Buffer.concat(directory), end = Buffer.alloc(22);
 end.writeUInt32LE(0x06054b50); end.writeUInt16LE(entries.length,8); end.writeUInt16LE(entries.length,10);
 end.writeUInt32LE(listing.length,12); end.writeUInt32LE(offset,16);
 fs.writeFileSync(file,Buffer.concat([...locals,listing,end]));
}

function preparePacks(proof) {
 const bath = path.join(proof,'bath.zip'), incompatible = path.join(proof,'incompatible.zip'), champ = path.join(proof,'champ.zip');
 const foreign = path.join(proof,'autre-edition.zip'), profile = path.join(proof,'profile');
 const databaseId = require('../native/engine/world-champ-extension.json').id;
 const foreignDatabase = require('../dist/rugby-common-rosters.js').id;
 const foreignName = 'Identités autre édition test';
 writePack(bath,databaseId,'world-ui-bath','Identités Bath test',30,'Bath témoin','BAT');
 writePack(incompatible,'world-ui-incompatible','world-ui-refus','Identités incompatibles test',0,'Club incompatible témoin','TLS');
 writePack(champ,databaseId,'champ-ui','Identités Monde complet test',0,'Club Monde complet témoin','TEM',[
  ['elite','Championnat Élite témoin','Élite témoin'],
  ['accession','Championnat Accession témoin','Accession témoin'],
  ['nationale','Championnat Nationale témoin','Nationale témoin'],
 ]);
 writePack(foreign,foreignDatabase,'world-ui-etranger',foreignName,0,'Club autre édition témoin','TLS');
 const bridge = createBridge({dataDir:profile,seed:4242});
 let sequence = 0;
 const call = (command,payload) => {
  const result = bridge.handle({id:++sequence,command,payload});
  assert.equal(result.ok,true,command + ' : ' + result.error);
  return result.model;
 };
 try {
  // L'édition étrangère est utilisée uniquement pour ses préférences de packs.
  const {packs:{preview}} = call('pack_inspect',{path:foreign,mode:'common'});
  assert.equal(preview.databaseId,foreignDatabase);
  const {packs:{installed}} = call('pack_install',{path:foreign,digest:preview.digest,mode:'common'});
  assert.deepEqual(installed,[preview]);
  const {meta} = call('pack_select',{scope:'creation',mode:'common',id:preview.id});
  assert.equal(meta.legacyPackCreation,preview.id);
  assert.equal(meta.champPackCreation,'base');
  return {CD_GODOT_DATA_DIR:profile,CD_WORLD_UI_BATH_PACK:bath,CD_WORLD_UI_INCOMPATIBLE_PACK:incompatible,CD_WORLD_UI_CHAMP_PACK:champ,
   CD_WORLD_UI_FOREIGN_PACK_ID:preview.id,CD_WORLD_UI_FOREIGN_PACK_NAME:foreignName};
 } finally {
  bridge.close();
 }
}

test('Godot natif : création Monde, packs de création et de carrière, calendrier et poules', {
 skip:!godot && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent',
},()=>{
 fs.mkdirSync(proofRoot,{recursive:true});
 const proof = fs.mkdtempSync(path.join(proofRoot,'world-ui-'));
 const packs = preparePacks(proof);
 const run = spawnSync(godot,['--headless','--audio-driver','Dummy','--max-fps','120','--path',project,'--script',path.resolve(__dirname,'world-native-ui.gd')],{
  encoding:'utf8',windowsHide:true,timeout:150000,
  env:{...process.env,...packs,CD_NODE_EXECUTABLE:process.execPath,CD_GODOT_SELF_TEST:'0',CD_GODOT_SEED:'4242'},
 });
 const output = (run.stdout||'')+(run.stderr||'');
 fs.writeFileSync(path.join(proof,'godot-world-ui.log'),output);
 console.log(output.trim(),`\nPreuves SDK : ${proof}`);
 if(run.error) throw run.error;
 assert.equal(run.status,0,output);
 assert.doesNotMatch(output,/SCRIPT ERROR|Parse Error|ERROR:/);
 assert.ok(output.includes('WORLD_NATIVE_UI_CHECKS '),'Le parcours doit atteindre sa dernière assertion.');
});
