'use strict';
const assert = require('node:assert/strict');
const {spawnSync} = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const {test} = require('node:test');
const godot = process.env.CD_GODOT_EXECUTABLE;
test('fiche nationale : vrais clics (convoqués, compétitions, bilan, classement mondial) et écran d’arrivée', {
  skip:!godot && 'SDK Godot requis',
},()=>{
  const result = spawnSync(godot,['--headless','--audio-driver','Dummy','--max-fps','60','--path','native/godot','--script',path.resolve(__dirname,'godot-nation-liens.gd')],
    {cwd:path.resolve(__dirname,'..'),encoding:'utf8',timeout:150000,env:{...process.env,CD_GODOT_SELF_TEST:'0',CD_GODOT_GUIDE_MODULE_TEST:'1',
      CD_NODE_EXECUTABLE:process.execPath,CD_GODOT_DATA_DIR:fs.mkdtempSync(path.join(os.tmpdir(),'oval-nation-liens-'))}});
  const log=(result.stdout||'')+(result.stderr||'');
  console.log(log.trim());
  if(result.error)throw result.error;
  assert.equal(result.status,0,log);assert.doesNotMatch(log,/SCRIPT ERROR|Parse Error|ERROR:/);
  assert.match(log,/NATION_LIENS.*"failures":\[\]/);
});
