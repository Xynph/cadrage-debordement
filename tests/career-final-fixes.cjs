'use strict';
const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const {test}=require('node:test');
const {creer}=require('./helpers/carriere-monde.cjs');
const {refuseSavePublication}=require('./helpers/save-publication-refusal.cjs');
const {inflate}=require('../native/engine/save-compression.cjs');
const {preparer,club,worker,refusalBaseline,unchangedRefusal}=require('./godot-career-final-fixes.cjs');
const {before20,after20,twoVacancies}=preparer({bancSeul:true});

test('Clearing two compatible selection slots removes both players and preserves all other assignments/export',()=>worker(({good,w})=>{
 const first=creer(w,club),original=[...first.lineup,...first.reserves];
 good('set_lineup',{slot:16,playerId:null});const m=good('set_lineup',{slot:0,playerId:null}),expected=original.slice();expected[16]=null;expected[0]=null;
 assert.deepEqual([...m.lineup,...m.reserves],expected);assert.equal(m.squad.find(p=>p.id===original[0]).status,'Hors groupe');
 const exporte=JSON.parse(good('export').meta.exportText);
 const {state}=exporte.exportVersion===4?JSON.parse(inflate(exporte.data,96*1024*1024)):exporte;
 assert.deepEqual([...state.lineup,...state.reserves],expected);
}));
test('A real eligible player still swaps into the previous compatible slot',()=>worker(({good,w})=>{
 const m=creer(w,club),a=m.lineup[0],b=m.reserves[1];const result=good('set_lineup',{slot:0,playerId:b});assert.equal(result.lineup[0],b);assert.equal(result.reserves[1],a);
}));
test('Every substitution option carries its exact slot and native position, including vacancies',()=>{
 assert.deepEqual(after20.model.live.substitutions.map(s=>s.slot),Array.from({length:15},(_,i)=>i));
 assert.equal(after20.model.live.substitutions[8].label,'Demi de mêlée');assert.equal(after20.model.live.lineup[8],null);assert.ok(after20.model.live.substitutions[8].inIds.length);
});
test('Vacant changes revalidate delay, slot bounds, identity, running state and roll back refusals',()=>worker(api=>{
 const incoming=after20.model.live.substitutions[8].inIds[0];api.good('import',{text:before20.text});const avant=api.good('snapshot');
 assert.equal(avant.meta.population.version,1,'la sauvegarde Monde relue garde la politique IA v1');
 assert.equal(avant.meta.population.active,false,'la sauvegarde Monde relue reste sans vivier');
 assert.equal(avant.live.substitutions[8].inIds.length,0);unchangedRefusal(api,{slot:8,outId:null,inId:incoming});
 api.good('import',{text:after20.text});
 const apres=refusalBaseline(api);
 for(const payload of [{outId:null,inId:incoming},{inId:incoming},...[-1,15,1.5,'8',null].map(slot=>({slot,inId:incoming})),{slot:8,outId:'stale',inId:incoming},{slot:8,inId:'absent'}])unchangedRefusal(api,payload,apres);
 assert.equal(api.good('pause',{paused:false}).live.paused,false,'la reprise quitte effectivement la pause');unchangedRefusal(api,{slot:8,inId:incoming});
}));
test('Post-red20 change targets the chosen vacancy; old non-null outId payload remains usable',()=>worker(api=>{
 let m=api.good('import',{text:after20.text});const incoming=m.live.substitutions[8].inIds[0];m=api.good('substitute',{slot:8,outId:null,inId:incoming});assert.equal(m.live.lineup[8].id,incoming);
 unchangedRefusal(api,{slot:8,outId:null,inId:incoming}); // Vacancy became occupied since the displayed decision.
 m=api.good('import',{text:twoVacancies.text});const replacement=m.live.substitutions[6].inIds[0];assert.ok(replacement);assert.ok(m.live.substitutions[5].inIds.includes(replacement));
 m=api.good('substitute',{slot:6,inId:replacement});assert.equal(m.live.lineup[5],null);assert.equal(m.live.lineup[6].id,replacement);
 const other=m.live.substitutions.find(s=>s.outId&&s.inIds.length);assert.ok(other);m=api.good('substitute',{outId:other.outId,inId:other.inIds[0]});assert.equal(m.live.lineup[other.slot].id,other.inIds[0]);
 const exported=api.good('export').meta.exportText;assert.equal(api.good('import',{text:exported}).live.lineup[6].id,replacement);
}));
test('Disk refusal of a legal vacant change restores the match before retry',()=>worker(api=>{
 const m=api.good('import',{text:after20.text}),before=api.good('export').meta.exportText,file=path.join(m.meta.dataDir,'donnees.json'),bytes=fs.readFileSync(file);
 const p={slot:8,inId:m.live.substitutions[8].inIds[0]},r=refuseSavePublication(file,()=>api.call('substitute',p));assert.equal(r.ok,false);assert.match(r.error,/sauvegarde/);assert.ok(api.good('export').meta.exportText===before,'export inchangé après refus disque');assert.ok(fs.readFileSync(file).equals(bytes),'profil inchangé octet pour octet après refus disque');assert.equal(api.good('substitute',p).live.lineup[8].id,p.inId);
}));
