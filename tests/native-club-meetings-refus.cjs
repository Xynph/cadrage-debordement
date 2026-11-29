'use strict';
// Rendez-vous du club obligatoires (carrière Monde, world-champ) : un refus dit QUEL rendez-vous attend et OÙ le trouver.
// Recette native du 16/11/2026 : en début de carrière, toutes les décisions (et l'ouverture des invitations) étaient
// refusées par « terminez le rendez-vous en attente » sans nommer le rendez-vous. Depuis le 29/11/2026 (fin de la conférence de presse), le premier rendez-vous est le point avec la direction.
const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path'),os=require('node:os');
const {createBridge}=require('../native/engine/worker.cjs');
const root=fs.mkdtempSync(path.join(os.tmpdir(),'cd-meeting-refus-'));let seq=0,bridge,model;
const call=(command,payload={})=>bridge.handle({id:++seq,command,payload});
function good(command,payload={}){const r=call(command,payload);assert.equal(r.ok,true,command+': '+r.error);model=r.model;return model;}
function refused(command,payload={}){const r=call(command,payload);assert.equal(r.ok,false,command+' doit être refusé');return r.error;}
const room=()=>model.clubLife.clubMeetings.scene;
try{
 bridge=createBridge({dataDir:path.join(root,'carriere'),seed:321,now:1700000000000});
 good('new_career',{mode:'world-champ',club:1});
 assert.equal(room().kind,'board','Le premier rendez-vous est le point avec la direction');assert.equal(model.clubLife.press.conference.available,false);

 // 1. Point avec la direction en attente : le refus le nomme.
 const tactics=model.tactics,invitation=(model.clubLife.sceneInvitations?.invitations||[]).find(e=>e.status==='pending');
 const attente=refused('set_tactics',{attack:tactics.attacks[1]?.id||tactics.attack,defense:tactics.defense});
 assert.match(attente,/^Rendez-vous du club : /,attente);
 assert.match(attente,/direction/i,'Le refus nomme le rendez-vous avec la direction : '+attente);
 assert.doesNotMatch(attente,/termine le rendez-vous en attente/,'Plus de message générique');
 if(invitation){
  const open=refused('scene_invitation_open',{id:invitation.id});
  assert.match(open,/direction/i,'Ouvrir une invitation est refusé avec le même rendez-vous nommé : '+open);
 }

 // 2. Point tenu mais salle pas refermée : le refus demande « Continuer ».
 good('club_meeting_ack',{meetingId:room().id});
 assert.equal(room().completed,true);
 const pending=refused('auto_lineup');
 assert.match(pending,/Continuer/,'Rendez-vous terminé : le refus demande de cliquer sur « Continuer » : '+pending);
 good('club_meeting_continue',{meetingId:room().id});

 // 3. Plus aucun rendez-vous derrière : l'action n'est plus refusée.
 assert.equal(room(),null,'Plus de rendez-vous de presse derrière le point avec la direction');
 good('auto_lineup');

 console.log('Refus des rendez-vous du club : direction nommée, « Continuer » demandé, plus de presse PASS.');
}finally{bridge?.close();fs.rmSync(root,{recursive:true,force:true});}
