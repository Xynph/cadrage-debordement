'use strict';

// All career hooks use their own predicate; save validation and projection
// dispatch on the state they were given, including a not-yet-imported state.
module.exports=function worldDispatcher(editions,makeCareer){
 const byEdition=new Map(editions.entries.map(e=>[e,makeCareer(e,s=>editions.forState(s)===e)]));
 const edition=s=>editions.forState(s);
 const current=s=>{
  const result=byEdition.get(edition(s));
  if(!result)throw Error('Édition de carrière mondiale indisponible.');
  return result;
 };
 const onState=name=>(s,...args)=>current(s)[name](s,...args);
 return Object.freeze({
  edition,active:s=>edition(s)!==null,
  start(id,mode='world',dailyCalendar=false,feuille){
   const career=byEdition.get(editions.forMode(mode));
   if(!career)throw Error('Édition de carrière mondiale indisponible.');
   return career.start(id,dailyCalendar,feuille);
  },
  installHooks(){for(const career of byEdition.values())career.installHooks();},
  sourcePlayerKnown:id=>edition(S)!==null&&current(S).sourcePlayerKnown(id),
  sourcePlayer:(s,id)=>current(s).sourcePlayer(id),
  // Même lecture pour une édition déjà connue (editions.forState(s) lu une fois par l'appelant pour toute une liste).
  sourcePlayerIn:(e,id)=>{const result=byEdition.get(e);if(!result)throw Error('Édition de carrière mondiale indisponible.');return result.sourcePlayer(id);},
  previewRoster:(database,id,full=false)=>byEdition.get(editions.forDatabase(database)).previewRoster(id,full),
  previewBaseNames:database=>byEdition.get(editions.forDatabase(database)).previewBaseNames(),
  previewFixtures:(mode,dailyCalendar=false)=>byEdition.get(editions.forMode(mode)).previewFixtures(dailyCalendar),
  sizing:onState('sizing'),leagueId:onState('leagueId'),ranked:onState('ranked'),rows:onState('rows'),
  cupTables:onState('cupTables'),resultatsDuJour:onState('resultatsDuJour'),rowsDuJour:onState('rowsDuJour'),rankedDuJour:onState('rankedDuJour'),cupTablesDuJour:onState('cupTablesDuJour'),matchsEnSelection:onState('matchsEnSelection'),phaseSpec:onState('phaseSpec'),fixtures:onState('fixtures'),userFixture:onState('userFixture'),matchFixture:onState('matchFixture'),calendarToday:onState('calendarToday'),
  nextOpening:onState('nextOpening'),nextClubCalendar:onState('nextClubCalendar'),clubReleaseOn:onState('clubReleaseOn'),clubReleaseFrom:onState('clubReleaseFrom'),clearReleasedSlots:onState('clearReleasedSlots'),prepareDailySheet:onState('prepareDailySheet'),
  enableDaily:s=>{if(edition(s))current(s).enableDaily(s);},
  dailyStatus:onState('dailyStatus'),feuilleStatus:onState('feuilleStatus'),advanceDay:onState('advanceDay'),
  purgeDailySuspensions:onState('purgeDailySuspensions'),purgeConfirmedSuspensions:onState('purgeConfirmedSuspensions'),
  // Météo annoncée la veille du match du club (world-career.cjs) ; null hors carrière Monde.
  ...Object.fromEntries(['fixerMeteo','meteoAnnoncee','meteoMatch','meteoPrevue','meteoSelection'].map(name=>[name,(s,...args)=>s&&edition(s)?current(s)[name](s,...args):null])),
  // Bonus d'une rencontre (dilemme de fin de match, match-bonus.cjs) ; null hors carrière Monde.
  matchBonus:(s,f)=>s&&edition(s)?current(s).matchBonus(f):null,qualifyingPlaces:(s,id)=>s&&edition(s)?current(s).qualifyingPlaces(id):0,
  // Entrées du tirage européen (lecture seule, tirages-projection.cjs) ; null hors carrière Monde.
  tirageEurope:s=>s&&edition(s)?current(s).tirageEurope(s):null,
  label:onState('label'),multiplex:onState('multiplex'),finishWeek:()=>current(S).finishWeek(),
  validate(s){
   const career=current(s);
   if(edition(s).version>=3)CDWorldJapan.migratePromotionWindows(s);
   return career.validate(s);
  },
 });
};
