'use strict';
const {test}=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),os=require('node:os'),path=require('node:path'),{spawnSync}=require('node:child_process');
const godot=process.env.CD_GODOT_EXECUTABLE;
test('Négociations1440 : vraie contre-offre, retrait, annulation et signature confirmée',{skip:!godot&&'SDK Godot requis'},()=>{
 const output=process.env.CD_CONTRACT_NEGOTIATION_OUTPUT||fs.mkdtempSync(path.join(os.tmpdir(),'oval-negotiation-'));fs.mkdirSync(output,{recursive:true});
 const graphics=process.env.CD_CONTRACT_NEGOTIATION_GRAPHICS==='1';
 // Carrière fixe : tirée au hasard, environ une sur dix (graines 12, 13, 15…) n'a qu'un seul joueur prolongeable
 // au-dessus de 2 000 €, et le parcours en demande deux (signature, puis retrait). La graine 4242 en a deux.
 const graine='4242';
 const result=spawnSync(godot,[...(graphics?['--display-driver','x11','--rendering-method','gl_compatibility','--windowed','--resolution','2560x1440']:['--headless']),'--audio-driver','Dummy','--max-fps','60','--path','native/godot','--log-file',path.join(output,'engine.log'),'--script',path.resolve(__dirname,'godot-contract-negotiation.gd')],{cwd:path.resolve(__dirname,'..'),encoding:'utf8',timeout:180000,env:{...process.env,CD_GODOT_SELF_TEST:'0',CD_GODOT_SEED:process.env.CD_CONTRACT_NEGOTIATION_GRAINE||graine,CD_NODE_EXECUTABLE:process.execPath,CD_GODOT_DATA_DIR:fs.mkdtempSync(path.join(os.tmpdir(),'oval-negotiation-profile-')),CD_CONTRACT_NEGOTIATION_OUTPUT:output}});
 const log=(result.stdout||'')+(result.stderr||'');fs.writeFileSync(path.join(output,'godot.log'),log);console.log(log);console.log('Preuves négociations : '+output);if(result.error)throw result.error;assert.equal(result.status,0,log);assert.doesNotMatch(log,/SCRIPT ERROR|Parse Error|ERROR:/);assert.deepEqual(JSON.parse(fs.readFileSync(path.join(output,'report.json'),'utf8')).failures,[]);
});
