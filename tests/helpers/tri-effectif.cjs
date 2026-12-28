'use strict';
// Lanceur commun des deux suites du tri de l'Effectif. Chaque suite lit elle-même process.env.CD_GODOT_EXECUTABLE : c'est ce
// qui la fait entrer dans les lots Godot (ci/shard-tests.cjs, godotTestFiles).
const assert=require('node:assert/strict');
const {spawnSync}=require('node:child_process');
const fs=require('node:fs'),os=require('node:os'),path=require('node:path');
const {test}=require('node:test');
module.exports=(titre,script,godot,controle=()=>{})=>test(titre,{skip:!godot&&'SDK Godot requis'},()=>{
 const output=process.env.CD_SQUAD_SORT_OUTPUT||fs.mkdtempSync(path.join(os.tmpdir(),'oval-squad-sort-'));
 const profile=fs.mkdtempSync(path.join(os.tmpdir(),'oval-squad-profile-'));fs.mkdirSync(output,{recursive:true});
 const graphics=process.env.CD_SQUAD_SORT_GRAPHICS==='1';
 const result=spawnSync(godot,[...(graphics?['--display-driver','x11','--rendering-method','gl_compatibility','--windowed','--resolution','2560x1440']:['--headless']),'--audio-driver','Dummy','--max-fps','120','--path','native/godot','--log-file',path.join(output,'engine.log'),'--script',path.resolve(__dirname,'..',script)],{
  cwd:path.resolve(__dirname,'../..'),encoding:'utf8',timeout:180000,env:{...process.env,CD_GODOT_SELF_TEST:'0',CD_GODOT_GUIDE_MODULE_TEST:'1',CD_NODE_EXECUTABLE:process.execPath,CD_GODOT_DATA_DIR:profile,CD_SQUAD_SORT_OUTPUT:output}});
 const log=(result.stdout||'')+(result.stderr||'');fs.writeFileSync(path.join(output,'godot.log'),log);console.log(log.trim());console.log('Preuves tri effectif : '+output);
 if(result.error)throw result.error;assert.equal(result.status,0,log);assert.doesNotMatch(log,/SCRIPT ERROR|Parse Error|ERROR:/);
 const report=JSON.parse(fs.readFileSync(path.join(output,'report.json'),'utf8'));assert.deepEqual(report.failures,[]);controle(report);
});
