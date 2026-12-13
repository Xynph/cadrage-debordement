'use strict';
// Prolongations d'une vraie phase finale. Mi-temps et pause : career-final-fixes-clock.cjs.
const assert=require('node:assert/strict');
const {test}=require('node:test');
const {preparer,worker,unchangedRefusal}=require('./godot-career-final-fixes.cjs');
const {verifierHorloges}=require('./helpers/horloge-direct.cjs');
const {after20,extraStart,extraPause,extraSecond,finished}=preparer({partie:'prolongation'});

test('Vacant change is refused after the real knockout ends and leaves the career intact',()=>worker(api=>{
 const incoming=after20.model.live.substitutions[8].inIds[0];
 assert.equal(api.good('import',{text:finished.text}).live.finished,true,'la prolongation importée est terminée');
 unchangedRefusal(api,{slot:8,inId:incoming});
}));

test('Projection distinguishes real extra-time transitions',()=>{
 verifierHorloges([['extra start',extraStart,false,'80′'],['extra pause',extraPause,false,'80′'],['extra second',extraSecond,false,'90′']]);
 assert.ok(extraStart.model.live.events.some(e=>e.type==='break'&&e.text.includes('Prolongation')));assert.ok(extraSecond.model.live.events.some(e=>e.type==='break'&&e.text.includes('Changement de camp')));
});
