'use strict';
// Mi-temps, reprise et pause tactique. Prolongations : career-final-fixes-clock-2.cjs.
const assert=require('node:assert/strict');
const {test}=require('node:test');
const {preparer}=require('./godot-career-final-fixes.cjs');
const {verifierHorloges}=require('./helpers/horloge-direct.cjs');
const {halftime,resumed,tactical}=preparer({partie:'direct'});

test('Projection distinguishes real halftime from historical marker and tactical pause',()=>{
 assert.equal(halftime.model.live.minute,41);assert.equal(resumed.model.live.minute,66);
 verifierHorloges([['halftime',halftime,true,'40+1′'],['resumed',resumed,false,'65′'],['tactical',tactical,false,'65′']]);
});
