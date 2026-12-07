'use strict';
// Conversations avec le staff (lot 4) : carte « Discuter » de la fiche staff, même panneau de droite que les joueurs, Niveau en
// lettre, aucun chiffre, clic = conversation_staff_dire sans Confirmer, scène obligatoire, pied de page caché puis revenu, bilan
// « Attitude » et « Conseil suivi », ancienne partie sans conversationsStaff intacte.
const assert=require('node:assert/strict'),path=require('node:path'),{spawnSync}=require('node:child_process');
const sdk=process.env.CD_GODOT_EXECUTABLE||process.env.CD_GODOT_EXE;
if(!sdk){console.log('SKIP godot-conversations-staff-ecran : SDK Godot requis.');process.exit(0);}
const result=spawnSync(sdk,['--headless','--audio-driver','Dummy','--path',path.resolve(__dirname,'../native/godot'),'--script',path.resolve(__dirname,'godot-conversations-staff-ecran.gd')],
 {encoding:'utf8',timeout:90000,env:{...process.env,CD_GODOT_SELF_TEST:'0',CD_GODOT_GUIDE_MODULE_TEST:'1'}});
const log=(result.stdout||'')+(result.stderr||'');console.log(log);
if(result.error)throw result.error;assert.equal(result.status,0,log);assert.doesNotMatch(log,/SCRIPT ERROR|Parse Error|ERROR:/);assert.match(log,/CONVERSATIONS_STAFF_ECRAN checks=\d+ failures=0/);
