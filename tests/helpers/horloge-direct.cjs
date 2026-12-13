'use strict';
// Contrôle commun des deux suites de l'horloge du direct (career-final-fixes-clock*.cjs).
const assert=require('node:assert/strict');

function verifierHorloges(lignes){
 for(const [name,fixture,atBreak,horloge] of lignes){
  assert.equal(fixture.model.live.halftime,true,name+' preserves historical marker');assert.equal(fixture.model.live.atBreak,atBreak,name+' actual break');
  assert.deepEqual(fixture.sauvegarde,{halftime:true,atBreak:false,horloge:false},'projection is not written into saves');
  assert.equal(fixture.model.live.direct,undefined,'projection de repli sans temps forts');
  assert.equal(fixture.model.live.horloge,horloge,name+' horloge du match');
  assert.equal(fixture.model.live.horloge,fixture.horlogeRegie,name+' même horloge côté régie');
 }
}

module.exports={verifierHorloges};
