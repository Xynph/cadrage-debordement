'use strict';
const assert = require('node:assert/strict');
const {spawnSync} = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const {test} = require('node:test');
const godot = process.env.CD_GODOT_EXE || process.env.CD_GODOT_EXECUTABLE;
test('sélectionneur seul : les 15 maillots ouvrent la fiche du joueur, même ceux de l’effectif du club', {
  skip:!godot && 'SDK Godot requis',
},()=>{
  const profil = fs.mkdtempSync(path.join(os.tmpdir(),'cd-nation-xv-'));
  try {
    // Graine figée : France, deux joueurs du XV (lnr:2449, lnr:2450) figurent aussi dans l'effectif du club 102.
    const result = spawnSync(godot,['--headless','--audio-driver','Dummy','--max-fps','120','--path','native/godot','--script',path.resolve(__dirname,'godot-nation-xv-clics.gd')],
      {cwd:path.resolve(__dirname,'..'),windowsHide:true,encoding:'utf8',timeout:300000,env:{...process.env,CD_GODOT_SELF_TEST:'0',
        CD_NODE_EXECUTABLE:process.execPath,CD_GODOT_DATA_DIR:profil,CD_GODOT_SEED:'4242'}});
    const log=(result.stdout||'')+(result.stderr||'');
    console.log(log.trim());
    if(result.error)throw result.error;
    assert.equal(result.status,0,log);assert.doesNotMatch(log,/SCRIPT ERROR|Parse Error/);
    assert.match(log,/NATION_XV_CLICS \d+ controles, 0 echec/);
  } finally { fs.rmSync(profil,{recursive:true,force:true}); }
});
