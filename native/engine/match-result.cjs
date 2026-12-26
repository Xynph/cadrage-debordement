'use strict';
// Serialized into the career VM. Confirming a daily result keeps the live
// evidence until the actual weekly close; historical weekly careers close now.
module.exports=function nativeConfirmMatchResult(){
 // Amical joué : sa propre clôture (reprise.cjs), jamais la journée officielle.
 if(S.live?.worldContext?.competitionId==='amical'){CDReprise.clore(S);view='dashboard';return true;}
 if(S.franceCalendar!==undefined){
  S.franceCalendar=nativeFranceCalendar.confirm(S);view='dashboard';
 }else if(S.worldMode?.day!==undefined){
  if(S.worldMode.resultConfirmed)throw Error('Le résultat est déjà confirmé.');
  if(!S.live?.finished)throw Error('Termine le match avant de valider le résultat.');
  CDWorldCareer.purgeConfirmedSuspensions(S);
  S.worldMode.resultConfirmed=true;view='dashboard';
  if(typeof CDMultiplex!=='undefined'&&CDMultiplex.persist)CDMultiplex.persist(S);
  if(typeof CDMultiplex!=='undefined'&&CDMultiplex.completer)CDMultiplex.completer(S);
 }else{
  if(!(S.phase!=='ended'&&(S.live?.finished||!S.live&&!nextMatch())))throw Error('Termine le match avant de valider la journée.');
  finishRound();
 }
 return !S.live||S.franceCalendar?.resultConfirmed===true||S.worldMode?.resultConfirmed===true;
};
