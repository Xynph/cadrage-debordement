'use strict';
// Colonnes des listes de joueurs (Effectif, Tactique) : cliqué-déposé, fenêtre « Colonnes », vue gardée après fermeture.
// CD_COLONNES_CAPTURES=<dossier existant> : jeu rendu (bureau caché de godot-slot.ps1), captures de la Composition.
const {test}=require('node:test'),assert=require('node:assert/strict');
const fs=require('node:fs'),os=require('node:os'),path=require('node:path'),{spawnSync}=require('node:child_process');
test('Vue de colonnes : déplacer, ajouter, retirer, garder après fermeture',{
  skip:!process.env.CD_GODOT_EXECUTABLE&&'SDK Godot requis',
},()=>{
  const output=fs.mkdtempSync(path.join(os.tmpdir(),'oval-colonnes-'));
  const result=spawnSync(process.env.CD_GODOT_EXECUTABLE,[...(process.env.CD_COLONNES_CAPTURES?[]:['--headless']),'--audio-driver','Dummy','--max-fps','120','--path','native/godot','--script',path.resolve(__dirname,'godot-colonnes-vue.gd')],{
    cwd:path.resolve(__dirname,'..'),encoding:'utf8',timeout:420000,
    env:{...process.env,CD_NODE_EXECUTABLE:process.execPath,CD_GODOT_DATA_DIR:path.join(output,'profile'),CD_GODOT_GUIDE_MODULE_TEST:'1',CD_GODOT_SELF_TEST:'0'},
  });
  const log=(result.stdout||'')+(result.stderr||'');console.log(log.trim());
  if(result.error)throw result.error;assert.equal(result.status,0,log);assert.doesNotMatch(log,/SCRIPT ERROR|Parse Error/);
  assert.match(log,/COLONNES \d+ vérifications, 0 échec/);
});
