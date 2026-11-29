'use strict';
const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path'),os=require('node:os');
const systems=require('../native/engine/native-systems.cjs');
const {createBridge,CORE_FILES}=require('../native/engine/worker.cjs');
const root=fs.mkdtempSync(path.join(os.tmpdir(),'cd-native-systems-'));let bridge,n=0;
function call(command,payload={}){const r=bridge.handle({id:++n,command,payload});assert.equal(r.ok,true,command+': '+r.error);return r.model;}
try{
 assert.ok(systems.files.includes('press-relations.js'));
 assert.ok(CORE_FILES.indexOf('press-relations.js')<CORE_FILES.indexOf('game.js'));
 bridge=createBridge({dataDir:root,seed:27,now:1700000000000});
 let m=call('new_career',{mode:'world-champ',club:29});
 assert.ok(m.clubLife.press,'La presse doit être raccordée au vrai worker.');
 const before=call('export').meta.exportText,profile=path.join(m.meta.dataDir,'donnees.json'),bytes=fs.readFileSync(profile);
 for(let i=0;i<3;i++)call('snapshot');
 assert.equal(call('export').meta.exportText,before);assert.deepEqual(fs.readFileSync(profile),bytes);
 const conference=m.clubLife.press.conference;
 assert.equal(conference.available,false,'Plus de conférence de presse (29/11/2026)');assert.deepEqual(conference.questions,[]);assert.deepEqual(m.clubLife.press.invitations,[]);assert.ok(Array.isArray(m.clubLife.press.people)&&m.clubLife.press.journal&&m.clubLife.press.metrics,'La lecture de la presse (journal, portraits, jauges) reste raccordée');
 const saved=call('export').meta.exportText;call('shutdown');
 bridge=createBridge({dataDir:root});assert.equal(call('export').meta.exportText,saved,'Les API presse doivent être disponibles avant validation du profil.');
 console.log('Systèmes natifs : manifeste, presse en lecture seule, projections pures et reprise PASS.');
}finally{bridge?.close();}
