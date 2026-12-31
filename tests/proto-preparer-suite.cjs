'use strict';
const {test}=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),os=require('node:os'),path=require('node:path'),{spawnSync}=require('node:child_process');
test('atelier raccordé : vrais menus, vrai pont et vrai worker',()=>{
 const graphics=true,profile=fs.mkdtempSync(path.join(os.tmpdir(),'oval-planner-godot-'));
 const r=spawnSync(process.env.CD_GODOT_EXECUTABLE,[...(graphics?['--display-driver','x11','--rendering-method','gl_compatibility','--windowed','--resolution','1920x1080']:['--headless']),'--audio-driver','Dummy','--max-fps','30','--path',path.resolve(__dirname,'../native/godot'),'--script',path.join(__dirname,'proto-preparer-suite.gd')],{encoding:'utf8',timeout:1100000,env:{...process.env,CD_NODE_EXECUTABLE:process.execPath,CD_GODOT_SELF_TEST:'0',CD_GODOT_GUIDE_MODULE_TEST:'1',CD_GODOT_SEED:'27',CD_GODOT_DATA_DIR:profile}});
 const log=(r.stdout||'')+(r.stderr||'');console.log(log);console.log('Profil de recette : '+profile);assert.equal(r.status,0,log);assert.doesNotMatch(log,/SCRIPT ERROR|Parse Error|ERROR:|Assertion failed/);
});
