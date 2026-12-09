'use strict';
const assert=require('node:assert/strict');
const {spawnSync}=require('node:child_process');
const fs=require('node:fs');
const os=require('node:os');
const path=require('node:path');
const {test}=require('node:test');
const godot=process.env.CD_GODOT_EXECUTABLE;
test('Comparateur de joueurs : logique du second choix, mémoire A/B et écarts sans nouvelle règle',{skip:!godot&&'SDK Godot requis'},()=>{
 const result=spawnSync(godot,['--headless','--path','native/godot','--script',path.resolve(__dirname,'godot-comparateur-joueurs.gd')],{cwd:path.resolve(__dirname,'..'),encoding:'utf8',timeout:30000});
 const output=(result.stdout||'')+(result.stderr||'');console.log(output.trim());if(result.error)throw result.error;
 assert.equal(result.status,0,output);assert.doesNotMatch(output,/SCRIPT ERROR|Parse Error|ERROR:/);
});
// Vrai écran (carrière Monde), toujours lancé avec le SDK : case de droite « Choisir un joueur » à l'ouverture depuis
// l'Effectif et la fiche joueur, second joueur choisi par de vrais clics ; joueur du marché contre mon joueur (noms longs),
// en 1440p et 720p. Captures en plus (rendu x11) : CD_COMPARATEUR_CAPTURE=<dossier>.
const dossier=process.env.CD_COMPARATEUR_CAPTURE;
test('Comparateur de joueurs : vrai écran, case B vide puis second joueur au clic',{skip:!godot&&'SDK Godot requis'},()=>{
 const Monde=require('./helpers/carriere-monde.cjs');
 const racine=fs.mkdtempSync(path.join(os.tmpdir(),'cd-comparateur-'));
 const sauvegarde=path.join(racine,'comparateur.json');
 const jeu=Monde.ouvrir({testVm:true});
 try{Monde.creer(jeu,102);fs.writeFileSync(sauvegarde,jeu.call('export').meta.exportText);}finally{jeu.fermer();}
 if(dossier)fs.mkdirSync(dossier,{recursive:true});
 const affichage=dossier?['--display-driver',process.platform==='win32'?'windows':'x11','--rendering-method','gl_compatibility','--windowed','--resolution','1920x1080']:['--headless'];
 const run=spawnSync(godot,[...affichage,'--max-fps','120','--audio-driver','Dummy','--path',path.resolve(__dirname,'../native/godot'),'--script',path.resolve(__dirname,'godot-comparateur-joueurs.gd')],{
  windowsHide:true,encoding:'utf8',timeout:900000,
  env:{...process.env,CD_GODOT_SEED:process.env.CD_GODOT_SEED||'777',CD_GODOT_SELF_TEST:'0',CD_GODOT_GUIDE_MODULE_TEST:'1',CD_NODE_EXECUTABLE:process.execPath,CD_GODOT_DATA_DIR:path.join(racine,'PrototypeGodot'),CD_COMPARATEUR_SAUVEGARDE:sauvegarde,CD_COMPARATEUR_CAPTURE:dossier?path.resolve(dossier):''},
 });
 const log=(run.stdout||'')+(run.stderr||'');fs.writeFileSync(path.join(racine,'godot.log'),log);console.log(log);
 fs.rmSync(sauvegarde,{force:true});
 if(run.error)throw run.error;
 assert.equal(run.status,0,'Godot : '+log.slice(-1500));
 assert.match(log,/COMPARATEUR ÉCRANS\s*:\s*\d+ contrôles ; 0 échecs\b/);
 assert.doesNotMatch(log,/SCRIPT ERROR|Parse Error/);
 if(dossier)assert.ok(fs.readdirSync(dossier).filter(f=>f.endsWith('.png')).length>=12,'12 captures PNG attendues (trois tailles)');
});
