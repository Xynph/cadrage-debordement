'use strict';
const fs=require('node:fs'),os=require('node:os'),path=require('node:path');
const {spawnSync}=require('node:child_process');
const godot=process.env.CD_GODOT_EXECUTABLE||process.env.CD_GODOT_EXE;
if(!godot||!fs.existsSync(godot)){console.log('SKIP godot-echelle-attributs : SDK Godot absent (CD_GODOT_EXECUTABLE/CD_GODOT_EXE).');process.exit(0);}
const dossier=fs.mkdtempSync(path.join(os.tmpdir(),'cd-echelle-'));
const r=spawnSync(godot,['--headless','--audio-driver','Dummy','--path',path.resolve(__dirname,'../native/godot'),'--script',path.resolve(__dirname,'godot-echelle-attributs.gd')],{env:{...process.env,CD_NODE_EXECUTABLE:process.execPath,CD_ECHELLE_TEST_DIR:dossier},encoding:'utf8',windowsHide:true,timeout:120000});
const sortie=(r.stdout||'')+(r.stderr||'');
fs.rmSync(dossier,{recursive:true,force:true});
process.stdout.write(sortie);
if(r.status!==0||!/echelle-attributs: OK/.test(sortie)){console.error('ÉCHEC godot-echelle-attributs');process.exit(1);}
console.log('OK godot-echelle-attributs');
