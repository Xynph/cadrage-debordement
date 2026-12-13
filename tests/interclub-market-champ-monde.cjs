'use strict';
const {test}=require('node:test');
const a=require('node:assert/strict');
const {workerFixture}=require('./helpers/interclub-market-worker.cjs');

test('Monde (Champ): achat sous contrat reçu par le vrai worker',t=>{const h=workerFixture(t,102),m=h.model(),p=m.candidates.find(p=>p.available);a(p,'un achat doit être accessible');h.go('interclub_transfer',{playerId:p.id,sellerId:p.clubId,fee:p.fee,salary:p.salary,sourceSalary:p.sourceSalary,contractEnd:p.contractEnd,context:m.context,confirmed:true});const saved=h.export();h.restart();a.equal(h.export(),saved);});
