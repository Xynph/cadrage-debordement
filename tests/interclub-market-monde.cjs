'use strict';
const {test}=require('node:test');
const a=require('node:assert/strict');
const {workerFixture}=require('./helpers/interclub-market-worker.cjs');
const {refuseSavePublication}=require('./helpers/save-publication-refusal.cjs');

test('vrai worker: refus disque atomique, achat persistant et import/reprise exacts',t=>{
 const h=workerFixture(t),m=h.model(),p=m.candidates.find(p=>p.available);a(p);const payload={playerId:p.id,sellerId:p.clubId,fee:p.fee,salary:p.salary,sourceSalary:p.sourceSalary,contractEnd:p.contractEnd,context:m.context,confirmed:true},before=h.export(),disk=h.disk();
 h.go('snapshot');a.equal(h.export(),before);a.deepEqual(h.disk(),disk);
 const refusal=refuseSavePublication(h.file,()=>h.raw('interclub_transfer',payload));a.equal(refusal.ok,false);a.match(refusal.error,/Écriture de sauvegarde impossible/);a.equal(h.export(),before);a.deepEqual(h.disk(),disk);
 h.go('interclub_transfer',payload);a(h.state().clubs[0].players.some(q=>q.id===p.id));const saved=h.export();h.restart();a.equal(h.export(),saved);h.go('import',{text:saved});a.equal(h.export(),saved);a(!h.model().candidates.some(q=>q.id===p.id));
});
