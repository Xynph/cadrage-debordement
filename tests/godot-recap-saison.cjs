'use strict';
// Récap de la saison passée (scène plein écran de fin de saison) : tests/godot-recap-saison.gd.
// Sans fenêtre par défaut (mode de la CI) ; CD_RECAP_CAPTURES=<dossier> lance Godot avec rendu et enregistre les
// captures des écrans à 2560 × 1440 et 1920 × 1080 pour les deux saisons de test (réussie, ratée).
const {test}=require('node:test');
const assert=require('node:assert/strict');
const fs=require('node:fs');
const os=require('node:os');
const path=require('node:path');
const {spawnSync}=require('node:child_process');
const godot=process.env.CD_GODOT_EXECUTABLE||process.env.CD_GODOT_EXE;
const repository=path.resolve(__dirname,'..');

test('Récap de la saison passée : ouverture, navigation, petites fenêtres, nouvelle saison',{
  skip:!godot&&'SDK Godot requis (CD_GODOT_EXECUTABLE)',timeout:240000
},()=>{
  const temporary=fs.mkdtempSync(path.join(os.tmpdir(),'cd-recap-saison-'));
  const captures=process.env.CD_RECAP_CAPTURES?path.resolve(process.env.CD_RECAP_CAPTURES):'';
  const result=spawnSync(godot,[...(captures?['--resolution','2560x1440']:['--headless']),
    '--audio-driver','Dummy','--log-file',path.join(temporary,'runtime.log'),
    '--path',path.join(repository,'native/godot'),'--script',path.join(__dirname,'godot-recap-saison.gd')],{
    cwd:repository,env:{...process.env,
      XDG_DATA_HOME:path.join(temporary,'data'),XDG_CONFIG_HOME:path.join(temporary,'config'),XDG_CACHE_HOME:path.join(temporary,'cache'),
      APPDATA:path.join(temporary,'appdata'),LOCALAPPDATA:path.join(temporary,'localappdata'),TEMP:path.join(temporary,'tmp'),TMP:path.join(temporary,'tmp'),
      CD_NODE_EXECUTABLE:process.execPath,CD_GODOT_SELF_TEST:'0',CD_GODOT_DATA_DIR:path.join(temporary,'profile'),CD_RECAP_CAPTURES:captures},
    encoding:'utf8',windowsHide:true,timeout:220000,maxBuffer:16*1024*1024
  });
  const output=(result.stdout||'')+(result.stderr||'');
  console.log(output.trim());
  if(result.error)throw result.error;
  assert.equal(result.status,0,output);
  assert.match(output,/RECAP_SAISON_CHECKS \{"checks":\d+,"failures":\[\]\}/);
  assert.doesNotMatch(output,/SCRIPT ERROR|Parse Error|ERROR:|instances were leaked/,'Aucune erreur de script ni de moteur');
});
