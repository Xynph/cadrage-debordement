'use strict';
const assert = require('node:assert/strict');
const {spawnSync} = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const {test} = require('node:test');
const godot = process.env.CD_GODOT_EXECUTABLE;
test('Sélections : convocations groupées par sélection, compte juste, page fixe, frise lisible à 1280', {
  skip:!godot && 'SDK Godot requis',
},()=>{
  // CD_CONVOC_CAPTURES (dossier) : fenêtre réelle et captures 1280×720 / 2560×1440 ; sinon sans affichage.
  const captures = process.env.CD_CONVOC_CAPTURES || '';
  if (captures) fs.mkdirSync(captures,{recursive:true});
  const affichage = captures ? ['--rendering-method','gl_compatibility','--windowed','--resolution','1280x720'] : ['--headless'];
  const result = spawnSync(godot,[...affichage,'--audio-driver','Dummy','--max-fps','60','--path','native/godot','--script',path.resolve(__dirname,'godot-convocations-groupees.gd')],
    {cwd:path.resolve(__dirname,'..'),encoding:'utf8',timeout:240000,env:{...process.env,CD_GODOT_SELF_TEST:'0',CD_GODOT_GUIDE_MODULE_TEST:'1',
      CD_NODE_EXECUTABLE:process.execPath,CD_GODOT_DATA_DIR:fs.mkdtempSync(path.join(os.tmpdir(),'oval-convocations-groupees-')),CD_CONVOC_CAPTURES:captures}});
  const log=(result.stdout||'')+(result.stderr||'');
  console.log(log.trim());
  if(result.error)throw result.error;
  assert.equal(result.status,0,log);assert.doesNotMatch(log,/SCRIPT ERROR|Parse Error|ERROR:/);
  assert.match(log,/CONVOCATIONS_GROUPEES.*"failures":\[\]/);
});
