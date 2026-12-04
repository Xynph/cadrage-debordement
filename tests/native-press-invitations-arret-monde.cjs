'use strict';
const assert=require('node:assert/strict');
const {test}=require('node:test');
const {settleClubMeetings}=require('./helpers/club-meetings.cjs');
const {openProfile}=require('./helpers/press-invitations.cjs');

test('Un courrier obligatoire en semaine sans match coupe l’avance avant sa borne',t=>{
 const {good,vm}=openProfile(t);
 const initial=good('new_career',{mode:'world-champ',club:102});
 assert.equal(initial.meta.week,0);
 assert.equal(initial.meta.champPreparation.nextWeek,4);
 assert.deepEqual(initial.clubLife.press.invitations,[]);
 settleClubMeetings(initial,good);

 // Fixture d'une arrivée au club pendant la préparation : la première clôture reste réelle,
 // et le domaine presse crée lui-même l'invitation à partir du contexte précédent.
 vm.run(`{
  const finishWeek = finishRound;
  finishRound = function () {
   const result = finishWeek();
   finishRound = finishWeek;
   const press = nativeSystems.domain('press');
   press.observeInvitation({...press.context(S), club: 0});
   return result;
  };
 }`);
 const stopped=good('advance_champ_preparation',{fromWeek:0});
 assert.equal(stopped.meta.week,1,'le courrier doit arrêter l’avance avant la semaine 4');
 assert.equal(vm.run('Boolean(nextMatch())'),false,'aucun match ne peut expliquer l’arrêt');
 assert.equal(stopped.meta.champPreparation.nextWeek,4);
 assert.equal(stopped.clubLife.press.conference.required,true);
 assert.deepEqual(stopped.clubLife.press.invitations,[{
  id:'press-v1:1:1:102',context:{season:1,week:1,club:102},kind:'arrival',status:'pending'
 }]);
});
