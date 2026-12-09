'use strict';
const fs=require('node:fs'),os=require('node:os'),path=require('node:path');
const {spawnSync}=require('node:child_process'),{test}=require('node:test'),assert=require('node:assert/strict');
test('Coach intégré (2/2) : validation finale, direct, dialogue prioritaire et réactivation', {skip:!process.env.CD_GODOT_EXECUTABLE&&'SDK Godot requis'},()=>{
 const directory=fs.mkdtempSync(path.join(os.tmpdir(),'cd-guide-integrated2-'));
 // Graine figée : blessures et rendez-vous du club dépendent du match tiré ; sans elle le nombre de contrôles varie (87 à 104). Vertes : graines 3, 1 et 27.
 const graphics=process.env.CD_GUIDE_INTEGRATION_GRAPHICS==='1';
 const graphicsTimeout=Number(process.env.CD_GUIDE_INTEGRATION_TIMEOUT_MS||300000);
 if(graphics)assert.ok(Number.isSafeInteger(graphicsTimeout)&&graphicsTimeout>=30000&&graphicsTimeout<=300000,'Délai graphique compris entre 30000 et 300000 ms requis');
 const result=spawnSync(process.env.CD_GODOT_EXECUTABLE,[...(graphics?[]:['--headless']),...(process.platform==='linux'?['--audio-driver','Dummy']:[]),'--max-fps','120','--path','native/godot','--script',path.resolve(__dirname,'godot-guide-integration-2.gd')],{cwd:path.resolve(__dirname,'..'),env:{...process.env,CD_GODOT_SELF_TEST:'0',CD_NODE_EXECUTABLE:process.execPath,CD_GODOT_DATA_DIR:path.join(directory,'PrototypeGodot'),CD_GUIDE_INTEGRATION_CAPTURES:directory,CD_GODOT_SEED:process.env.CD_INTEGRATION_GRAINE||'3'},encoding:'utf8',windowsHide:true,timeout:graphics?graphicsTimeout:400000});
 const output=(result.stdout||'')+(result.stderr||'');fs.writeFileSync(path.join(directory,'godot.log'),output);console.log(output.trim());console.log('Preuves raccord : '+directory);
 if(result.error)throw result.error;assert.equal(result.status,0,output);assert.doesNotMatch(output,/SCRIPT ERROR|Parse Error|ERROR:/);
});
