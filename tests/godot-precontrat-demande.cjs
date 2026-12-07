'use strict';
// Pré-contrat (#1570) : carte « Demande » au chiffre exact du moteur (tests/godot-precontrat-demande.gd).
const assert=require('node:assert/strict'),path=require('node:path'),{spawnSync}=require('node:child_process');
const godot=process.env.CD_GODOT_EXE||process.env.CD_GODOT_EXECUTABLE;
if(!godot){console.log('SKIP godot-precontrat-demande : SDK Godot absent.');process.exit(0);}
const run=spawnSync(godot,['--headless','--path',path.resolve(__dirname,'../native/godot'),'--script',path.resolve(__dirname,'godot-precontrat-demande.gd')],{encoding:'utf8',timeout:120000});
const log=(run.stdout||'')+(run.stderr||'');console.log(log);
if(run.error)throw run.error;assert.equal(run.status,0,log);assert.doesNotMatch(log,/SCRIPT ERROR|Parse Error|FAIL:/);
console.log('Pré-contrat, carte Demande exacte : PASS');
