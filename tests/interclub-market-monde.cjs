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

// Suivre un joueur d'un autre club depuis le marché entre clubs (08/12/2026) : commande nouvelle, liste à part (jamais la
// liste des agents libres suivis), refus pour un joueur de chez nous, sauvegarde et reprise exactes, retrait.
test('vrai worker: suivre un joueur sous contrat ailleurs, sans toucher aux agents libres suivis',t=>{
 const h=workerFixture(t),m=h.model(),p=m.candidates[0];a(p);a.deepEqual(m.followed,[]);a.equal(h.state().interclubSuivis,undefined);
 const avant=h.state(),montre=JSON.stringify(avant.manager.watch);
 const own=avant.clubs[avant.club].players[0];
 const refus=h.raw('interclub_follow',{playerId:own.id,follow:true});a.equal(refus.ok,false);a.match(refus.error,/introuvable dans un autre club/);
 a.equal(h.raw('interclub_follow',{playerId:p.id,follow:'oui'}).ok,false);a.equal(h.raw('interclub_follow',{playerId:p.id,follow:true,extra:1}).ok,false);
 h.go('interclub_follow',{playerId:p.id,follow:true});a.deepEqual(h.model().followed,[p.id]);
 const apres=h.state();a.deepEqual(apres.interclubSuivis,[p.id]);a.equal(JSON.stringify(apres.manager.watch),montre);a(apres.clubs.some(c=>c.players.some(q=>q.id===p.id)));
 h.go('interclub_follow',{playerId:p.id,follow:true});a.deepEqual(h.model().followed,[p.id]);
 const saved=h.export();h.restart();a.equal(h.export(),saved);a.deepEqual(h.model().followed,[p.id]);
 h.go('interclub_follow',{playerId:p.id,follow:false});a.deepEqual(h.model().followed,[]);a.deepEqual(h.state().interclubSuivis,[]);
});
