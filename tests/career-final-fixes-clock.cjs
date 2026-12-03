'use strict';
const assert=require('node:assert/strict');
const {test}=require('node:test');
const {preparer,worker,unchangedRefusal}=require('./godot-career-final-fixes.cjs');
const {after20,halftime,resumed,tactical,extraStart,extraPause,extraSecond,finished}=preparer();

test('Vacant change is refused after the real knockout ends and leaves the career intact',()=>worker(api=>{
 const incoming=after20.model.live.substitutions[8].inIds[0];
 assert.equal(api.good('import',{text:finished.text}).live.finished,true,'la prolongation importée est terminée');
 unchangedRefusal(api,{slot:8,inId:incoming});
}));

test('Projection distinguishes real halftime from historical marker, tactical pause and real extra-time transitions',()=>{
 assert.equal(halftime.model.live.minute,41);assert.equal(resumed.model.live.minute,66);
 for(const [name,fixture,atBreak,horloge] of [['halftime',halftime,true,'40+1′'],['resumed',resumed,false,'65′'],['tactical',tactical,false,'65′'],['extra start',extraStart,false,'80′'],['extra pause',extraPause,false,'80′'],['extra second',extraSecond,false,'90′']]){
  assert.equal(fixture.model.live.halftime,true,name+' preserves historical marker');assert.equal(fixture.model.live.atBreak,atBreak,name+' actual break');
  assert.deepEqual(fixture.sauvegarde,{halftime:true,atBreak:false,horloge:false},'projection is not written into saves');
  assert.equal(fixture.model.live.direct,undefined,'projection de repli sans temps forts');
  assert.equal(fixture.model.live.horloge,horloge,name+' horloge du match');
  assert.equal(fixture.model.live.horloge,fixture.horlogeRegie,name+' même horloge côté régie');
 }
 assert.ok(extraStart.model.live.events.some(e=>e.type==='break'&&e.text.includes('Prolongation')));assert.ok(extraSecond.model.live.events.some(e=>e.type==='break'&&e.text.includes('Changement de camp')));
});
