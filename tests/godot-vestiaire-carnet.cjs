'use strict';
// Vestiaire › Engagements et historique, « Carnet du coach » : compteurs, parole tenue, engagements triables, journal ; état vide ; aucune coupe à 1280, 1920, 2560.
const assert=require('node:assert/strict'),path=require('node:path'),{spawnSync}=require('node:child_process');
const sdk=process.env.CD_GODOT_EXECUTABLE||process.env.CD_GODOT_EXE;
if(!sdk){console.log('SKIP godot-vestiaire-carnet : SDK Godot requis.');process.exit(0);}
const result=spawnSync(sdk,['--headless','--audio-driver','Dummy','--path',path.resolve(__dirname,'../native/godot'),'--script',path.resolve(__dirname,'godot-vestiaire-carnet.gd')],
 {encoding:'utf8',timeout:90000,env:{...process.env,CD_GODOT_SELF_TEST:'0',CD_GODOT_GUIDE_MODULE_TEST:'1'}});
const log=(result.stdout||'')+(result.stderr||'');console.log(log);
if(result.error)throw result.error;assert.equal(result.status,0,log);assert.doesNotMatch(log,/SCRIPT ERROR|Parse Error|ERROR:/);assert.match(log,/VESTIAIRE_CARNET checks=\d+ failures=0/);
