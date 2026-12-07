'use strict';
// Réunion du groupe (lot 6) : l'invitation de la Réception ouvre le même panneau de droite, capitaine en fiche, voix discordante
// signée de son nom, pilules étiquetées par la décision, clic = conversation_groupe_dire sans Confirmer, deux échanges au plus,
// scène obligatoire, bilan en tendances sans chiffre, repli sur l'ancien écran ; Reste B : « Discuter » porte le courrier en attente.
const assert=require('node:assert/strict'),path=require('node:path'),{spawnSync}=require('node:child_process');
const sdk=process.env.CD_GODOT_EXECUTABLE||process.env.CD_GODOT_EXE;
if(!sdk){console.log('SKIP godot-conversations-groupe-ecran : SDK Godot requis.');process.exit(0);}
const result=spawnSync(sdk,['--headless','--audio-driver','Dummy','--path',path.resolve(__dirname,'../native/godot'),'--script',path.resolve(__dirname,'godot-conversations-groupe-ecran.gd')],
 {encoding:'utf8',timeout:90000,env:{...process.env,CD_GODOT_SELF_TEST:'0',CD_GODOT_GUIDE_MODULE_TEST:'1'}});
const log=(result.stdout||'')+(result.stderr||'');console.log(log);
if(result.error)throw result.error;assert.equal(result.status,0,log);assert.doesNotMatch(log,/SCRIPT ERROR|Parse Error|ERROR:/);assert.match(log,/CONVERSATIONS_GROUPE_ECRAN checks=\d+ failures=0/);
