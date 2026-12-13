'use strict';
const assert=require('node:assert/strict');
const {test}=require('node:test');
const {settleClubMeetings}=require('./helpers/club-meetings.cjs');
const {openProfile,payload}=require('./helpers/press-invitations.cjs');

test('Une avance accélérée s’arrête au courrier obligatoire de rentrée',t=>{
 const {good,send,bytes}=openProfile(t);
 const initial=good('new_career',{mode:'world-champ',club:102});
 assert.equal(initial.meta.week,0);
 // La rentrée est convoquée à la première journée officielle, après quatre semaines de préparation en Champ.
 assert.deepEqual(initial.clubLife.press.invitations,[]);
 assert.equal(initial.meta.champPreparation.nextWeek,4);
 settleClubMeetings(initial,good);
 const after=good('advance_champ_preparation',{fromWeek:0});
 assert.equal(after.meta.week,4);
 assert.equal(after.next.competitionId,'champ');
 assert.equal(after.clubLife.press.conference.required,true);
 const invitation={id:'press-v1:1:4:102',context:{season:1,week:4,club:102},kind:'arrival',status:'pending'};
 assert.deepEqual(after.clubLife.press.invitations,[invitation]);
 assert.equal(after.clubLife.press.conference.invitationId,invitation.id);
 const saved=bytes();
 const refused=send('advance_champ_preparation',{fromWeek:4});
 assert.equal(refused.ok,false);
 assert.match(refused.error,/Réception/);
 assert.equal(refused.model.meta.week,4);
 assert.deepEqual(refused.model.clubLife.press.invitations,[invitation]);
 assert.deepEqual(bytes(),saved);

 const published=settleClubMeetings(good('press_conference',payload(after,invitation.id)),good);
 assert.equal(published.meta.week,4);
 assert.equal(published.clubLife.press.conference.required,false);
 assert.equal(published.clubLife.press.lastOutcome.invitationId,invitation.id);
 assert.deepEqual(published.clubLife.press.invitations,[{...invitation,status:'published'}]);

 let ready=published;
 if(!ready.selection.valid) ready=good('auto_lineup');
 if(!ready.selection.valid) ready=good('promote_cover',{confirmed:true});
 assert.equal(ready.selection.valid,true,'la feuille du premier match est valide');
 assert.ok(good('begin_match').live,'la publication permet le coup d’envoi');
});
