'use strict';
// Menu pause « Carte de pause » : contenu, clavier, double clic, tailles, match, sélectionneur et actions, dans la
// vraie application (tests/godot-menu-pause.gd). CD_MENU_PAUSE_CAPTURES=<dossier> : captures avec un rendu réel.
const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),os=require('node:os'),path=require('node:path'),{spawnSync}=require('node:child_process');
const godot=process.env.CD_GODOT_EXECUTABLE;
test('Menu pause : carte de la carrière, clavier gardé, aucune sortie nouvelle en match',{skip:!godot&&'SDK Godot requis'},()=>{
 const output=fs.mkdtempSync(path.join(os.tmpdir(),'rl27-menupause-'));
 const profile=fs.mkdtempSync(path.join(os.tmpdir(),'rl27-menupause-profil-'));
 const rendu=process.env.CD_MENU_PAUSE_CAPTURES?['--rendering-driver','opengl3','--resolution','1920x1080']:['--headless'];
 try{
  const result=spawnSync(godot,[...rendu,'--audio-driver','Dummy','--path','native/godot','--log-file',path.join(output,'engine.log'),'--script',path.resolve(__dirname,'godot-menu-pause.gd')],{cwd:path.resolve(__dirname,'..'),encoding:'utf8',timeout:240000,env:{...process.env,CD_GODOT_SELF_TEST:'0',CD_GODOT_GUIDE_MODULE_TEST:'1',CD_NODE_EXECUTABLE:process.env.CD_NODE_EXECUTABLE||process.execPath,CD_GODOT_DATA_DIR:profile,CD_MENU_PAUSE_OUTPUT:output}});
  const log=(result.stdout||'')+(result.stderr||'');console.log(log.trim().split('\n').slice(-40).join('\n'));
  if(result.error)throw result.error;
  assert.equal(result.status,0,log);assert.doesNotMatch(log,/SCRIPT ERROR|Parse Error/);
  const report=JSON.parse(fs.readFileSync(path.join(output,'report.json'),'utf8'));
  assert.deepEqual(report.failures,[]);assert.ok(report.checks>=60,'contrôles exécutés : '+report.checks);
 }finally{fs.rmSync(output,{recursive:true,force:true});fs.rmSync(profile,{recursive:true,force:true});}
});
