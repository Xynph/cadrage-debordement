'use strict';
const fs=require('node:fs'),os=require('node:os'),path=require('node:path'),zlib=require('node:zlib'),{spawnSync}=require('node:child_process');
const d=fs.mkdtempSync(path.join(os.tmpdir(),'gabi-'));fs.writeFileSync(d+'/j.json',zlib.brotliDecompressSync(fs.readFileSync(__dirname+'/fixtures/gabi-demi-saison.json.br')));
for(const [n,g] of [['avant','res://guide_avant/'],['apres','res://guide/']]){
 const r=spawnSync(process.env.CD_GODOT_EXECUTABLE,['--headless','--audio-driver','Dummy','--path',path.resolve(__dirname,'../native/godot'),'--script',path.resolve(__dirname,'godot-gabi-variete.gd')],{encoding:'utf8',timeout:200000,env:{...process.env,CD_GODOT_SELF_TEST:'0',CD_GODOT_DATA_DIR:d,CD_GABI_JOURS:d+'/j.json',CD_GABI_SORTIE:d+'/'+n+'.json',CD_GABI_GUIDE:g}});
 console.log(n,r.status,(r.stdout+r.stderr).slice(-1500));
 fs.copyFileSync(d+'/'+n+'.json',process.env.RUNNER_TEMP+'/resultats/gabi-'+n+'.json');
}
