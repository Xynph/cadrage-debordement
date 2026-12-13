'use strict';
// Écran de conversation (lot 2) : panneau de droite, bulles dans l'ordre, clic = commande sans confirmation, aucun chiffre d'effet,
// scène obligatoire (avance bloquée, clavier avalé), bilan en tendances et bouton Fermer, reprise après rechargement.
const assert=require('node:assert/strict'),path=require('node:path'),{spawnSync}=require('node:child_process');
const sdk=process.env.CD_GODOT_EXECUTABLE||process.env.CD_GODOT_EXE;
if(!sdk){console.log('SKIP godot-conversations-ecran : SDK Godot requis.');process.exit(0);}
const result=spawnSync(sdk,['--headless','--audio-driver','Dummy','--path',path.resolve(__dirname,'../native/godot'),'--script',path.resolve(__dirname,'godot-conversations-ecran.gd')],
 {encoding:'utf8',timeout:90000,env:{...process.env,CD_GODOT_SELF_TEST:'0',CD_GODOT_GUIDE_MODULE_TEST:'1'}});
const log=(result.stdout||'')+(result.stderr||'');console.log(log);
if(result.error)throw result.error;assert.equal(result.status,0,log);assert.doesNotMatch(log,/SCRIPT ERROR|Parse Error|ERROR:/);assert.match(log,/CONVERSATIONS_ECRAN checks=\d+ failures=0/);
