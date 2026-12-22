'use strict';
// Real main.tscn, worker and isolated profile. Mode Monde : vraie carrière world-champ (club 5), deux semaines jouées.
const assert=require('node:assert/strict'),fs=require('node:fs'),os=require('node:os'),path=require('node:path'),{spawnSync}=require('node:child_process');
const M=require('./helpers/carriere-monde.cjs');
const godot=process.env.CD_GODOT_EXECUTABLE||process.env.CD_GODOT_EXE;
if(!godot||!fs.existsSync(godot)){console.log('SKIP godot-libelles-financiers : SDK Godot absent.');process.exit(0);}
const directory=fs.mkdtempSync(path.join(os.tmpdir(),'cd-libelles-fin-'));
const appData=path.join(directory,'AppData','Roaming'),localData=path.join(directory,'AppData','Local');fs.mkdirSync(appData,{recursive:true});fs.mkdirSync(localData,{recursive:true});
// Plusieurs clubs (paie : Masse totale = Salaires joueurs + Cotisations sur la même semaine de paie) : le 1er est
// audité sur tous les écrans, les suivants sur le Bureau, le Club, les Finances et la salle du conseil.
const CLUBS=(process.env.CD_LIBELLES_CLUBS||'5,12,29').split(',').map(Number);
for(const [rang,club] of CLUBS.entries()){const jeu=M.ouvrir({dataDir:fs.mkdtempSync(path.join(directory,'monde-')),mandatoryPress:false});
 try{
  let m=M.creer(jeu,club);
  for(let j=0;j<(process.env.CD_LIBELLES_JOURNEES?0:14);j++){m=jeu.regler(m);m=jeu.call('advance_day',{fromDate:m.meta.calendarToday});}
  // Captures : CD_LIBELLES_JOURNEES joue autant de matchs (journal et relevés de trésorerie remplis).
  if(process.env.CD_LIBELLES_JOURNEES)m=M.jouer(jeu,m,Number(process.env.CD_LIBELLES_JOURNEES));
  fs.writeFileSync(path.join(directory,rang?'career-'+rang+'.json':'career.json'),jeu.call('export').meta.exportText);}finally{jeu.fermer();fs.rmSync(jeu.dataDir,{recursive:true,force:true});}}
const project=process.env.CD_LIBELLES_PROJECT||path.resolve(__dirname,'../native/godot');
const result=spawnSync(godot,[...(process.env.CD_LIBELLES_GRAPHICS==='1'?[]:['--headless']),'--audio-driver','Dummy','--max-fps','120','--log-file',path.join(directory,'runtime.log'),'--path',project,'--script',path.resolve(__dirname,'godot-libelles-financiers.gd')],{env:{...process.env,APPDATA:appData,LOCALAPPDATA:localData,CD_GODOT_SELF_TEST:'0',CD_NODE_EXECUTABLE:process.execPath,CD_GODOT_DATA_DIR:path.join(directory,'PrototypeGodot'),CD_LIBELLES_ARTIFACTS:directory,CD_LIBELLES_CARRIERES:String(CLUBS.length)},encoding:'utf8',windowsHide:true,timeout:840000});
const output=(result.stdout||'')+(result.stderr||'');fs.writeFileSync(path.join(directory,'godot.log'),output);console.log(output);console.log('Preuves libellés financiers : '+directory);
if(result.error)throw result.error;assert.equal(result.status,0,output);assert.doesNotMatch(output,/SCRIPT ERROR|Parse Error|ERROR:/);
