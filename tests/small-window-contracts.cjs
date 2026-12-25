'use strict';
process.env.CD_MATCH_3D = '1'; // Cette suite couvre aussi le match 3D, coupé dans le jeu (native/godot/match_3d.gd).
const {test}=require('node:test');
const assert=require('node:assert/strict');
const fs=require('node:fs'),os=require('node:os'),path=require('node:path');
const {spawnSync}=require('node:child_process');
const godot=process.env.CD_GODOT_EXECUTABLE;
const output=process.env.CD_SMALL_CONTRACT_OUTPUT||fs.mkdtempSync(path.join(os.tmpdir(),'small-window-contracts-'));
function run(shared){
 const resizing=shared==='resize';
 const destination=path.join(output,resizing?'open-contract-resize':(shared?'shared':'contracts'));fs.mkdirSync(destination,{recursive:true});
 const graphics=process.env.CD_SMALL_CONTRACT_GRAPHICS==='1';
 const args=[...(graphics?['--display-driver','x11','--rendering-method','gl_compatibility','--windowed']:['--headless','--fixed-fps','30']),'--audio-driver','Dummy','--max-fps','30','--path','native/godot','--script',path.resolve(__dirname,'small-window-contracts.gd')];
 const result=spawnSync('flock',['/tmp/rg27-godot-sdk.lock','timeout','90',godot,...args],{cwd:path.resolve(__dirname,'..'),encoding:'utf8',timeout:600000,env:{...process.env,CD_SMALL_CONTRACT_OUTPUT:destination,CD_SMALL_CONTRACT_RESIZE:resizing?'1':'0',CD_SMALL_CONTRACT_SHARED:shared?'1':'0',CD_SMALL_CONTRACT_ONLY_SHARED:shared?'1':'0',CD_GODOT_DATA_DIR:fs.mkdtempSync(path.join(os.tmpdir(),'small-contract-profile-'))}});
 const log=(result.stdout||'')+(result.stderr||'');fs.writeFileSync(path.join(destination,'godot.log'),log);
 console.log('Preuves petits écrans : '+destination);
 if(result.error)throw result.error;
 assert.equal(result.status,0,log);
 assert.doesNotMatch(log,/SCRIPT ERROR|Parse Error|ERROR:/);
 const report=JSON.parse(fs.readFileSync(path.join(destination,'report.json'),'utf8'));
 assert.deepEqual(report.failures,[]);
 // Accord de Léo via le directeur, 30/11 : 5 résolutions × prolongation seule (l'offre de recrutement est l'écran Contrat, voir le .gd).
 assert.equal(report.reports.length,shared?0:5);
 assert.equal(report.shared_reports.length,resizing?3:(shared?27:0));
 if(resizing){assert.equal(report.resize_report.stages.length,3);assert.equal(new Set(report.resize_report.stages.map(stage=>stage.dialog_id)).size,1);}
 if(graphics){assert.equal(report.display,'X11');assert.equal(fs.readdirSync(destination).filter(name=>name.endsWith('.png')).length,resizing?0:(shared?27:5));}
}
test('Contract dialogs fit supported windows and essential controls remain reachable',{skip:!godot&&'SDK Godot requis'},()=>run(false));
test('Shared dialog fitting preserves confirmations, file pickers, preferences and resizing',{skip:(!godot&&'SDK Godot requis')||(process.env.CD_SMALL_CONTRACT_SHARED==='0'&&'contrats seuls demandés')},()=>run(true));

test('Open contract preserves typed terms and keyboard access through live resizing',{skip:!godot&&'SDK Godot requis'},()=>run('resize'));
