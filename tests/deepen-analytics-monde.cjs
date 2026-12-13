'use strict';
const {test}=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const {settleClubMeetings}=require('./helpers/club-meetings.cjs');
const {advanceToNextMatch}=require('./helpers/monde-matchs.cjs');
const {refuseSavePublication}=require('./helpers/save-publication-refusal.cjs');

const {worker}=require('./helpers/deepen-analytics-worker.cjs');

test('vrai worker : activation atomique, collecte, export/import et reprise disque',t=>{const h=worker(t),before=h.export(),model=h.good('snapshot'),c=model.clubLife.playerMatchHistory.context;
 // Mandatory setup decisions already create a valid backup. Refuse the real
 // publication step without assuming that backup path is still absent.
 const profile=path.join(h.root,'profile/PrototypeGodot/donnees.json'),bytes=fs.readFileSync(profile);
 const refusal=refuseSavePublication(profile,()=>h.raw('player_match_history_enable',{context:c,confirmed:true}));
 assert.equal(refusal.ok,false);assert.match(refusal.error,/Écriture de sauvegarde impossible/);assert.ok(h.export()===before,"export inchangé après refus");assert.deepEqual(fs.readFileSync(profile),bytes,'profil intact après refus de publication');
 h.good('player_match_history_enable',{context:c,confirmed:true});for(let i=0;i<3;i++){advanceToNextMatch(h.good('snapshot'),h.good);h.good('begin_match');h.good('delegate');settleClubMeetings(h.good('finish_round'),(command,payload)=>h.good(command,payload));}
 const p=h.good('snapshot').clubLife.playerMatchHistory;assert.equal(p.recordedMatches,3);assert.ok(p.players.some(p=>p.measuredMatches>0));const saved=h.export(),disk=fs.readFileSync(path.join(h.root,'profile/PrototypeGodot/donnees.json'));h.good('snapshot');assert.ok(h.export()===saved,"export identique après reprise/import/consultation");h.restart();assert.ok(h.export()===saved,"export identique après reprise/import/consultation");assert.ok(fs.readFileSync(path.join(h.root,'profile/PrototypeGodot/donnees.json')).equals(disk),'reprise disque sans écriture');h.good('import',{text:saved});assert.ok(h.export()===saved,"export identique après reprise/import/consultation");
 const invalid=JSON.parse(saved);invalid.state.playerMatchHistory.matches[0].players[0].minutes=10000;assert.equal(h.raw('import',{text:JSON.stringify(invalid)}).ok,false);assert.ok(h.export()===saved,"export identique après reprise/import/consultation");
 const fixture=process.env.CD_DEEPEN_ANALYTICS_MODEL||path.join(h.root,'model.json');fs.writeFileSync(fixture,JSON.stringify(h.good('snapshot')));
 const godot=process.env.CD_GODOT_EXE||process.env.CD_GODOT_EXECUTABLE;if(godot){const result=require('node:child_process').spawnSync(godot,['--headless','--path',path.resolve(__dirname,'../native/godot'),'--script',path.join(__dirname,'deepen-analytics-ui.gd')],{encoding:'utf8',timeout:60000,env:{...process.env,CD_DEEPEN_ANALYTICS_MODEL:fixture}});const log=(result.stdout||'')+(result.stderr||'');console.log(log);if(result.error)throw result.error;assert.equal(result.status,0,log);assert.doesNotMatch(log,/SCRIPT ERROR|Parse Error|ERROR:/);}
});
