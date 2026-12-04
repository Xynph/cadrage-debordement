'use strict';
// Bilan de saison en lettres (relève, fenêtres, mur des joueurs) : tests/godot-tris-lettre-bilan.gd.
// Sans fenêtre par défaut (mode de la CI) ; CD_TRIS_BILAN_CAPTURES=<dossier> lance Godot avec rendu et enregistre les captures.
const {test}=require('node:test');
const assert=require('node:assert/strict');
const fs=require('node:fs');
const os=require('node:os');
const path=require('node:path');
const {spawnSync}=require('node:child_process');
const godot=process.env.CD_GODOT_EXECUTABLE||process.env.CD_GODOT_EXE;
const repository=path.resolve(__dirname,'..');

test('Bilan de saison en lettres : aucun chiffre caché, tri par crans de lettre, flèches d\'après les lettres',{
  skip:!godot&&'SDK Godot requis (CD_GODOT_EXECUTABLE)',timeout:240000
},()=>{
  const temporary=fs.mkdtempSync(path.join(os.tmpdir(),'cd-tris-bilan-'));
  const captures=process.env.CD_TRIS_BILAN_CAPTURES?path.resolve(process.env.CD_TRIS_BILAN_CAPTURES):'';
  const result=spawnSync(godot,[...(captures?['--resolution','1280x720']:['--headless']),
    '--audio-driver','Dummy','--log-file',path.join(temporary,'runtime.log'),
    '--path',path.join(repository,'native/godot'),'--script',path.join(__dirname,'godot-tris-lettre-bilan.gd')],{
    cwd:repository,env:{...process.env,
      XDG_DATA_HOME:path.join(temporary,'data'),XDG_CONFIG_HOME:path.join(temporary,'config'),XDG_CACHE_HOME:path.join(temporary,'cache'),
      APPDATA:path.join(temporary,'appdata'),LOCALAPPDATA:path.join(temporary,'localappdata'),TEMP:path.join(temporary,'tmp'),TMP:path.join(temporary,'tmp'),
      CD_NODE_EXECUTABLE:process.execPath,CD_GODOT_SELF_TEST:'0',CD_GODOT_DATA_DIR:path.join(temporary,'profile'),CD_TRIS_BILAN_CAPTURES:captures},
    encoding:'utf8',windowsHide:true,timeout:220000,maxBuffer:16*1024*1024
  });
  const output=(result.stdout||'')+(result.stderr||'');
  console.log(output.trim());
  if(result.error)throw result.error;
  assert.equal(result.status,0,output);
  assert.match(output,/TRIS_BILAN_CHECKS \{"checks":\d+,"failures":\[\]\}/);
  assert.doesNotMatch(output,/SCRIPT ERROR|Parse Error|ERROR:|instances were leaked/,'Aucune erreur de script ni de moteur');
});
