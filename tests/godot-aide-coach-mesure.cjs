'use strict';
const fs=require('node:fs'),os=require('node:os'),path=require('node:path');
const {spawnSync}=require('node:child_process'),{test}=require('node:test'),assert=require('node:assert/strict');
const DELAI_MS=300000;// mesuré le 03/12/2026 : 73 s (PC calme) à 178 s (PC chargé), vraie mesure de la machine comprise
test('Aide du coach tenue sous un clic pendant la vraie mesure de la machine, onglet des Réglages gardé', {skip:!process.env.CD_GODOT_EXECUTABLE&&'SDK Godot requis'},()=>{
 const directory=fs.mkdtempSync(path.join(os.tmpdir(),'cd-aide-coach-mesure-'));
 // Graine figée comme les suites voisines.
 const graphics=process.env.CD_GUIDE_INTEGRATION_GRAPHICS==='1';
 const graphicsTimeout=Number(process.env.CD_GUIDE_INTEGRATION_TIMEOUT_MS||300000);
 if(graphics)assert.ok(Number.isSafeInteger(graphicsTimeout)&&graphicsTimeout>=30000&&graphicsTimeout<=300000,'Délai graphique compris entre 30000 et 300000 ms requis');
 const result=spawnSync(process.env.CD_GODOT_EXECUTABLE,[...(graphics?[]:['--headless']),...(process.platform==='linux'?['--audio-driver','Dummy']:[]),'--max-fps','120','--path','native/godot','--script',path.resolve(__dirname,'godot-aide-coach-mesure.gd')],{cwd:path.resolve(__dirname,'..'),env:{...process.env,CD_GODOT_SELF_TEST:'0',CD_NODE_EXECUTABLE:process.execPath,CD_GODOT_DATA_DIR:path.join(directory,'PrototypeGodot'),CD_GUIDE_INTEGRATION_CAPTURES:directory,CD_GODOT_SEED:process.env.CD_INTEGRATION_GRAINE||'3'},encoding:'utf8',windowsHide:true,timeout:graphics?graphicsTimeout:DELAI_MS});
 const output=(result.stdout||'')+(result.stderr||'');fs.writeFileSync(path.join(directory,'godot.log'),output);console.log(output.trim());console.log('Preuves raccord : '+directory);
 if(result.error)throw result.error;assert.equal(result.status,0,output);assert.doesNotMatch(output,/SCRIPT ERROR|Parse Error|ERROR:/);
});
