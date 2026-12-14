'use strict';
// Pré-contrat fermé : la raison ne recouvre jamais la légende (tests/godot-precontrat-raison-place.gd), 4 tailles, avec et sans derniers matchs.
const assert=require('node:assert/strict'),path=require('node:path'),{spawnSync}=require('node:child_process');
const godot=process.env.CD_GODOT_EXE||process.env.CD_GODOT_EXECUTABLE;
if(!godot){console.log('SKIP godot-precontrat-raison-place : SDK Godot absent.');process.exit(0);}
const run=spawnSync(godot,['--headless','--path',path.resolve(__dirname,'../native/godot'),'--script',path.resolve(__dirname,'godot-precontrat-raison-place.gd')],{encoding:'utf8',timeout:120000});
const log=(run.stdout||'')+(run.stderr||'');console.log(log);
if(run.error)throw run.error;assert.equal(run.status,0,log);assert.doesNotMatch(log,/SCRIPT ERROR|Parse Error|FAIL:/);
console.log('Pré-contrat, raison sous la légende : PASS');
