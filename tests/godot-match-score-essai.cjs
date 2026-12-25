'use strict';
process.env.CD_MATCH_3D = '1'; // Cette suite couvre aussi le match 3D, coupé dans le jeu (native/godot/match_3d.gd).
// Bandeau du score pendant un essai 3D, carrière Monde : l'ancien score jusqu'à l'aplati, le nouveau score à
// l'instant de la légende (+5), la transformation vue (+2) ; bandeau 2D de l'entracte cohérent.
// Graine 3 par défaut (CD_SCORE_GRAINE) ; minutes jouées : CD_SCORE_MINUTES.
const fs=require('node:fs'),os=require('node:os'),path=require('node:path'),assert=require('node:assert/strict');
const {spawnSync}=require('node:child_process');
const godot=process.env.CD_GODOT_EXECUTABLE||process.env.CD_GODOT_EXE;
if(!godot||!fs.existsSync(godot)){console.log('SKIP godot-match-score-essai : SDK Godot absent (CD_GODOT_EXECUTABLE/CD_GODOT_EXE).');process.exit(0);}
const directory=fs.mkdtempSync(path.join(os.tmpdir(),'cd-score-essai-'));
{
  require('./helpers/carrieres-godot.cjs').copier('direct', 'monde.json', path.join(directory, 'monde.json'));
}
// Préparation seule pour rejouer exactement cette carrière avec la sonde graphique.
if(process.env.CD_SCORE_EXPORT){
 const target=process.env.CD_SCORE_EXPORT;
 assert.ok(path.isAbsolute(target),'CD_SCORE_EXPORT : chemin absolu requis');
 fs.copyFileSync(path.join(directory,'monde.json'),target,fs.constants.COPYFILE_EXCL);
 fs.rmSync(directory,{recursive:true,force:true});
 console.log('Export jetable world-champ, graine 7, club 0 : '+target);process.exit(0);
}
const env={...process.env,CD_GODOT_SELF_TEST:'0',CD_NODE_EXECUTABLE:process.execPath,CD_GODOT_DATA_DIR:path.join(directory,'score_essai','PrototypeGodot'),CD_MATCH_TEMPS_FORTS_ARTIFACTS:directory,
 CD_MATCH_TEMPS_FORTS_MODE:'score_essai',CD_MATCH_TEMPS_FORTS:'1',CD_MATCH_TEMPS_FORTS_HORLOGE:'eclair',CD_MATCH_TEMPS_FORTS_VITESSE:'4',CD_GODOT_SEED:process.env.CD_SCORE_GRAINE||'3',CD_SCORE_MINUTES:process.env.CD_SCORE_MINUTES||'30'};
for(const name of ['CD_MODES_HERITES','CD_MATCH_TEMPS_FORTS_NIVEAU','CD_MATCH_GESTES','CD_MATCH_CHOREGRAPHE','CD_MATCH_TEMPS_FORTS_ENTRACTE'])delete env[name];
const result=spawnSync(godot,[...(process.env.CD_SCORE_CAPTURES?[]:['--headless']),'--max-fps','60','--path',path.resolve(__dirname,'../native/godot'),'--script',path.resolve(__dirname,'godot-match-temps-forts.gd')],{env,encoding:'utf8',windowsHide:true,timeout:1200000});
const output=(result.stdout||'')+(result.stderr||'');console.log(output);
if(result.error)throw result.error;assert.equal(result.status,0,output);assert.doesNotMatch(output,/SCRIPT ERROR|Parse Error/);
const report=JSON.parse(fs.readFileSync(path.join(directory,'report-score_essai.json'),'utf8'));
assert.deepEqual(report.failures,[]);assert.ok(report.checks>=4,'contrôles : '+report.checks);
console.log('Score pendant l\'essai (Monde) : contrôles '+report.checks);
fs.rmSync(directory,{recursive:true,force:true});
