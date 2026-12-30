'use strict';
// Factory executed in the same VM as the rugby engine. Presentation packs never
// alter its identities, membership, ratings, calendar or results.
module.exports=function worldCareer(edition,active,initialContracts=null,lnrCalendar=null,seniorCalibration=null,playerCorrections=null){
 const C=CDWorldCompetitions,REG=edition.registry,LEGACY=REG.compatibilityAliases||{},SOURCES=new Map([...REG.clubs.flatMap(c=>c.players.map(p=>[p.id,p])),...Object.entries(LEGACY).map(([id,row])=>[id,row.player])]),IDS=edition.leagueIds,WEEKS=46;
 const opening=edition.version===5&&edition.mode==='world-champ'&&initialContracts?.databaseId===REG.id&&initialContracts?.schema==='world-initial-contracts-v1'?initialContracts:null;
 const startingTerms=opening?.players;
 const REAL_FACTS=edition.mode==='world-champ'&&playerCorrections?.schema==='world-player-corrections-v1'&&playerCorrections.databaseId===REG.id?playerCorrections.players:{};
 const EUROPE_LEAGUES=['elite','prem','urc'],CUPS=['champions','challenge'],DETAILED_SEASONS=15;
 const playable=new Set(edition.playable),SRP=IDS.includes("srp")?CDWorldSRP:null,JP=IDS.includes('jlo-d1')?CDWorldJapan:null,N=IDS.includes('nationale')?CDWorldNationale:null,CH=IDS.includes('champ')?CDWorldChamp:null;
 const srpSeason=s=>2027+s.season-1;
 const japanYear=s=>2026+s.season-1,japanAnchor=s=>new Date(referenceStart(s)).toISOString().slice(0,10);
 const nationaleOptions=s=>({season:japanYear(s),anchor:new Date(seasonStart(s)).toISOString().slice(0,10),weeks:WEEKS,seasonModel:N.FROZEN_MODEL});
 const nationallyMutable=id=>!!N&&id===N.LEAGUE;
 const champLeague=id=>!!CH&&id===CH.LEAGUE;
 const champOptions=s=>({season:japanYear(s),anchor:new Date(seasonStart(s)).toISOString().slice(0,10),weeks:WEEKS,seasonModel:CH.FROZEN_MODEL});
 const champBoundary=()=>({national1:'closed-game-boundary',premExchange:false});
 const japanLeague=id=>!!JP&&JP.leagues.includes(id);
 const japanPromotion=id=>!!JP&&id===JP.promotionId;
 const srpOptions={policy:SRP?.referencePolicy,futurePolicy:SRP?.futurePolicy};
 // Copie JSON (nativeJsonCopy, json-copy.cjs : même résultat, plus rapide) ; hors du moteur, JSON.
 // Vrai seulement si les deux valeurs sont des données JSON de même forme et de mêmes valeurs (clés dans le même ordre) :
 // leurs textes JSON sont alors forcément identiques. Faux ne dit rien (autre forme, NaN, dates, toJSON…) : l'appelant compare alors les textes.
 // Objet littéral : ni nombre, ni texte, ni booléen emballé, que JSON.stringify écrirait autrement.
 const objetSimple=v=>{const p=Object.getPrototypeOf(v);return p===null||Object.getPrototypeOf(p)===null;};
 const memeJson=(a,b)=>{
  if(a===b)return a===a;
  if(a===null||b===null||typeof a!=='object'||typeof b!=='object')return false;
  const tableau=Array.isArray(a);
  if(tableau!==Array.isArray(b))return false;
  if(tableau){if(a.length!==b.length)return false;for(let i=0;i<a.length;i++)if(!memeJson(a[i],b[i]))return false;return true;}
  if(!objetSimple(a)||!objetSimple(b)||typeof a.toJSON==='function'||typeof b.toJSON==='function')return false;
  const ka=Object.keys(a),kb=Object.keys(b);
  if(ka.length!==kb.length)return false;
  for(let i=0;i<ka.length;i++){const k=ka[i];if(k!==kb[i]||!memeJson(a[k],b[k]))return false;}
  return true;
 };
 const copy=typeof nativeJsonCopy==='function'?nativeJsonCopy:x=>JSON.parse(JSON.stringify(x)),eq=(a,b)=>memeJson(a,b)||JSON.stringify(a)===JSON.stringify(b);
 const check=(yes,message)=>{if(!yes)throw Error('Monde international : '+message);};
 const leagueId=(s,id=s.club)=>IDS.find(k=>s.worldMode.leagues[k].members.includes(id))||'guest';
 const sizing=()=>({clubCount:REG.clubs.length,maxRound:WEEKS,rounds:WEEKS});
 const referenceStart=s=>{const t=Date.UTC(2026+s.season-1,7,31),d=new Date(t).getUTCDay();return t-((d+6)%7)*86400000;};
 const lnrPolicy='lnr-2026-27-v1';
 const lnrOpening=s=>s.worldMode?.calendarPolicy===lnrPolicy;
 const seasonStart=s=>referenceStart(s)-(N||lnrOpening(s)?2*604800000:0);
 const calendarToday=s=>new Date(seasonStart(s)+(s.round*7+(s.worldMode.day??0))*86400000).toISOString().slice(0,10);
 const nextOpening=s=>new Date(seasonStart({season:s.season+1})).toISOString().slice(0,10);
 const day=(s,week)=>new Date(referenceStart(s)+week*604800000+5*86400000).toISOString().slice(0,10);
 const weekOf=(s,date)=>Math.floor((Date.parse(date)-seasonStart(s))/604800000);
 const fixtureOrder=(a,b)=>a.week-b.week||a.date.localeCompare(b.date)||a.id.localeCompare(b.id);
 const fixtureShape=(s,f)=>({...copy(f),season:s.season,fixtureId:f.id,week:weekOf(s,f.date),neutral:!!f.neutral});
 const fixtures=s=>s.worldMode.fixtures.filter(f=>f.week===s.round);
 const userFixture=s=>fixtures(s).find(f=>f.homeId===s.club||f.awayId===s.club)||null;
 // Amical du jour ou en direct (reprise.cjs) : la rencontre que joue le moteur de match, hors calendrier officiel.
 const amical=s=>typeof CDReprise!=='undefined'?CDReprise.rencontre(s):null;
 const matchFixture=s=>amical(s)||userFixture(s);
 // Rencontre de la bulle du direct de sélection (selection-direct.cjs) : seulement dans la copie de S où il se joue.
 const selectionDirecte=s=>typeof CDSelectionDirect!=='undefined'?CDSelectionDirect.rencontre(s):null;
 const hasClubRole=s=>s.national?.role?.club!==false;
 // Météo annoncée la veille (17/11/2026, docs/meteo-match-20261116.md « Météo connue la veille ») : le ciel, son
 // intensité et le sens du vent du match du club sont fixés dès la veille et gardés dans `worldMode.meteo`, puis
 // repris tels quels au coup d'envoi (une météo annoncée est celle du match). Tirage sans aléa (aucun Math.random :
 // l'ordre des tirages du moteur ne change pas), même loi que le tirage du coup d'envoi (Sec 1/2, Pluie 1/4, Vent 1/4,
 // intensités de METEO_MATCH.tirage), propre à la carrière (graine de variation) et à la rencontre.
 const METEO_KEYS=['fixtureId','date','weather','pluie','vent','chaleur','terrain','sens'];
 const fnv=t=>{let h=2166136261;for(let i=0;i<t.length;i++)h=Math.imul(h^t.charCodeAt(i),16777619)>>>0;return h;};
 function meteoPrevue(s,f){
  const t=typeof METEO_MATCH!=='undefined'?METEO_MATCH.tirage:{pluieForte:.4,ventFort:.4,chaleurSec:1/6};
  const cle=['meteo',s.careerVariation?.seed??s.commonDatabase?.id??s.worldMode?.catalogue??'legacy',s.season,f.id,f.date,f.homeId,f.awayId].join('|');
  const ciel=(fnv(cle+'|ciel')%10007)/10007,h=fnv(cle),u=(h%10007)/10007,v=((h>>>14)%10007)/10007;
  const weather=ciel<.5?'Sec':ciel<.75?'Pluie':'Vent',pluie=weather==='Pluie'?(u<t.pluieForte?2:1):0;
  return {fixtureId:f.id,date:f.date,weather,pluie,vent:weather==='Vent'?(u<t.ventFort?2:1):0,chaleur:weather==='Sec'&&v<t.chaleurSec?1:0,terrain:pluie===2?'lourd':'souple',sens:(h>>>9)&1};
 }
 const daysTo=(s,date)=>Math.round((Date.parse(date)-Date.parse(calendarToday(s)))/86400000);
 // Fixe la météo du prochain match du club à partir de la veille (calendrier journalier). Rien pendant un match.
 function fixerMeteo(s){
  if(!active(s)||s.worldMode.day===undefined||s.live||!hasClubRole(s))return null;
  // L'amical est la rencontre d'aujourd'hui (date d'avant-saison, hors calendrier du championnat) ; celui de demain a
  // sa météo décidée dès la veille, comme un match officiel.
  const a=amical(s)||(typeof CDReprise!=='undefined'&&typeof CDReprise.amicalVeille==='function'?CDReprise.amicalVeille(s):null),f=a||userFixture(s);
  if(!f||!a&&(daysTo(s,f.date)>1||daysTo(s,f.date)<0))return null;
  if(s.worldMode.meteo?.fixtureId!==f.id)s.worldMode.meteo=meteoPrevue(s,f);
  return s.worldMode.meteo;
 }
 // Météo annoncée du prochain match du club (null avant la veille ou sans annonce) : lecture seule.
 function meteoAnnoncee(s){
  if(!active(s)||!hasClubRole(s))return null;
  const f=matchFixture(s),m=s.worldMode.meteo;
  return f&&m&&m.fixtureId===f.id?copy(m):null;
 }
 // Météo à reprendre au coup d'envoi de cette affiche (createRugbyMatch) : seulement la rencontre annoncée.
 // Rencontre de la sélection (bulle du direct, ou `next` de l'avant-match : même forme, international-native.cjs) :
 // même tirage sans aléa, sur la rencontre internationale ; rien n'est gardé dans S (la sauvegarde ne change pas).
 function meteoSelection(s,r){
  return r&&r.international?meteoPrevue(s,{id:r.international.fixtureId,date:r.date,homeId:r.home?.nation,awayId:r.away?.nation}):null;
 }
 function meteoMatch(s,pair){
  const sel=selectionDirecte(s);
  if(sel)return active(s)&&Array.isArray(sel.pair)&&sel.pair[0]===pair[0]&&sel.pair[1]===pair[1]?meteoSelection(s,sel):null;
  const m=meteoAnnoncee(s),f=m&&matchFixture(s);
  return f&&f.homeId===pair[0]&&f.awayId===pair[1]?m:null;
 }
 const callups=s=>s.national?.career?.callups??[];
 // Mise à disposition des clubs : une sélection qui se réunit le dimanche (test le samedi suivant, six jours après)
 // ne prive pas encore les clubs de leurs internationaux ce dimanche-là : les journées de championnat se terminent le
 // dimanche et les calendriers LNR ne comptent aucun « doublon » ces week-ends (Top 14, 31 oct.-1er nov., 30-31 janv.
 // et 27-28 fév. 2027). Le club libère donc ses joueurs à partir du lundi ; le rassemblement, lui, reste daté du dimanche.
 // Lendemain d'un dimanche, sinon la date même : fonction pure de la date, gardée (lue pour chaque joueur à chaque feuille).
 const lundis=new Map();
 const lundiDe=date=>{
  let monday=lundis.get(date);
  if(monday===undefined){
   monday=new Date(date+'T00:00:00Z').getUTCDay()===0?new Date(Date.parse(date+'T00:00:00Z')+86400000).toISOString().slice(0,10):date;
   if(lundis.size>=2000)lundis.clear();lundis.set(date,monday);
  }
  return monday;
 };
 const clubFrom=call=>{const monday=lundiDe(call.from);return monday<=call.through?monday:call.from;};
 const during=(call,date)=>clubFrom(call)<=date&&date<=call.through;
 // Le jour d'un amical, les internationaux encore en tournée ou en congés manquent comme des convoqués.
 const absences=(s,date)=>typeof CDReprise!=='undefined'?CDReprise.absentsAmical(s,date):[];
 const releasedIds=(s,date)=>new Set([...callups(s).filter(call=>during(call,date)),...absences(s,date)].flatMap(call=>call.playerIds));
 function clubReleaseOn(s,id,date=matchFixture(s)?.date){
  return date ? callups(s).find(call=>during(call,date)&&call.playerIds.includes(id))??absences(s,date).find(call=>call.playerIds.includes(id))??null : null;
 }
 function clearReleasedSlots(s){
  const date=matchFixture(s)?.date;
  if(!date||!callups(s).length&&!absences(s,date).length)return [];
  const released=releasedIds(s,date),selected=[...s.lineup,...s.reserves];
  if(!selected.some(id=>released.has(id)))return [];
  const names=s.clubs[s.club].players.filter(p=>released.has(p.id)&&selected.includes(p.id)).map(p=>p.name);
  s.lineup=s.lineup.map(id=>released.has(id)?null:id);
  s.reserves=s.reserves.map(id=>released.has(id)?null:id);
  return names;
 }
 function prepareDailySheet(s){
  if(feuilleMode()==='historique'||!amical(s)&&userFixture(s)?.date!==calendarToday(s))return;
  clearReleasedSlots(s);
  if(feuilleMode()==='vides'&&sheetErrors().length)repairSheet();
 }
 // Matin du match du club : la séance de la semaine est faite avant la feuille (marque seanceAvantMatch). Avant, elle tombait au
 // coup d'envoi : la Composition montrait toute la journée la fatigue du match précédent (65 % affichés, 95 % au coup d'envoi) et
 // le staff reposait des joueurs frais. Même séance, une fois par semaine ; feuille « historique » : composée au coup d'envoi.
 function seanceDuMatin(s){
  if(globalThis.nativeAncienSeanceAvantMatch===true||s.trained||s.live||s.phase==='ended'||s.preseason||feuilleMode()==='historique')return;
  if(hasClubRole(s)&&userFixture(s)?.date===calendarToday(s))trainWeek();
 }
 // Les autres matins : la condition montrée avance vers celle du jour du match (recuperation-semaine.cjs).
 const conditionDuJour=s=>{if(typeof nativeSystems!=='undefined')nativeSystems.domain('recuperation')?.jour(s);};
 // Postes que les pros ne couvrent pas au prochain match : ce qui reste à annoncer (alerte-postes.cjs).
 const postesDuJour=s=>{if(typeof nativeSystems!=='undefined')nativeSystems.domain('alertePostes')?.jour(s);};
 function matchRoster(s,team){
  const sel=selectionDirecte(s);if(sel&&(sel.homeId===team.id||sel.awayId===team.id))return team;
  const friendly=amical(s);
  if(!callups(s).length&&!friendly)return team;
  const fixture=friendly&&(friendly.homeId===team.id||friendly.awayId===team.id)?friendly:fixtures(s).find(f=>f.homeId===team.id||f.awayId===team.id);
  if(!fixture)return team;
  const released=releasedIds(s,fixture.date);
  if(!released.size)return team;
  const players=team.players.filter(p=>!released.has(p.id));
  return players.length===team.players.length?team:{...team,players};
 }
 function enableDaily(s){
  if(!active(s)||s.worldMode.day!==undefined)return;
  const fixture=s.live?userFixture(s):null;
  s.worldMode.day=fixture?Math.floor((Date.parse(fixture.date)-seasonStart(s))/86400000)%7:0;
 }
 function feuilleStatus(s){
  const mode=s.manager?.delegation?.feuille;
  if(mode===undefined)return undefined;
  const c=matchRoster(s,s.clubs[s.club]),players=new Map(c.players.map(p=>[p.id,p]));
  const counted=new Set();
  for(const [i,id] of [...s.lineup,...s.reserves].entries()){
   const p=players.get(id);
   if(p&&!p.injury&&(i<15?slotEligible(p,i):benchEligible(p,i-15)))counted.add(id);
  }
  const requis=typeof CDNationaleReducedBench!=='undefined'&&CDNationaleReducedBench?.vacancy(s)?22:23;
  const compte=counted.size;
  const complete=mode==='staff'||compte===requis&&(requis===22||!sheetErrors().length);
  // Impasse le jour du match (aucune feuille professionnelle possible) : le coup d'envoi reste ouvert et appelle
  // d'office un jeune du centre (worker.cjs, begin_match) ; jamais de carrière bloquée. En « Je fais moi-même », la
  // feuille n'est prête que lorsque seules les places impossibles restent ouvertes : les autres restent au manager.
  const espoirs=!complete&&(!!amical(s)||userFixture(s)?.date===calendarToday(s))&&typeof nativeSystems!=='undefined'&&nativeSystems.domain('espoirsMatch');
  const impasse=!!espoirs&&(mode==='manuel'?espoirs.manualImpasse(s):espoirs.impasse(s));
  return {complete:complete||impasse,compte,requis,...(impasse?{impasse:true}:{})};
 }
 function dailyStatus(s){
  const {day,resultConfirmed}=s.worldMode;
  if(day===undefined)return null;
  const officiel=hasClubRole(s)&&!resultConfirmed&&userFixture(s)?.date===calendarToday(s)&&!s.preseason;
  const feuille=feuilleStatus(s);
  // Jour d'amical : coup d'envoi proposé, mais « Jour suivant » reste permis et le laisse au staff.
  const matchReady=officiel||!!amical(s);
  return {day,matchReady,canAdvance:s.phase!=='ended'&&(!s.live||resultConfirmed===true)&&!officiel,...(resultConfirmed?{resultConfirmed:true}:{}),...(feuille?{feuille}:{})};
 }
 function advanceDay(s,fromDate,advanceNational){
  const status=dailyStatus(s);
  if(!status||s.phase==='ended')throw Error('Avance journalière indisponible.');
  if(fromDate!==calendarToday(s))throw Error('La date de carrière a changé.');
  if(!status.canAdvance)throw Error(s.live?'Termine et valide le résultat avant de continuer.':'Joue la rencontre prévue aujourd’hui avant de continuer.');
  const endDay=()=>{
   purgeDailySuspensions(s,fromDate);
   advanceNational?.();
  };
  const afterTraining=status.day===6&&!s.trained&&fixtures(s).some(f=>f.date===fromDate)?endDay:undefined;
  if(!afterTraining)endDay();
  if(status.day===6){
   // Clôture de la semaine par la chaîne complète de finishRound, comme en cadence hebdomadaire : les crochets
   // de fin de semaine des modules (centre de formation, espoirs, stratégie du club, fiche club, notes de
   // match, promesses de presse, sélections jeunes, reprise…) tournent ainsi dans le vrai rythme du jeu ;
   // en carrière Monde, la chaîne aboutit à finishWeek (installHooks), une seule fois.
   if(weekChain)finishRound(afterTraining);else finishWeek(afterTraining);
   fixerMeteo(s);
   conditionDuJour(s);
   prepareDailySheet(s);
   postesDuJour(s);
   return true;
  }
  s.worldMode.day++;
  fixerMeteo(s);
  seanceDuMatin(s);
  conditionDuJour(s);
  prepareDailySheet(s);
  postesDuJour(s);
  return false;
 }
 const previousRanksFor=(standings,partition)=>Object.fromEntries(IDS.flatMap(id=>standings[id].map((cid,i)=>[cid,i+1]).filter(([cid])=>partition[id].includes(cid))));
 const asResult=r=>({...r,season:(r.competitionId==='srp'?2027:2026)+r.season-1,round:r.competitionRound??r.round,afterExtraTime:r.decision?.extraTime===true,penalties:r.stats?.map(x=>x.goals),drops:r.stats?.map(x=>x.drops||0),redCards:r.decision?.redCards});
 // Retrait de points JIFF (règlement LNR) : Top 14 et Pro D2, saison suivant le manquement.
 const jiffDeductions=(s,id,season)=>(id==='elite'||id==='accession')&&typeof CDJiff!=='undefined'&&CDJiff&&typeof CDJiff.deductionsFor==='function'?{deductions:CDJiff.deductionsFor(s,season)}:{};
 function leagueStandings(s,id,season){if(id==='guest')return edition.guests.map(clubId=>({clubId,points:0,played:0,won:0,drawn:0,lost:0,pf:0,pa:0,bonus:0,form:[]}));const ids=s.worldMode.leagues[id]?.members;if(!ids)return[];const options={season:(id==='srp'?2027:2026)+season-1,phase:'league',tieBreaks:{previousRank:s.worldMode.previousRanks||{},drawOrder:s.worldMode.draws?.['league:'+id]?.ranks},...jiffDeductions(s,id,season)};
 return champLeague(id)?CH.table(ids,s.history.filter(r=>r.season===season),{fixtures:s.worldMode.fixtures.filter(f=>f.competitionId===id&&f.phase==='league'),tieBreaks:options.tieBreaks}):nationallyMutable(id)?N.table(ids,s.history.filter(r=>r.season===season),{fixtures:s.worldMode.fixtures.filter(f=>f.competitionId===id&&f.phase==='league'),tieBreaks:{drawOrder:s.worldMode.draws?.['league:'+id]?.ranks,previousRank:s.worldMode.previousRanks}}):japanLeague(id)?JP.table({id,members:ids,fixtures:s.worldMode.fixtures,results:s.history,season,drawOrder:s.worldMode.draws?.['league:'+id]?.order}):id==='srp'?SRP.table(ids,s.history.map(asResult),id,{...options,...srpOptions}):C.table(ids,s.history.map(asResult),id,options);}
 const localizeForm=form=>form.map(x=>({W:'V',L:'D',D:'N'})[x]);
 let marketStandings=null;
 function rows(s,id,season=s.season,{localizedForm=true,coachForm=false}={}){
 if(id==='guest'||!s.worldMode.leagues[id])return leagueStandings(s,id,season);
 const saved=marketStandings?.state===s&&marketStandings.season===season?marketStandings.tables.get(id):undefined;
 const standings=saved??leagueStandings(s,id,season);
 if(coachForm){
  // La semaine jouée prime sur le numéro de journée pour une rencontre décalée.
  const recent=new Map(standings.map(r=>[r.clubId,{form:[],weeks:[],lastLeagueResultWeek:null}]));
  const results=s.history.filter(r=>r.season===season&&r.competitionId===id&&r.phase==='league')
   .sort((a,b)=>(a.week??a.round)-(b.week??b.round));
  for(const r of results){
   for(const [side,clubId] of r.pair.entries()){
    const info=recent.get(clubId);if(!info)continue;
    const margin=r.score[side]-r.score[1-side];
    info.form.push(margin>0?'W':margin<0?'L':'D');
    info.weeks.push(r.week??r.round);
    info.lastLeagueResultWeek=r.week??r.round;
   }
  }
  return standings.map(r=>{
   // formWeeks : semaine jouée de chaque résultat de la forme (série propre à l'entraîneur en poste).
   const {form,weeks,lastLeagueResultWeek}=recent.get(r.clubId);
   return {...r,form:form.slice(-8),formWeeks:weeks.slice(-8),lastLeagueResultWeek};
  });
 }
 return localizedForm?standings.map(r=>({...r,form:localizeForm(r.form)})):standings;}
 // Bonus d'une rencontre (dilemme de fin de match, match-bonus.cjs) : évaluateur (score, essais) → bonus offensif et
 // défensif de chaque camp, par la fonction même du classement de la compétition ; null hors phase de classement
 // (élimination directe, barrage, amical, sélection) : aucun bonus en jeu.
 const pair=r=>({bo:!!r.bo,bd:!!r.bd});
 function matchBonus(f){
  if(!f||f.phase!=='league'||typeof f.competitionId!=='string')return null;const id=f.competitionId;
  if(champLeague(id))return (score,tries)=>[0,1].map(side=>pair(CH.pointsFor(score,tries,side)));
  if(nationallyMutable(id))return (score,tries)=>[0,1].map(side=>pair(N.pointsFor(score,tries,side)));
  if(japanLeague(id))return JP.matchBonus;
  if(id==='srp'&&SRP)return (score,tries)=>SRP.resultPoints(score,tries,SRP.referencePolicy).map(r=>({bo:!!r.attackingBonus,bd:!!r.losingBonus}));
  let bonus=null;try{bonus=C.rules(id).bonus;}catch{return null;}
  return bonus?(score,tries)=>C.matchBonus(id,score,tries):null;
 }
 // Places qualificatives de la phase de classement (enjeu d'un point de bonus pour l'IA) ; 0 si le profil ne le dit pas.
 function qualifyingPlaces(id){try{if(id==='srp'&&SRP)return SRP.rules().playoffs|0;return C.rules(id).playoffs|0;}catch{return 0;}}
 const worldRanked=(s,id=leagueId(s))=>rows(s,id).map(r=>({...s.clubs[r.clubId],...r,id:r.clubId}));
 function worldLabel(s){if(s.phase==='ended')return'Saison terminée';if(amical(s))return'Match amical';const f=userFixture(s);return f?`${REG.leagues.find(l=>l.id===f.competitionId)?.name||({champions:'Coupe continentale Élite',challenge:'Coupe continentale Accession',access:'Barrage d’accession','jlo-d1-d2':'Barrage Japon D1 / D2','access-nationale':'Barrage Accession / Fédérale'})[f.competitionId]||f.competitionId} · ${f.phase==='league'||f.phase==='pool'?'Journée '+(f.round+1):({barrage:'Barrages',elimination:'Match de barrage',quarter:'Quarts de finale',semi:'Demi-finales',final:'Finale',r16:'Huitièmes de finale',access:'Barrage d’accession','third-place':'Petite finale',promotion:'Manche '+(f.round+1)})[f.phase]||f.phase}`:'Semaine '+(s.round+1)+' · Préparation';}
 function installFixture(s,f){
  const item=fixtureShape(s,f);delete item.bancVersion;delete item.renvoiScoreVersion;
  // Banc v1 (dist/rugby.js, Règle 3) : seules les rencontres mises au calendrier par une action du lot y ont droit ;
  // celles d'une carrière d'avant le lot, déjà au calendrier, gardent l'ancien banc (matchs de l'IA compris).
  if(typeof bancRegime==='function'&&bancRegime()===BANC_VERSION)item.bancVersion=BANC_VERSION;
  // Renvoi disputé après des points (dist/restarts.js) : seules les rencontres mises au calendrier depuis le lot y ont droit.
  if(typeof versionRenvoiScoreCreation!=='undefined'&&versionRenvoiScoreCreation===1)item.renvoiScoreVersion=1;
  check(Number.isInteger(item.week)&&item.week>=0&&item.week<WEEKS,'date hors saison.');
  check(!s.worldMode.fixtures.some(x=>x.id===item.id),'identifiant de rencontre répété.');
  check(!s.worldMode.fixtures.some(x=>x.week===item.week&&[x.homeId,x.awayId].some(id=>id===item.homeId||id===item.awayId)),'deux rencontres du même club dans une semaine.');
  s.worldMode.fixtures.push(item);return item;
 }
 function sync(s,tables){
  s.round=s.worldMode.week;s.phase=s.round===WEEKS?'ended':'league';s.playoff=null;
  s.worldMode.fixtures.sort(fixtureOrder);
  s.schedule=Array.from({length:WEEKS},(_,week)=>s.worldMode.fixtures.filter(f=>f.week===week).map(f=>[f.homeId,f.awayId]));
  for(const id of IDS){
   const standings=leagueStandings(s,id,s.season);
   tables?.set(id,standings);
   for(const r of standings){
    const c=s.clubs[r.clubId];
    for(const k of ['points','played','won','drawn','lost','pf','pa','bonus'])c[k]=copy(r[k]);
    c.form=localizeForm(r.form);
   }
  }
 }
 const nextPartition=previous=>Object.fromEntries(IDS.map(id=>[id,(previous.nationale?.movement?.[id]||previous.movement?.[id]||previous.japan?.movement?.[id]||previous.leagues[id].members).slice()]));
 // Détail de la saison close (écran Compétitions › Archives, 08/12/2026), champ facultatif `detail` de l'archive :
 // `tables` : lignes finales de chaque championnat dans l'ordre de `standings` [points, V, N, D, pf, pa, bonus] ;
 // `ko` : rencontres hors championnat et hors poules de la saison (phases finales, barrages, coupes), dans l'ordre joué,
 // [compétition, phase, recevant, visiteur, score recevant, score visiteur, vainqueur|null]. Une ligne de journal
 // sans la marque `archivesDetaillees` (worker.cjs) clôt la saison comme avant, sans détail. Le relevé compact
 // (annualResults, au-delà de 15 saisons) ne le garde pas.
 const ARCHIVE_ROW=['points','won','drawn','lost','pf','pa','bonus'];
 function archiveDetail(s,tables){
  const season=s.season-1,ko=[];
  for(const r of s.history){
   if(r.season!==season||typeof r.competitionId!=='string'||typeof r.phase!=='string'||r.phase==='league'||r.phase==='pool')continue;
   if(!Array.isArray(r.pair)||r.pair.length!==2||!Array.isArray(r.score)||r.score.length!==2)continue;
   ko.push([r.competitionId,r.phase,r.pair[0],r.pair[1],r.score[0],r.score[1],r.pair.includes(r.winner)?r.winner:null]);
  }
  return {tables:Object.fromEntries(IDS.map(id=>[id,tables[id].map(r=>ARCHIVE_ROW.map(k=>r[k]))])),ko};
 }
 function validArchiveDetail(y){
  const d=y.detail,V=CDWorldValidation;
  if(!d||!V.keys(d,['tables','ko'])||!V.keys(d.tables,IDS)||!saveArray(d.ko,400))return false;
  const row=x=>Array.isArray(x)&&x.length===ARCHIVE_ROW.length&&x.every((v,i)=>Number.isSafeInteger(v)&&(i===0||v>=0)&&Math.abs(v)<=100000);
  const club=v=>saveInt(v,0,REG.clubs.length-1);
  return IDS.every(id=>saveArray(d.tables[id],60)&&d.tables[id].length===y.standings[id].length&&d.tables[id].every(row))&&
   d.ko.every(k=>Array.isArray(k)&&k.length===7&&typeof k[0]==='string'&&k[0].length<=40&&typeof k[1]==='string'&&k[1].length<=40&&club(k[2])&&club(k[3])&&saveInt(k[4],0,500)&&saveInt(k[5],0,500)&&(k[6]===null||k[6]===k[2]||k[6]===k[3]));
 }
 function annualResult(y){
  return {
   season:y.season,standings:y.standings,
   champions:{...y.champions,...Object.fromEntries(CUPS.map(id=>[id,y.europe[id].champion]))},
   finalists:{...y.finalists,...Object.fromEntries(CUPS.map(id=>[id,y.europe[id].finalist]))},
  };
 }
 function newSeason(s,initial=false,dailyCalendar=false){
  const old=s.worldMode,previous=initial?null:old,partition=initial?Object.fromEntries(IDS.map(id=>[id,REG.clubs.filter(c=>c.leagueId===id).map(c=>c.id)])):nextPartition(previous);
  const previousTables=initial?{}:Object.fromEntries(IDS.map(id=>[id,rows(s,id,s.season-1)]));
  const priorChallengeDraw=previous?.qualification?.challengeDrawPolicy?{policy:previous.qualification.challengeDrawPolicy,startSeason:previous.qualification.challengeDrawStartSeason,order:previous.qualification.drawOrders.challenge}:null;
  const yearbook=initial?[]:previous.yearbook.concat({season:s.season-1,...(priorChallengeDraw?{challengeDraw:copy(priorChallengeDraw)}:{}),standings:Object.fromEntries(IDS.map(id=>[id,previousTables[id].map(c=>c.clubId)])),champions:Object.fromEntries(IDS.map(id=>[id,previous.leagues[id].champion])),finalists:Object.fromEntries(IDS.map(id=>[id,previous.leagues[id].finalist])),movement:copy(previous.movement),europe:copy(previous.europe||{}),draws:copy(previous.draws),...(JP?{japan:{...copy(previous.japan),members:Object.fromEntries(JP.leagues.map(id=>[id,previous.leagues[id].members.slice()]))}}:{}),...(N?{nationale:{...copy(previous.nationale),members:frenchMembers(previous)}}:{}),...(CH?{champ:champBoundary()}: {})});
  if(!initial&&globalThis.nativeAncienArchives!==true)yearbook.at(-1).detail=archiveDetail(s,previousTables);
  // Seul le résultat sportif de l'année sortante rejoint le relevé compact.
  const annualResults=yearbook.length>DETAILED_SEASONS?(previous.annualResults||[]).concat(annualResult(yearbook.shift())):previous?.annualResults;
  const annual=initial?null:annualEurope(s,previous,partition,previousTables);
  s.worldMode={version:edition.version,catalogue:REG.id,rules:edition.rules,startYear:2026,week:0,leagues:Object.fromEntries(IDS.map(id=>[id,{members:partition[id],phase:'league',champion:null,finalist:null}])),fixtures:[],yearbook,movement:null,europe:{},draws:{},previousRanks:initial?{}:previousRanksFor(yearbook.at(-1).standings,partition),qualification:annual?.qualification||null,...(JP?{japan:null}:{}),...(N?{nationale:null}:{}),...(CH?{champ:champBoundary()}: {})};
  if(annualResults)s.worldMode.annualResults=annualResults;
  if(dailyCalendar||old?.day!==undefined)s.worldMode.day=0;
  if(initial&&dailyCalendar)s.worldMode.calendarPolicy=lnrPolicy;
  const pools=initial?REG.initialEurope:annual.pools;
  for(const id of ['champions','challenge'])s.worldMode.europe[id]={pools:copy(pools[id]),phase:'pool',champion:null,finalist:null};
  for(const f of baseFixtures(s,partition,pools))installFixture(s,f);
  sync(s);
 }
 const lnrRegular=Object.fromEntries(Object.entries(lnrCalendar?.fixtures??{}).map(([competitionId,fixtures])=>{
  const perRound=C.rules(competitionId).clubs/2;
  return [competitionId,fixtures.map(([homeId,awayId,windowStart,windowEnd,date,kickoffLocal,sourceFixtureId,sourceRef],index)=>{
   const round=Math.floor(index/perRound),slot=index%perRound,published=sourceFixtureId!==undefined;
   const dateWindow=date<windowStart||date>windowEnd?[date,date]:[windowStart,windowEnd];
   return {id:competitionId+':2026:league:'+round+':'+slot,competitionId,season:2026,round,date,homeId,awayId,phase:'league',
    scheduleSource:published?'lnr-published-fixture':'lnr-published-pairing',sourceRef:sourceRef??lnrCalendar.regularSources[competitionId],
    ...(published?{sourceFixtureId}:{}),dateStatus:published?'published':'simulation-in-published-window',dateWindow,
    kickoffLocal,kickoffSource:published?'published':'simulated-not-official',timezone:'Europe/Paris'};
  })];
 }));
 function domesticFixtures(s,competitionId,members,clubs,legacyCalendar=false){
  const season=japanYear(s);
  if(competitionId==='srp')return SRP.calendarFixtures({clubs:members.map(id=>clubs[id]),season:srpSeason(s),...srpOptions});
  if(champLeague(competitionId))return CH.calendarFixtures({clubs:members,...champOptions(s)});
  if(nationallyMutable(competitionId))return N.calendarFixtures({clubs:members,...nationaleOptions(s)});
  if(japanLeague(competitionId))return JP.regular({id:competitionId,members,year:season,anchor:japanAnchor(s)});
  return C.regularFixtures({clubs:members.map(id=>clubs[id]),competitionId,season,startDate:day(s,0),excludedWeeks:C.europeanWeeks({season}),legacyCalendar,initialFixtures:s.season===1?((lnrOpening(s)?lnrRegular[competitionId]:undefined)??REG.initialFixtures?.[competitionId]):undefined});
 }
 // Les divisions éligibles à l'Europe ouvrent avant les poules. Le premier match est donc connu
 // dès que les mouvements de division sont arrêtés, sans avancer le tirage ni la carrière.
 const nextCalendars=new Map();
 function nextClubCalendar(s,id=s.club){
  const partition=nextPartition(s.worldMode),league=IDS.find(key=>partition[key].includes(id));
  if(!league)return null;
  const season=s.season+1,members=partition[league],key=JSON.stringify([season,members]);
  let calendar=nextCalendars.get(league);
  if(calendar?.key!==key){
   const dates=new Map();
   for(const f of domesticFixtures({season,worldMode:{}},league,members,currentClubs(s,partition))){
    for(const club of [f.homeId,f.awayId]){
     if(!dates.has(club)||f.date<dates.get(club))dates.set(club,f.date);
    }
   }
   calendar={key,dates};nextCalendars.set(league,calendar);
  }
  const date=calendar.dates.get(id);
  return date===undefined?null:{league,date};
 }
 const baseCache=new Map();
 function baseFixtures(s,partition,pools,legacyCalendar=false){
  const key=JSON.stringify([s.season,lnrOpening(s),partition,pools,legacyCalendar]);if(baseCache.has(key))return baseCache.get(key);
  const season=japanYear(s),clubs=currentClubs(s,partition),fixtures=[];
  for(const competitionId of IDS)fixtures.push(...domesticFixtures(s,competitionId,partition[competitionId],clubs,legacyCalendar));
  for(const competitionId of ['champions','challenge']){
   const groups=pools[competitionId];fixtures.push(...C.poolStage({clubs:groups.flat().map(id=>clubs[id]),pools:groups,competitionId,season,initialFixtures:s.season===1?REG.initialFixtures?.[competitionId]:undefined}).map(f=>({...f,phase:'pool'})));
  }
  if(baseCache.size>=4)baseCache.delete(baseCache.keys().next().value);baseCache.set(key,fixtures);return fixtures;
 }
 function shuffled(ids){const out=ids.slice();for(let i=out.length-1;i>0;i--){const j=rand(0,i);[out[i],out[j]]=[out[j],out[i]];}return out;}
 function draw(s,key,ids,allowDraw=true){const prior=s.worldMode.draws[key];if(prior){check(eq(prior.clubIds,ids),'participants du tirage modifiés.');return prior.ranks;}check(allowDraw,'tirage requis absent.');const order=shuffled(ids),item={clubIds:ids.slice(),order,ranks:Object.fromEntries(order.map((id,i)=>[id,i+1]))};s.worldMode.draws[key]=item;return item.ranks;}
 function currentClubs(s,partition=null){return REG.clubs.map(c=>({...c,leagueId:IDS.find(id=>(partition?.[id]||s.worldMode.leagues[id].members).includes(c.id))||'guest'}));}
 function annualEurope(s,previous,partition,tables,storedOrders=null,challengeDrawPolicy=storedOrders?null:C.CHALLENGE_DRAW_POLICY,challengeDrawStartSeason=storedOrders?null:(previous.qualification?.challengeDrawStartSeason??s.season)){
  const clubs=currentClubs(s,partition).filter(c=>['elite','accession','prem','urc','guest'].includes(c.leagueId)),eligible=partition.elite;
  const elite=tables.elite.filter(r=>eligible.includes(r.clubId)).concat(tables.accession.filter(r=>eligible.includes(r.clubId)));
  // This closed world takes an explicit organiser decision each year. It does
  // not present next year's invitations as a newly verified real-world fact.
  const invitations=REG.clubs.filter(c=>c.leagueId==='guest').map(c=>c.id);
  const qualification=C.qualifyEurope({tables:{elite,prem:tables.prem,urc:tables.urc},clubs,titles:{champions:previous.europe.champions.champion,challenge:previous.europe.challenge.champion,urc:previous.leagues.urc.champion,prem:previous.leagues.prem.champion,premFinalist:previous.leagues.prem.finalist},season:2026+s.season-1,invitations});
  qualification.organiserRulings=qualification.unresolved.map(x=>({...x,policy:'closed-world-quota-and-invitations-maintained'}));
  qualification.invitationPolicy='closed-world-annual-organiser-decision';
  if(challengeDrawPolicy!==null){qualification.challengeDrawPolicy=challengeDrawPolicy;qualification.challengeDrawStartSeason=challengeDrawStartSeason;qualification.provenance.challengeDraw={status:'game-model'};}
  const pools={},orders={};
  for(const competitionId of ['champions','challenge']){const participants=qualification[competitionId],order=storedOrders?storedOrders[competitionId]:shuffled(participants);check(Array.isArray(order),'ordre de tirage annuel absent.');orders[competitionId]=order;const protectedIds=competitionId==='champions'?[...new Set([...EUROPE_LEAGUES.map(id=>previous.leagues[id].champion),previous.europe.champions.champion])].filter(id=>participants.includes(id)):[];if(competitionId==='champions'&&protectedIds.length<4&&participants.includes(previous.europe.champions.finalist)&&!protectedIds.includes(previous.europe.champions.finalist))protectedIds.push(previous.europe.champions.finalist);pools[competitionId]=C.drawPools({clubs,competitionId,participants,protectedIds,order,...(competitionId==='challenge'?{challengeDrawPolicy}:{})});}
  qualification.drawOrders=orders;return{qualification,pools};
 }
 // Lecture seule pour la cérémonie du tirage (native/engine/tirages-projection.cjs) : ce que annualEurope a pris pour
 // tirer les poules de la saison en cours (participants, têtes de série, championnats de la saison, boucliers) et les
 // poules déjà tirées. Saison 1 (poules du registre, connues d'avance) : null. Rien n'est écrit dans la partie.
 function tirageEurope(s){
  const w=s?.worldMode,prior=w?.yearbook?.at?.(-1);
  if(!w||!w.qualification||!prior||!w.europe)return null;
  const partition=Object.fromEntries(IDS.map(id=>[id,w.leagues[id].members]));
  const previous={europe:prior.europe,leagues:Object.fromEntries(IDS.map(id=>[id,{champion:prior.champions[id],finalist:prior.finalists[id]}]))};
  const clubs=currentClubs(s,partition).filter(c=>['elite','accession','prem','urc','guest'].includes(c.leagueId)).map(c=>({id:c.id,leagueId:c.leagueId,shield:c.shield??null}));
  const coupes={};
  for(const competitionId of CUPS){
   const participants=w.qualification[competitionId],cup=w.europe[competitionId];
   if(!Array.isArray(participants)||!cup||!Array.isArray(cup.pools))continue;
   let protegees=[];
   if(competitionId==='champions'){protegees=[...new Set([...EUROPE_LEAGUES.map(id=>previous.leagues[id]?.champion),previous.europe?.champions?.champion])].filter(id=>participants.includes(id));if(protegees.length<4&&participants.includes(previous.europe?.champions?.finalist)&&!protegees.includes(previous.europe.champions.finalist))protegees.push(previous.europe.champions.finalist);}
   const premier=(w.fixtures||[]).filter(f=>f.competitionId===competitionId&&f.round===0&&typeof f.date==='string').map(f=>f.date).sort()[0]??null;
   coupes[competitionId]={participants:participants.slice(),protegees,pools:copy(cup.pools),premier,politique:competitionId==='challenge'?(w.qualification.challengeDrawPolicy??null):null};
  }
  return {season:s.season,annee:2025+s.season,connu:new Date(seasonStart(s)).toISOString().slice(0,10),club:s.club,clubs,coupes};
 }
 function validateArchivedChallenge(s,y,participants,startSeason){
  const proof=y.challengeDraw,required=startSeason!==null&&y.season>=startSeason;
  check((proof!==undefined)===required,'preuve archivée incompatible avec l’ère du tirage de la Coupe continentale Accession.');
  if(!required)return;
  check(CDWorldValidation.keys(proof,['policy','startSeason','order'])&&proof.policy===C.CHALLENGE_DRAW_POLICY&&proof.startSeason===startSeason,'tirage de la Coupe continentale Accession archivé invalide.');
  const expected=C.drawPools({competitionId:'challenge',clubs:currentClubs(s,y.standings),participants,order:proof.order,challengeDrawPolicy:proof.policy});
  check(eq(expected,y.europe.challenge.pools),'tirage de la Coupe continentale Accession archivé modifié.');
 }
 function cupTables(s,id){const cup=s.worldMode.europe[id];return cup.pools.map((ids,poolId)=>C.table(ids,s.history.map(asResult),id,{season:2026+s.season-1,phase:'pool',poolId,tieBreaks:{drawOrder:s.worldMode.draws['pool:'+id]?.ranks}}));}
 function appendKnockouts(s,id,state,phases){
  if(!state.seeds)return;
  const results=s.history.map(asResult);
  const windows=lnrOpening(s)?lnrCalendar.playoffs[id]:null;
  // Use one calendar date per phase. Only the TOP 14 final has an exact published date.
  const dates=windows?Object.fromEntries(Object.entries(windows).map(([phase,window])=>[phase,window[0]])):
   s.season===1?REG.initialKnockoutDates?.[id]:undefined;
  for(const phase of phases){
   const generated=id==='srp'?SRP.knockoutFixtures({competitionId:id,season:srpSeason(s),seeds:state.seeds,phase,results,...srpOptions}):
    C.knockoutFixtures({competitionId:id,season:2026+s.season-1,seeds:state.seeds,phase,results,dates});
   for(const f of generated){
    if(s.worldMode.fixtures.some(x=>x.id===f.id))continue;
    const window=windows?.[phase];
    installFixture(s,window?{...f,scheduleSource:'lnr-published-phase-window',dateWindow:window,
     dateStatus:window[0]===window[1]?'published':'simulation-in-published-window'}:f);
   }
  }
  const final=s.history.find(r=>r.competitionId===id&&r.phase===phases.at(-1));
  if(final){state.champion=final.winner;state.finalist=final.pair.find(id=>id!==final.winner);state.phase='ended';}
  else state.phase=phases.find(phase=>s.worldMode.fixtures.some(f=>f.competitionId===id&&f.phase===phase&&!s.history.some(r=>r.fixtureId===f.id)))||phases[0];
 }
 // Phases finales d'une compétition pour le tableau de l'écran (world-phases.cjs) : lecture seule, aucun tirage. Mêmes
 // fonctions de règlement, mêmes têtes de série et mêmes dates que la création réelle des affiches (planStages).
 function phaseSpec(s,id){
  const w=s.worldMode,cup=CUPS.includes(id),l=cup?w.europe[id]:w.leagues[id];
  if(!l)return null;
  const records=s.history.filter(r=>r.competitionId===id&&r.phase!=='league'&&r.phase!=='pool');
  const installed=w.fixtures.filter(f=>f.competitionId===id&&f.phase!=='league'&&f.phase!=='pool');
  const standing=leagueId=>{const table=rows(s,leagueId);return table.some(r=>r.played>0)?table:null;};
  const windows=lnrOpening(s)?lnrCalendar.playoffs[id]:null;
  const dates=windows?Object.fromEntries(Object.entries(windows).map(([phase,window])=>[phase,window[0]])):
   s.season===1?REG.initialKnockoutDates?.[id]:undefined;
  const count=cup?16:id==='prem'?4:id==='urc'?8:japanLeague(id)&&id!==JP.leagues[0]?0:6;
  const phases=cup?['r16','quarter','semi','final']:id==='srp'?SRP.phases:id==='urc'?['quarter','semi','final']:id==='prem'?['semi','final']:
   champLeague(id)||(japanLeague(id)&&id===JP.leagues[0])?['quarter','semi','final']:japanLeague(id)?[]:['barrage','semi','final'];
  const build=(phase,seeds,results)=>
   id==='srp'?SRP.knockoutFixtures({competitionId:id,season:srpSeason(s),seeds,phase,results,...srpOptions}):
   japanLeague(id)?JP.knockout({year:japanYear(s),anchor:japanAnchor(s),seeds,phase,results}):
   nationallyMutable(id)?N.knockoutFixtures({phase,seeds,results,...nationaleOptions(s)}):
   champLeague(id)?CH.knockoutFixtures({phase,seeds,results,...champOptions(s)}):
   C.knockoutFixtures({competitionId:id,season:2026+s.season-1,seeds,phase,results,dates});
  const spec={id,kind:cup?'cup':'league',formKey:[id,s.season,lnrOpening(s)?1:0].join(':'),count,phases,build,records,installed,
   seeds:l.seeds?.length?l.seeds.slice():null,champion:l.champion??null,projected:null,table:null,cut:null,marks:[],ties:phaseTies(s,id,standing)};
  if(cup){
   const tables=cupTables(s,id);
   if(tables.some(t=>t.some(r=>r.played>0))){
    const order=cupId=>w.draws['pool:'+cupId]?.ranks;
    const elite=C.poolQualifiers({competitionId:'champions',tables:cupTables(s,'champions'),drawOrder:order('champions')});
    const mine=id==='champions'?elite:C.poolQualifiers({competitionId:id,tables,transfers:elite.transfers,drawOrder:order(id)});
    const seeds=spec.seeds||mine.qualifiers.map(r=>r.clubId),inside=new Set(seeds);
    spec.projected=seeds;
    const points=tables.flat().map(r=>({clubId:r.clubId,points:r.points}));
    spec.cut={points,lastIn:Math.min(...points.filter(r=>inside.has(r.clubId)).map(r=>r.points)),
     firstOut:Math.max(0,...points.filter(r=>!inside.has(r.clubId)).map(r=>r.points))};
   }
   return spec;
  }
  const table=standing(id);
  if(table){
   spec.table=table.map(r=>({clubId:r.clubId,points:r.points,played:r.played}));
   spec.projected=table.map(r=>r.clubId);
   // Paliers : les exemptés du premier tour (deux premiers d'un tableau à six), puis la dernière place qualifiée.
   spec.marks=count===6?[2,6]:count?[count]:[2];
  }
  return spec;
 }
 // Rencontres hors tableau : barrages entre divisions et petite finale japonaise. Réelles dès que le moteur les publie,
 // sinon annoncées avec le classement du jour (camp `null` tant qu'il dépend d'une finale à jouer).
 function phaseTies(s,id,standing){
  const w=s.worldMode,ties=[];
  const side=(clubId,league,rank=null)=>({clubId:clubId??null,league,rank});
  const played=f=>{const r=s.history.find(r=>r.fixtureId===f.id);return{fixtureId:f.id,homeId:f.homeId,date:f.date??f.simulationDate??f.dateWindow?.[0]??null,score:r?r.score.slice():null,winner:r?.winner??null};};
  const rankIn=(table,clubId)=>table?table.findIndex(r=>r.clubId===clubId)+1||null:null;
  const barrage=(kind,competitionId,homeLeague,awayLeague,awayRank)=>{
   const f=w.fixtures.find(f=>f.competitionId===competitionId),away=standing(awayLeague);
   const home=f?f.homeId:w.leagues[homeLeague]?.finalist??null,visitor=f?f.awayId:away?.[awayRank-1]?.clubId??null;
   ties.push({kind,legs:f?[played(f)]:[],home:side(home,homeLeague),away:side(visitor,awayLeague,f?rankIn(away,visitor):awayRank),winner:f?played(f).winner:null});
  };
  if(id==='elite'||id==='accession')barrage('access','access','accession','elite',13);
  if(N&&(id==='accession'||id===N.LEAGUE))barrage('access-nationale',N.ACCESS,N.LEAGUE,'accession',15);
  if(japanLeague(id)){
   const [one,two]=JP.leagues,upper=standing(one),lower=standing(two);
   const pairs=w.japan?.pairs??[0,1].map(i=>({upperId:upper?.[10+i]?.clubId??null,lowerId:lower?.[1-i]?.clubId??null,upperRank:11+i,lowerRank:2-i}));
   pairs.forEach((p,i)=>{
    const legs=w.fixtures.filter(f=>f.competitionId===JP.promotionId&&[f.homeId,f.awayId].includes(p.upperId)).map(played);
    ties.push({kind:'promotion',legs,home:side(p.upperId,one,p.upperRank),away:side(p.lowerId,two,p.lowerRank),winner:w.japan?.outcomes?.[i]?.winner??null});
   });
   const bronze=id===one&&w.fixtures.find(f=>f.competitionId===one&&f.phase==='third-place');
   if(bronze)ties.push({kind:'third-place',legs:[played(bronze)],home:side(bronze.homeId,one),away:side(bronze.awayId,one),winner:played(bronze).winner});
  }
  return ties;
 }
 function appendJapan(s,allowDraw){
  const w=s.worldMode,[one,two]=JP.leagues;
  const complete=id=>w.fixtures.filter(f=>f.competitionId===id&&f.phase==='league').every(f=>s.history.some(r=>r.fixtureId===f.id));
  for(const id of JP.leagues){
   const l=w.leagues[id];
   if(!l.seeds&&complete(id)){
    draw(s,'league:'+id,l.members,allowDraw);
    const ranked=rows(s,id);
    l.seeds=id===one?JP.playoffSeeds(ranked):ranked.slice(0,2).map(r=>r.clubId);
    if(id===two){[l.champion,l.finalist]=l.seeds;l.phase='ended';}
   }
  }
  const l=w.leagues[one],year=japanYear(s),anchor=japanAnchor(s);
  if(l.seeds){
   for(const phase of JP.phases)for(const f of JP.knockout({year,anchor,seeds:l.seeds,phase,results:s.history})){
    if(!w.fixtures.some(item=>item.id===f.id))installFixture(s,f);
   }
   const final=s.history.find(r=>r.competitionId===one&&r.phase==='final');
   const bronze=s.history.find(r=>r.competitionId===one&&r.phase==='third-place');
   if(final&&bronze){
    const ranking=JP.finalRanking(rows(s,one),s.history);
    l.champion=ranking[0].id;l.finalist=ranking[1].id;l.phase='ended';
   }else l.phase=JP.phases.find(phase=>w.fixtures.some(f=>f.competitionId===one&&f.phase===phase&&!s.history.some(r=>r.fixtureId===f.id)))||JP.phases[0];
  }
  if(l.seeds&&w.leagues[two].seeds){
   const p=JP.promotion({d1:rows(s,one),d2:rows(s,two),year,anchor});
   for(const f of p.fixtures)if(!w.fixtures.some(item=>item.id===f.id))installFixture(s,f);
   const legs=p.fixtures.flatMap(f=>{
    const r=s.history.find(r=>r.fixtureId===f.id);return r?[{fixtureId:r.fixtureId,pair:r.pair.slice(),score:r.score.slice(),tries:r.tries.slice(),conversions:r.stats.map(x=>x.conversions)}]:[];
   });
   const outcomes=p.pairs.map(pair=>JP.promotionDecision(pair,legs));
   w.japan={pairs:p.pairs,legs,outcomes,movement:outcomes.every(Boolean)?JP.move(Object.fromEntries(JP.leagues.map(id=>[id,w.leagues[id].members])),p.pairs,outcomes):null};
  }
 }
 const frenchIds=['elite','accession','nationale'];
 const frenchMembers=w=>Object.fromEntries(frenchIds.map(id=>[id,w.leagues[id].members.slice()]));
 const nationaleResult=r=>typeof CDWorldNationaleMatch==='undefined'?r:CDWorldNationaleMatch.asRuleResult(r);
 const lowerInputs=(s,nationaleFinal,result=null)=>({nationaleFinal,approval:{[nationaleFinal.champion]:true,[nationaleFinal.finalist]:true},
  result:result??undefined,resolveAccessTie:r=>r.winner,...nationaleOptions(s)});
 function appendNationale(s,allowDraw){
  const w=s.worldMode,l=w.leagues.nationale,results=s.history.map(nationaleResult),options=nationaleOptions(s);
  if(!l.seeds&&w.fixtures.filter(f=>f.competitionId===N.LEAGUE&&f.phase==='league').every(f=>s.history.some(r=>r.fixtureId===f.id))){
   draw(s,'league:'+N.LEAGUE,l.members,allowDraw);l.seeds=N.playoffSeeds(rows(s,N.LEAGUE));
  }
  if(!l.seeds)return;
  const phases=['barrage','semi','final'];
  for(const phase of phases)for(const f of N.knockoutFixtures({phase,seeds:l.seeds,results,...options})){
   if(!w.fixtures.some(current=>current.id===f.id))installFixture(s,f);
  }
  const final=N.finalOutcome({seeds:l.seeds,results,...options});
  if(!final){l.phase=phases.find(phase=>w.fixtures.some(f=>f.competitionId===N.LEAGUE&&f.phase===phase&&!s.history.some(r=>r.fixtureId===f.id)))||phases[0];return;}
  l.champion=final.champion;l.finalist=final.finalist;l.phase='ended';
  if(!w.leagues.accession.seeds)return;
  const proD2Rank=rows(s,'accession').map(r=>r.clubId),inputs=lowerInputs(s,final);
  const initial=N.accessPlan({...inputs,proD2Rank});
  if(initial.fixture&&!w.fixtures.some(f=>f.id===initial.fixture.id))installFixture(s,{...initial.fixture,date:initial.fixture.simulationDate});
  const witness=s.history.find(r=>r.fixtureId===initial.fixture?.id)||null;
  const lower=lowerInputs(s,final,witness),access=N.accessPlan({...lower,proD2Rank});
  const movement=w.movement&&access.status==='ready'?N.combineFrenchMovements({members:frenchMembers(w),ranks:{elite:rows(s,'elite').map(r=>r.clubId),accession:proD2Rank},topMovement:w.movement,lower}):null;
  w.nationale={access,witness:copy(witness),movement};
 }
 function appendChamp(s,allowDraw){
  const w=s.worldMode,l=w.leagues.champ,options=champOptions(s);
  if(!l.seeds){
   const completed=new Set(s.history.filter(r=>r.competitionId===CH.LEAGUE&&r.phase==='league').map(r=>r.fixtureId));
   if(!w.fixtures.filter(f=>f.competitionId===CH.LEAGUE&&f.phase==='league').every(f=>completed.has(f.id)))return;
   draw(s,'league:'+CH.LEAGUE,l.members,allowDraw);l.seeds=CH.playoffSeeds(rows(s,CH.LEAGUE));
  }
  const results=s.history.filter(r=>r.competitionId===CH.LEAGUE&&r.phase!=='league')
   .map(r=>CDWorldChampMatch.asRuleResult({...r,season:options.season}));
  const phases=['quarter','semi','final'];
  for(const phase of phases)for(const f of CH.knockoutFixtures({phase,seeds:l.seeds,results,...options})){
   if(!w.fixtures.some(current=>current.id===f.id))installFixture(s,f);
  }
  const final=CH.finalOutcome({seeds:l.seeds,results,...options});
  if(final){l.champion=final.champion;l.finalist=final.finalist;l.phase='ended';}
  else l.phase=phases.find(phase=>w.fixtures.some(f=>f.competitionId===CH.LEAGUE&&f.phase===phase&&!results.some(r=>r.fixtureId===f.id)))||phases[0];
 }
 function planStages(s,allowDraw=true){
  const w=s.worldMode;
  if(JP)appendJapan(s,allowDraw);
  for(const id of IDS.filter(id=>!japanLeague(id)&&!nationallyMutable(id)&&!champLeague(id))){const l=w.leagues[id],regular=w.fixtures.filter(f=>f.competitionId===id&&f.phase==='league');if(!l.seeds&&regular.every(f=>s.history.some(r=>r.fixtureId===f.id))){draw(s,'league:'+id,l.members,allowDraw);const ranked=rows(s,id);l.seeds=id==='srp'?SRP.playoffSeeds(ranked):ranked.slice(0,C.rules(id).playoffs).map(r=>r.clubId);}
   appendKnockouts(s,id,l,id==='srp'?SRP.phases:id==='urc'?['quarter','semi','final']:id==='prem'?['semi','final']:['barrage','semi','final']);
  }
  const poolsDone=['champions','challenge'].every(id=>w.fixtures.filter(f=>f.competitionId===id&&f.phase==='pool').every(f=>s.history.some(r=>r.fixtureId===f.id)));
  if(poolsDone&&!w.europe.champions.seeds){
   for(const id of ['champions','challenge'])draw(s,'pool:'+id,w.europe[id].pools.flat(),allowDraw);
   const cc=C.poolQualifiers({competitionId:'champions',tables:cupTables(s,'champions'),drawOrder:w.draws['pool:champions'].ranks});
   const challenge=C.poolQualifiers({competitionId:'challenge',tables:cupTables(s,'challenge'),transfers:cc.transfers,drawOrder:w.draws['pool:challenge'].ranks});
   check(cc.unresolved.length===0&&challenge.unresolved.length===0,'tirage européen incomplet.');
   w.europe.champions.seeds=cc.qualifiers.map(r=>r.clubId);w.europe.champions.transfers=cc.transfers.map(r=>r.clubId);w.europe.challenge.seeds=challenge.qualifiers.map(r=>r.clubId);
  }
  for(const id of ['champions','challenge'])appendKnockouts(s,id,w.europe[id],['r16','quarter','semi','final']);
  const elite=w.leagues.elite,accession=w.leagues.accession;
  if((lnrOpening(s)?!!elite.seeds:elite.champion!==null)&&accession.champion!==null&&!w.access){const atRisk=rows(s,'elite')[12].clubId;w.access={seeds:[atRisk,accession.finalist],champion:null,finalist:null,phase:'access'};}
  if(w.access){appendKnockouts(s,'access',w.access,['access']);if(w.access.champion!==null&&!w.movement){const relegated=[rows(s,'elite').at(-1).clubId],promoted=[accession.champion];if(w.access.champion===accession.finalist){relegated.push(w.access.seeds[0]);promoted.push(accession.finalist);}w.movement={promoted,relegated,elite:elite.members.filter(id=>!relegated.includes(id)).concat(promoted),accession:accession.members.filter(id=>!promoted.includes(id)).concat(relegated)};}}
  if(N)appendNationale(s,allowDraw);
  if(CH)appendChamp(s,allowDraw);
 }
 // Postes et années de naissance vérifiés (world-player-corrections.json, identifiants seulement) :
 // le joueur garde son écart à la référence V12, transposé au poste confirmé.
 function realFacts(p){
  const f=String(p.id).startsWith('world:')?REAL_FACTS[p.id]:null;if(!f)return p;
  if(f.pos&&POS.includes(f.pos)&&f.pos!==p.pos){seniorCalibration?.alignStartingRole(p,f.pos);p.gameplayPosition=f.pos;p.pos=f.pos;p.fam=FAMILIES[POS.indexOf(f.pos)];}
  if(Number.isInteger(f.birthYear)&&f.birthYear!==p.birthYear){if(Number.isFinite(p.age)&&Number.isInteger(p.birthYear))p.age+=p.birthYear-f.birthYear;p.birthYear=f.birthYear;p.ageEstimated=false;delete p.birthDate;}
  return p;
 }
 function sourcePlayer(source){
  const p=copy(source),profile=CDRosterFoundation.resolve(CDRosterFoundation.marker)?.players[p.id];
  if(profile){
   if(profile.position.basis==='official'){
    seniorCalibration?.alignStartingRole(p,profile.position.primary);
    p.gameplayPosition=profile.position.primary;
   }
   p.rosterProfile=copy(profile);p.pos=profile.position.primary;p.fam=FAMILIES[POS.indexOf(p.pos)];p.contractEnd=profile.contract.endSeason;
  }
  realFacts(p);
  // Âge des joueurs LNR : la base française date de 2025 (âge = 2025 − année de naissance) ; une carrière Monde démarre en 2026
  // comme les autres championnats (relevé du 20/11/2026 sur 165 fiches LNR : 152 avaient un an de trop peu).
  if(String(edition.mode).startsWith('world')&&String(p.id).startsWith('lnr:')&&Number.isInteger(p.birthYear)&&p.age===2025-p.birthYear)p.age=2026-p.birthYear;
  if(REG.worldProfiles[p.id])p.worldProfile=copy(REG.worldProfiles[p.id]);if(REG.nationaleQualifications?.[p.id])p.nationaleQualifications=REG.nationaleQualifications[p.id].roles.slice();return p;
 }
 function initialRoster(c){
  // The active catalogue is already deduplicated. Compatibility identities
  // are consulted only when reading an existing career, never for creation.
  return c.players.map(sourcePlayer);
 }
 // Capacité du stade (données factuelles par identifiant de club) ; absente : le module supporters retombe sur 12 000.
 const stadiumCapacity=id=>typeof CDWorldStadiumCapacities!=='undefined'&&Number.isInteger(CDWorldStadiumCapacities[id])?CDWorldStadiumCapacities[id]:undefined;
 // full : recalage complet (notes, attributs et potentiel de départ), comme à la création ; sinon les notes seules.
 function previewRoster(id,full=false){
  // Aperçu d'un club jouable : effectif tel que le manager le reçoit, sans joueurs de complément (le club joué n'a
  // plus de plancher de 40 en Monde, décision de Léo du 19/11/2026, professional-depth.cjs).
  const players=initialRoster(REG.clubs[id]);
  // Aperçu (catalogue des clubs) : seules les notes sont lues.
  // Pack de création (« talents ») : ses joueurs ajoutés et ses potentiels relevés, comme start() les donnera.
  const talents=full?packTalents():null,ajoutes=(talents?.added||[]).filter(t=>t.clubId===id&&POS.includes(t.position)&&!players.some(p=>p.id===t.id));
  for(const t of ajoutes)players.push(talentPlayer(t,t.id));
  if(seniorCalibration)seniorCalibration.apply(players,SOURCES,{clubId:id,leagueId:REG.clubs[id].leagueId,registry:REG},{ratingsOnly:!full});
  if(talents)raiseTalents(talents,[{players}]);
  return players;
 }
 // Aperçu de création d'une carrière avec repère nomsNationaliteVersion : noms de la base renommés par start(),
 // même calcul sur des copies (tous les effectifs de départ), gardé une fois calculé ; null sans le module.
 let previewNames=null;
 function previewBaseNames(){
  if(typeof nativeNomsNationalite==='undefined')return null;
  previewNames??=new Map(nativeNomsNationalite.renommerBase(REG.clubs.flatMap(c=>initialRoster(c).map(p=>({id:p.id,name:p.name})))).map(([id,,name])=>[id,name]));
  return previewNames;
 }
 // Aperçu de création (club_preview, aucune carrière) : rencontres initiales de la saison 1, celles que
 // newSeason(S,true,dailyCalendar) installe à la création (même construction, sans état ni tirage).
 function previewFixtures(dailyCalendar=false){
  const s={season:1,worldMode:dailyCalendar?{calendarPolicy:lnrPolicy}:{}};
  const partition=Object.fromEntries(IDS.map(id=>[id,REG.clubs.filter(c=>c.leagueId===id).map(c=>c.id)]));
  return baseFixtures(s,partition,REG.initialEurope).map(f=>({...f,week:weekOf(s,f.date)}));
 }
 // Rubrique « talents » du pack de création (pack-talents.cjs), posée par worker.cjs le temps de start() :
 // joueurs ajoutés à leur club de départ et potentiels relevés, par identifiants seulement. Absente : rien ne change.
 const packTalents=()=>typeof nativePackTalents!=='undefined'&&nativePackTalents&&seniorCalibration?.calibrateAdded?nativePackTalents:null;
 // Nom de base inventé (comme les joueurs de complément) : prénom et nom pris à deux coéquipiers, unique dans le monde ;
 // le pack le présente sous le vrai nom.
 function talentName(id,roster,taken,nation){
  // Carrière récente : nom de sa nation (celle du pack, sinon celle que le jeu lui donne).
  if(typeof nativeNomsNationalite!=='undefined'&&nativeNomsNationalite.actif(S)){const n=nativeNomsNationalite.joueur(id,taken,nation||null);if(n)return n;}
  const parts=roster.map(p=>String(p.name).trim().split(/\s+/)).filter(p=>p.length>1);
  for(let k=0;k<60&&parts.length;k++){const name=parts[(seedHash(id)+k*7)%parts.length][0]+' '+parts[(seedHash(id+':nom')+k*13)%parts.length].at(-1);if(!taken.has(name))return name;}
  for(let k=0;;k++){const name=FIRST[(seedHash(id)+k)%FIRST.length]+' '+LAST[(seedHash(id+':nom')+3*k)%LAST.length];if(!taken.has(name))return name;}
 }
 // Joueur ajouté par le pack : note et potentiel du barème de son championnat, avec le statut et le U20 donnés par le pack.
 function talentPlayer(t,name){
  const p={id:t.id,name,pos:t.position,fam:FAMILIES[POS.indexOf(t.position)],gameplayPosition:t.position,age:2026-t.birthYear,birthYear:t.birthYear,ageEstimated:false,
   rating:60,condition:92+seedHash(t.id)%9,injury:0,salary:1400,contractEnd:2+seedHash(t.id+':contrat')%2,appearanceBankVersion:2};
  if(t.nation)p.nationCode=t.nation;
  const potential=seniorCalibration.calibrateAdded(p,{clubId:t.clubId,leagueId:REG.clubs[t.clubId].leagueId,registry:REG},['aucune',t.statut,t.u20,'moyenne']);
  ensureSkills(p);ensureDevelopment(p);p.dev.potential=potential;
  return p;
 }
 function addTalents(talents){
  const taken=new Set(S.clubs.flatMap(c=>c.players.map(p=>p.name)));
  for(const t of talents.added||[]){
   const club=S.clubs[t.clubId];if(!club||club.players.some(p=>p.id===t.id))continue;
   if(!POS.includes(t.position))continue;
   const p=talentPlayer(t,talentName(t.id,club.players,taken,t.nation));
   taken.add(p.name);club.players.push(p);
  }
 }
 // Potentiels relevés : hausse plafonnée du potentiel de départ, jamais de baisse ; la note ne bouge pas.
 function raiseTalents(talents,clubs=S.clubs){
  const raises=new Map([...Object.entries(talents.potentials||{}),...(talents.added||[]).filter(t=>t.potential).map(t=>[t.id,t.potential])]);
  for(const club of clubs)for(const p of club.players){const r=raises.get(p.id);if(!r||!p.dev)continue;p.dev.potential=Math.max(p.dev.potential,Math.min(p.dev.potential+r[0],r[1],99),p.rating);}
 }
 function start(id,dailyCalendar=false,feuille){
  check(playable.has(id),'club jouable invalide.');
  S={version:2,commonDatabase:copy(REG.marker),rosterFoundation:copy(CDRosterFoundation.marker),club:id,season:1,round:0,
   clubs:REG.clubs.map(c=>({id:c.id,name:c.name,abbr:c.abbr,color:c.color,base:c.base,cash:c.cashMillions*1e6,goal:c.goal||'Développer le projet sportif',stadium:c.stadium,stadiumCapacity:stadiumCapacity(c.id),points:0,played:0,won:0,drawn:0,lost:0,pf:0,pa:0,bonus:0,form:[],players:initialRoster(c)})),
   schedule:[],lineup:[],reserves:[],tactic:'equilibre',training:'normal',physicalLoadVersion:1,collectivePrepVersion:1,collectiveFocus:'aucune',developmentFocusVersion:1,recruitmentIntelVersion:1,salaryDemandVersion:1,satisfactionVersion:1,relationsVersion:1,objectivesVersion:1,v39Version:1,integratedManagementVersion:1,worldVersion:1,morale:75,trust:60,history:[],news:['Le vestiaire t’attend. À toi de donner le cap pour cette nouvelle saison.'],market:[],marketWeek:-1,phase:'league',playoff:null,live:null,lastReport:null,ledger:[],trained:false};
  // Club créé (club-cree.cjs) : son identité remplace celle du club géré avant tout texte écrit dans la carrière.
  if(typeof nativeClubNouveau!=='undefined'&&nativeClubNouveau)nativeClubCree.appliquer(S,nativeClubNouveau);
  // Noms inventés selon la nationalité (07/12/2026) : carrières créées à partir d'ici seulement.
  // CD_NOMS_NATIONALITE=0 (tests de rejeu seulement) : carrière créée comme avant le 07/12/2026, sans repère.
  if(typeof nativeNomsNationalite!=='undefined'&&(typeof nativeNomsCreation==='undefined'||nativeNomsCreation))S.nomsNationaliteVersion=nativeNomsNationalite.VERSION;
  // Joueurs de la base au nom qui détonne avec leur nationalité affichée : seul le nom change (même repère).
  if(S.nomsNationaliteVersion===1)nativeNomsNationalite.renommerBase(S.clubs.flatMap(c=>c.players));
  // Berceaux des jeunes (22/12/2026, berceaux.cjs) : carrières créées à partir d'ici seulement.
  if(typeof nativeBerceaux!=='undefined'&&globalThis.nativeAncienBerceaux!==true)S.berceauxVersion=nativeBerceaux.VERSION;
  // Enfants du pays (lot 2, enfants-pays.cjs) : même règle.
  if(S.berceauxVersion===1&&globalThis.nativeAncienEnfantsPays!==true)S.enfantsPays={version:1,choix:[]};
  if(startingTerms)for(const club of S.clubs){
   if(!['prem','urc','champ'].includes(REG.clubs[club.id].leagueId))continue;
   for(const player of club.players){
    const term=startingTerms[player.id];
    if(term?.clubId!==club.id||!Number.isInteger(term.endSeason)||term.endSeason<1||term.endSeason>6)continue;
    if(term.endType==='season-end')player.contractEnd=term.endSeason;
    if(term.endType==='minimum-season-end')player.contractEnd=Math.max(player.contractEnd,term.endSeason);
   }
  }
  const talents=packTalents();if(talents)addTalents(talents);
  newSeason(S,true,dailyCalendar);setupOpposition();setupEconomy();
  if(typeof nativeProfessionalDepth!=='undefined')nativeProfessionalDepth.fill(S);
  S.aiRoster.academyAgingVersion=1;
  setupDevelopment();
  if(seniorCalibration){
   // Barème V2 (nouvelles carrières) : niveau réel du joueur, de son club et de son championnat.
   for(const club of S.clubs)seniorCalibration.apply(club.players,SOURCES,{clubId:club.id,leagueId:REG.clubs[club.id].leagueId,registry:REG});
   seniorCalibration.settle?.(S.clubs.flatMap(club=>club.players));
   if(talents)raiseTalents(talents);
   S.seniorCalibrationVersion=seniorCalibration.worldVersion??seniorCalibration.version;
  }
  club().players.forEach(ensureSatisfaction);v39Initialize();
  if(feuille!==undefined){setupManager();reglerFeuille(feuille);}
  feuilleDepart(true);refreshMarket();setupManager();careerSetup();worldSetup();save();view='dashboard';entryScreen='game';
 }
 function context(pair,direct=false){const sel=selectionDirecte(S);if(sel&&sel.homeId===pair[0]&&sel.awayId===pair[1])return copy(sel);const a=direct?amical(S):null;if(a&&a.homeId===pair[0]&&a.awayId===pair[1])return copy(a);const f=fixtures(S).find(f=>f.homeId===pair[0]&&f.awayId===pair[1]);check(!!f,'rencontre hors calendrier.');return copy(f);}
 function createClubMatch(create,fixture,pair,legacy,automated,preparation){
  const coachClub=S.club,anchor=automated&&!hasClubRole(S)&&pair.includes(coachClub);
  const released=releasedIds(S,fixture.date);
  const filtered=pair.map(id=>S.clubs[id]).filter(team=>team.players.some(p=>released.has(p.id)));
  // Rencontre de sélection (bulle) : les joueurs libérés pour la sélection sont justement ceux de la feuille.
  if(legacy||fixture.competitionId==='selection'||!anchor&&!filtered.length)return create(pair,legacy,automated,preparation);
  const rosters=filtered.map(team=>[team,team.players]);
  try{
   for(const [team,roster] of rosters)team.players=roster.filter(p=>!released.has(p.id));
   // Cover for the technical anchor must not create AI tracking data for the
   // career's club slot, which is still reserved by save validation.
   for(const id of pair)CDFranceCareer.ensureAISheet(S.clubs[id],{allowAnchor:anchor});
   // The usual match initializer treats S.club as user-managed even in an
   // automated fixture. Keep the anchor out of that branch for team selection.
   if(anchor)S.club=S.clubs.find(team=>!pair.includes(team.id)).id;
   const match=create(pair,legacy,automated,preparation);
   for(const [side,sheet] of match.sheets.entries()){
    check(![...sheet.initial,...sheet.bench].some(id=>released.has(id)),'joueur convoqué sur une feuille de club.');
    if(side!==match.userSide)check([...sheet.initial,...sheet.bench].filter(Boolean).length===23,'feuille IA incomplète après les convocations.');
   }
   return match;
  }finally{
   S.club=coachClub;
   // Emergency AI promotions belong to the original club roster as usual.
   for(const [team,roster] of rosters){
    const prior=new Set(roster.map(p=>p.id));
    const additions=team.players.filter(p=>!prior.has(p.id));
    team.players=additions.length ? roster.concat(additions) : roster;
   }
  }
 }
 function result(l){return{pair:l.pair.slice(),score:l.score.slice(),tries:l.tries.slice(),stats:copy(l.stats),weather:l.weather,duration:l.minute,...(Array.isArray(l.essaisDetail)?{essais:l.essaisDetail.map(e=>e.slice())}:{}),...(l.winner!==undefined?{winner:l.winner,decision:copy(l.decision)}:{}),...(l.worldContext?.competitionId==='srp'?CDWorldSRPMatch.historyFields(l):JP&&CDWorldJapanMatch.isFixture(l.worldContext)?CDWorldJapanMatch.historyFields(l):CH&&CDWorldChampMatch.isFixture(l.worldContext)?CDWorldChampMatch.historyFields(l):N&&typeof CDWorldNationaleMatch!=='undefined'?CDWorldNationaleMatch.historyFields(l):{})};}
 // Rencontre de l'IA : moteur complet, ou suivi de loin selon les championnats suivis (league-detail.cjs).
 // `watch(l)` (déroulé anticipé du multiplex, match-multiplex.cjs) : appelé après chaque minute jouée.
 // Sans `watch`, une rencontre dont le déroulé a été montré garde ce résultat (CDMultiplex.official).
 function simulate(f,watch=null){const full=()=>{const pair=[f.homeId,f.awayId];for(const id of pair)CDFranceCareer.ensureAISheet(S.clubs[id]);const l=createRugbyMatch(pair,null,true);if(typeof initPilotageIA==='function')initPilotageIA(l,f);for(let n=0;!l.finished;n++){check(n<=600,'limite de simulation atteinte.');l.paused=false;advanceRugby(l);if(watch)watch(l);}applyMatchInjuries(l);return result(l);};const play=()=>withMatchSuspensions(S,[f],()=>typeof CDLeagueDetail!=='undefined'?CDLeagueDetail.play(S,f,full):full());return !watch&&typeof CDMultiplex!=='undefined'?CDMultiplex.official(S,f,play):play();}
 // Affluence de chaque rencontre (compte rendu du match, idée FM n°19) : spectateurs au stade du club qui reçoit
 // (club-budget.cjs, spectateurs), tirée avant que le résultat n'entre dans sa forme ; terrain neutre : non comptée.
 // Le club du manager : public relevé ou baissé par l'humeur de ses supporters (choix de Léo du 23/11/2026).
 const affluenceMatch=(s,f)=>{
  if(f.neutral||typeof nativeClubBudget==='undefined'||typeof nativeClubBudget.spectateurs!=='function')return {};
  // Billetterie réelle (club-budget.cjs) : prix de la saison (billet ou grosse affiche) et abonnés présents ; c'est aussi
  // le public sur lequel la recette du match est encaissée.
  if(s===S&&typeof budgetSpectateursMatch==='function'&&typeof budgetActif==='function'&&budgetActif()&&!budgetFrance()){const n=budgetSpectateursMatch(s.clubs[f.homeId],f);if(Number.isInteger(n))return {affluence:n};}
  const c=s.clubs[f.homeId],n=nativeClubBudget.spectateurs({capacite:Number.isFinite(c?.stadiumCapacity)?c.stadiumCapacity:stadiumCapacity(f.homeId)??12000,
   resultats:Array.isArray(c?.form)?c.form.slice(-5):[],cle:f.homeId+'|'+s.season+'|'+f.id,phase:f.phase||'league',
   accueil:typeof investAccueil==='function'&&typeof nativeClubInvestments!=='undefined'?nativeClubInvestments.facteurAccueil(investAccueil(f.homeId)):1,
   // Humeur des supporters (club-strategy.cjs) : seulement quand le club du manager reçoit.
   humeur:f.homeId===s.club&&typeof budgetHumeur==='function'?budgetHumeur():null,
   });
  return Number.isInteger(n)?{affluence:n}:{};
 };
 const ligneResultat=(s,f,r)=>({...r,fixtureId:f.id,competitionId:f.competitionId,leagueId:f.competitionId,season:s.season,round:s.round,competitionRound:f.round,week:s.round,date:f.date,phase:f.phase,poolId:f.poolId??null,neutral:f.neutral});
 const fixtureEntry=(s,f,r)=>({...ligneResultat(s,f,r),...affluenceMatch(s,f)});
 // Du coup de sifflet final au lundi, l'historique n'a pas encore la journée (finishWeek). Lecture seule : la carrière
 // vue avec les rencontres de notre compétition déjà jouées (la nôtre, puis les autres jusqu'au jour courant, au
 // résultat gardé par le multiplex). S'il en manque une, rien : un classement à moitié à jour tromperait.
 function duJour(s){
  const w=s?.worldMode;
  if(w?.day===undefined||w.resultConfirmed!==true||!s.live?.finished||s.live.worldContext?.competitionId==='amical')return s;
  const own=userFixture(s);if(!own||s.live.pair[0]!==own.homeId||s.live.pair[1]!==own.awayId)return s;
  const today=calendarToday(s),su=w.multiplex?.results||{},connus=new Set(s.history.map(r=>r.fixtureId)),lignes=[];
  for(const f of fixtures(s)){
   if(f.competitionId!==own.competitionId||f.date>today||connus.has(f.id))continue;
   const r=f.id===own.id?result(s.live):Object.hasOwn(su,String(f.id))?su[f.id]:null;
   if(!r)return s;
   lignes.push(ligneResultat(s,f,r));
  }
  return lignes.length?{...s,history:s.history.concat(lignes)}:s;
 }
 // Ces mêmes rencontres, pour les écrans qui listent les résultats à côté de ce classement (vide hors du week-end).
 const resultatsDuJour=s=>duJour(s).history.slice(s.history.length).map(({fixtureId,competitionId,leagueId,season,round,competitionRound,week,date,phase,poolId,pair,score,tries})=>({fixtureId,competitionId,leagueId,season,round,competitionRound,week,date,phase,poolId,pair,score,tries}));
 const rowsDuJour=(s,id,...reste)=>rows(userFixture(s)?.competitionId===id?duJour(s):s,id,...reste);
 const rankedDuJour=(s,id=leagueId(s))=>worldRanked(userFixture(s)?.competitionId===id?duJour(s):s,id);
 const cupTablesDuJour=(s,id)=>cupTables(userFixture(s)?.competitionId===id?duJour(s):s,id);
 // Matchs du club (résultats datés) disputés pendant qu'un joueur était à la disposition de sa sélection.
 const matchsEnSelection=(s,id,matchs)=>matchs.filter(r=>r?.date&&!!clubReleaseOn(s,id,r.date)).length;
  function injuredOn(p,date){
   const protocol=p.commotion?.protocole;
   if(protocol&&protocol.date<=date)return date<protocol.retour;
   return p.injury&&(!p.injuryDate||p.injuryDate<=date)||p.commotion?.hist?.some(h=>h.date<=date&&date<h.retour);
  }
  function suspensionCredits(s,f){
   return [f.homeId,f.awayId].flatMap(id=>{
    const c=s.clubs[id],available=c.players.filter(p=>p.suspension>0&&!injuredOn(p,f.date)&&!clubReleaseOn(s,p.id,f.date));
    if(!available.length)return [];
    const registered=JP&&CDWorldJapanQuota.activeClub(s,id)?CDWorldJapanQuota.registrationIds(s,c):null;
    return available.filter(p=>!registered||registered.has(p.id)).map(p=>p.id);
   });
  }
 function suspendedPlayers(s,f,credits){
  if(!credits?.length)return [];
  const ids=new Set(credits);
  return [f.homeId,f.awayId].flatMap(id=>s.clubs[id].players.filter(p=>ids.has(p.id)));
 }
 function applySuspensionCredits(s,f,credits){
  for(const p of suspendedPlayers(s,f,credits))if(p.suspension>0)p.suspension--;
 }
 function purgeFixture(s,f,credits){
  const purges=s.worldMode.suspensionPurges??={};
  if(Object.hasOwn(purges,f.id))return;
  const eligible=credits??suspensionCredits(s,f);
  applySuspensionCredits(s,f,eligible);
  purges[f.id]=eligible;
 }
 function purgeConfirmedSuspensions(s){
  // Direct sans rencontre du club cette semaine (ou autre rencontre) : la clôture garde la purge, comme avant.
  const own=userFixture(s);
  if(!own||!s.live||own.id!==s.live.worldContext?.id)return;
  purgeFixture(s,own,s.live.suspensionCredits??[]);
  delete s.live.suspensionCredits;
 }
 function purgeDailySuspensions(s,date){
  if(!dailyStatus(s)?.canAdvance||date!==calendarToday(s))return;
  // Une ancienne sauvegarde peut avoir confirmé le direct avant l'ajout de la purge quotidienne.
  if(s.worldMode.resultConfirmed)purgeConfirmedSuspensions(s);
  const own=hasClubRole(s)?userFixture(s):null;
  for(const f of fixtures(s))if(f.date===date&&f!==own)purgeFixture(s,f,s.worldMode.weeklySuspensionCredits?.[f.id]);
 }
 // En cadence hebdomadaire, la séance précède le match du manager, ou clôt la semaine sans match du club.
 const weeklyTrainingDate=s=>(hasClubRole(s)?userFixture(s)?.date:null)
  ??new Date(seasonStart(s)+(s.round*7+6)*86400000).toISOString().slice(0,10);
 function rememberSuspensionsBeforeTraining(s){
  const date=weeklyTrainingDate(s),earlier=fixtures(s).filter(f=>f.date<date);
  if(earlier.length)s.worldMode.weeklySuspensionCredits=Object.fromEntries(earlier.map(f=>[f.id,suspensionCredits(s,f)]));
 }
 function withMatchSuspensions(s,matches,play){
  const purges=s.worldMode.suspensionPurges;
  if(!purges)return play();
  // La simulation différée et le multiplex doivent encore exclure les joueurs qui ont purgé CE match.
  const cleared=matches.flatMap(f=>suspendedPlayers(s,f,purges[f.id])).filter(p=>p.suspension===0);
  for(const p of cleared)p.suspension=1;
  try{return play();}finally{for(const p of cleared)p.suspension--;}
 }
 // Multiplex : rencontre jouée comme à la validation, ligne d'historique, résultat du direct et
 // classement avec des résultats provisoires, par la même fonction de table que rows().
 const multiplex=s=>({simulate:(f,watch)=>simulate(f,watch),entry:(f,r)=>fixtureEntry(s,f,r),live:()=>result(s.live),rows:(id,extra)=>rows({...s,history:s.history.concat(extra)},id)});
 function finishWeek(afterTraining){
  check(active(S)&&S.round<WEEKS&&!(S.live&&!S.live.finished),'semaine indisponible.');
  // Quotas JIFF/EQP (jiff.cjs) : feuilles de la semaine comptées ici, aussi en calendrier journalier.
  if(typeof CDJiff!=='undefined'&&CDJiff&&typeof CDJiff.beforeWeek==='function')withMatchSuspensions(S,fixtures(S),()=>CDJiff.beforeWeek(S));
  // Ce que le manager avait réglé cette semaine, pour « Même chose que la semaine dernière » (meme-semaine.cjs).
  if(typeof nativeSystems!=='undefined')nativeSystems.domain('memeSemaine')?.retenir();
  trainWeek();
  // Le dimanche, la séance fournit l'état du coup d'envoi avant les convocations du lundi.
  afterTraining?.();
  const ownFixture=userFixture(S),results=[];
  if(S.live)withMatchSuspensions(S,[ownFixture],captureReport);
  const cutoff=S.worldMode.day===undefined?weeklyTrainingDate(S):calendarToday(S);
  for(const f of fixtures(S)){
   check(!S.history.some(r=>r.fixtureId===f.id),'rencontre déjà enregistrée.');
   const live=S.live&&[f.homeId,f.awayId].includes(S.club)?S.live:null;
   let credits=[];
   if(S.worldMode.suspensionPurges?.[f.id]===undefined){
    // Une sauvegarde ancienne peut n'avoir conservé aucun état pour un match passé.
    credits=live?(live.suspensionCredits??[])
     :(S.worldMode.weeklySuspensionCredits?.[f.id]??(f.date<cutoff?[]:suspensionCredits(S,f)));
   }
   const r=live?result(live):simulate(f);
   const entry=fixtureEntry(S,f,r);
   S.history.push(entry);
   applySuspensionCredits(S,f,credits);
   // Cartons de la rencontre : sanctions posées après la purge, jamais consommées par ce match (suspensions.cjs).
   if(typeof CDDiscipline!=='undefined')CDDiscipline.rencontre(S,f,live);
   updateOppositionMorale(entry);worldRecordResult(entry);results.push(entry);
  }
  const own=results.find(r=>r.pair.includes(S.club)),won=CDFranceCareer.recordOwnOutcome(own);if(own&&S.lastReport&&Number.isInteger(own.affluence)&&String(S.lastReport.pair)===String(own.pair))S.lastReport.affluence=own.affluence;if(own&&typeof derbyAftermath==='function')derbyAftermath(S,own);
  financeWeek(ownFixture&&!ownFixture.neutral?[ownFixture.homeId,ownFixture.awayId]:null,won);worldWeeklyEconomy(results);
  // Ligne de journal d'avant les règles de direction 2 (club-directions.cjs, RULES) : bilan à l'ancienne place.
  const ancienBilan=typeof nativeDirectionRulesVersion!=='undefined'&&nativeDirectionRulesVersion<2;
  if(ancienBilan||!hasClubRole(S))careerBoardWeekReview();
  recordSatisfactionRound(S.live);recordIndividualObjectivesRound(S.live);
  // Moral ramené d'un quart vers les cinq derniers matchs, avant le relevé hebdomadaire (moral-vestiaire.cjs).
  if(typeof nativeSystems!=='undefined')nativeSystems.domain('moralVestiaire')?.lundi(results);
  if(typeof soldeReleve==='function')soldeReleve();if(typeof groupeReleve==='function')groupeReleve();
  S.live=null;S.trained=false;S.worldMode.week++;
  delete S.worldMode.weeklySuspensionCredits;
  if(S.worldMode.day!==undefined){
   S.worldMode.day=0;
   delete S.worldMode.resultConfirmed;
   delete S.worldMode.multiplex;
   delete S.worldMode.suspensionPurges;
  }
  if(S.worldMode.meteo&&S.history.some(r=>r.fixtureId===S.worldMode.meteo.fixtureId))delete S.worldMode.meteo;
  const tables=new Map();
  planStages(S);sync(S,tables);
  if(!ancienBilan&&hasClubRole(S)&&own?.phase==='league'&&own.competitionId===leagueId(S))careerBoardWeekReview(own);
  if(S.phase==='ended'){check(S.worldMode.movement&&(!JP||S.worldMode.japan?.movement)&&(!N||S.worldMode.nationale?.movement?.status==='ready')&&IDS.every(id=>S.worldMode.leagues[id].champion!==null)&&['champions','challenge'].every(id=>S.worldMode.europe[id].champion!==null),'saison terminée sans titres et mouvements.');const titleLeague=edition.version>=2?leagueId(S):'elite';S.ending=S.clubs[S.worldMode.leagues[titleLeague].champion].name+' remporte '+(edition.version>=2?REG.leagues.find(l=>l.id===titleLeague).name:'le championnat')+'. La prochaine campagne se prépare déjà.';S.worldManagement.champion=S.worldMode.leagues.elite.champion;for(const id of IDS)careerRecord('trophy',REG.leagues.find(l=>l.id===id).name,S.worldMode.leagues[id].champion,'world-'+id);news(S.ending);}
  // Le mercato de la semaine s'ouvre sur le même classement que la clôture.
  marketStandings={state:S,season:S.season,tables};
  try{refreshMarket();}finally{marketStandings=null;}
  if(typeof CDDiscipline!=='undefined')CDDiscipline.ouvrirSemaine(S);
  viderIndisponiblesFeuille();repairSheet();save();view='dashboard';
 }
 function advance(){
  check(active(S)&&S.phase==='ended'&&!S.live,'termine la saison avant l’intersaison.');
  // Le compteur est hebdomadaire. Garder le reliquat par joueur avant son vieillissement et les mutations.
  const soins=new Map();
  if(edition.mode==='world-champ'){
   const semaines=Math.floor((Date.parse(nextOpening(S))-Date.parse(calendarToday(S)))/604800000);
   for(const c of S.clubs)for(const p of c.players)if(p.injury>semaines)soins.set(p.id,p.injury-semaines);
  }
  // Bilan de la saison (classement, réputation) d'abord, comme avant ; puis le verdict A2R, avant la clôture des comptes.
  worldEndSeason();careerSeasonEnd();closeIndividualObjectivesSeason();
  if(typeof budgetCapturerCreditsAcademie==='function')budgetCapturerCreditsAcademie();
  rollDevelopmentYear();
  if(typeof a2rAvantCloture==='function')a2rAvantCloture();
  worldPrepareRenewalLiquidity();settleContracts();
  // Build next year's entrants before clearing the results they are based on.
  S.season++;newSeason(S);nativeSystems.domain('clubSheet').archiverConfrontations(S);S.history=[];S.lastReport=null;S.ending=null;S.trained=false;
  for(const c of S.clubs){c.points=c.played=c.won=c.drawn=c.lost=c.pf=c.pa=c.bonus=0;c.form=[];c.morale=75;for(const p of c.players){p.condition=100;p.injury=soins.get(p.id)??0;p.managerLoad={minutes:0,streak:0};if(p.physicalLoad)p.physicalLoad.fatigue=0;}}
  // Cumul de cartons resté sans match de saison régulière : purgé dès la reprise du championnat (suspensions.cjs).
  if(typeof CDDiscipline!=='undefined')CDDiscipline.ouvrirSemaine(S);
  ledgerEntry('Financement de début de saison',2500000);worldNewSeason(true);S.morale=75;beginDevelopmentSeason();resetSatisfactionSeason();v39SeasonReset();careerSeasonStart();feuilleDepart(true);refreshMarket();managerMobilityOnSeasonStart();
  if(soins.size)nativeSystems.domain('blessuresSaison').reporter(S);
  trimHistories(S);news('Une nouvelle saison commence. Le prochain objectif est devant nous.');save();
 }
 // Fiches de progression : plusieurs milliers de joueurs gérés gagnent une ligne par
 // saison (environ 1,7 Mo et 100 000 nœuds par an pour 116 clubs, jusqu'à douze
 // lignes). Hors du club du manager et de son centre, seules les quatre dernières
 // saisons sont gardées : la sauvegarde reste sous ses limites de taille et de nœuds.
 const OTHER_HISTORY=4;
 function trimHistories(s){
  const own=new Set([...s.clubs[s.club].players,...(s.development?.academy||[])].map(p=>p.id));
  const others=[...s.clubs.filter(c=>c.id!==s.club).flatMap(c=>c.players),...(s.aiRoster?.academies||[]).flatMap(a=>a.players),...(s.economy?.freeAgents||[]),...(s.market||[])];
  for(const p of others)if(!own.has(p.id)&&Array.isArray(p.dev?.history)&&p.dev.history.length>OTHER_HISTORY)p.dev.history=p.dev.history.slice(-OTHER_HISTORY);
 }
 function validate(s){
  check(active(s),'édition de base inconnue.');const w=s.worldMode,V=CDWorldValidation;
  if(s.seniorCalibrationVersion!==undefined)check((seniorCalibration?.versions??[seniorCalibration?.version]).includes(s.seniorCalibrationVersion),'barème senior inconnu.');
  check(V.keys(w,['version','catalogue','rules','startYear','week','leagues','fixtures','yearbook','movement','europe','draws','previousRanks','qualification',...(w.annualResults===undefined?[]:['annualResults']),...(JP?['japan']:[]),...(N?['nationale']:[]),...(CH?['champ']:[]),...(w.access===undefined?[]:['access']),...(w.day===undefined?[]:['day']),...(w.resultConfirmed===undefined?[]:['resultConfirmed']),...(w.calendarPolicy===undefined?[]:['calendarPolicy']),...(w.multiplex===undefined?[]:['multiplex']),...(w.meteo===undefined?[]:['meteo']),...(w.suspensionPurges===undefined?[]:['suspensionPurges']),...(w.weeklySuspensionCredits===undefined?[]:['weeklySuspensionCredits'])]),'métadonnées de compétition non reconnues.');
  check(w.multiplex===undefined||w.multiplex&&typeof w.multiplex.key==='string'&&w.multiplex.results&&typeof w.multiplex.results==='object'&&!Array.isArray(w.multiplex.results)&&V.keys(w.multiplex,['key','results']),'multiplex de la journée invalide.');
  check(w.meteo===undefined||w.meteo&&typeof w.meteo==='object'&&V.keys(w.meteo,METEO_KEYS)&&['string','number'].includes(typeof w.meteo.fixtureId)&&typeof w.meteo.date==='string'&&['Sec','Pluie','Vent'].includes(w.meteo.weather)&&[0,1,2].includes(w.meteo.pluie)&&[0,1,2].includes(w.meteo.vent)&&[0,1].includes(w.meteo.chaleur)&&w.meteo.terrain===(w.meteo.pluie===2?'lourd':'souple')&&[0,1].includes(w.meteo.sens)&&(w.meteo.weather==='Pluie')===(w.meteo.pluie>0)&&(w.meteo.weather==='Vent')===(w.meteo.vent>0)&&(w.meteo.weather==='Sec'||w.meteo.chaleur===0),'météo annoncée invalide.');
  check(w.calendarPolicy===undefined||lnrOpening(s)&&s.season===1&&w.day!==undefined,'politique de calendrier inconnue.');
  if(CH)check(eq(w.champ,champBoundary()),'frontières de la Division d’accession anglaise modifiées.');
  check(w.rules===edition.rules&&w.startYear===2026,'profil de règles inconnu.');
  check(saveInt(s.season,1,175)&&playable.has(s.club)&&s.playoff===null&&rosterFoundationActive(s),'saison, club ou fondation de base invalide.');
  check(Number.isInteger(w.week)&&w.week>=0&&w.week<=WEEKS&&s.round===w.week&&s.phase===(w.week===WEEKS?'ended':'league'),'horloge incohérente.');
  check(Array.isArray(s.clubs)&&s.clubs.length===REG.clubs.length,'catalogue incomplet.');
  check(V.keys(w.leagues,IDS)&&V.keys(w.europe,['champions','challenge']),'compétitions incomplètes.');
  const members=IDS.flatMap(id=>{const l=w.leagues?.[id];check(l&&Array.isArray(l.members)&&l.members.length===edition.members[id],'division incomplète.');return l.members;});
  check(members.length===playable.size&&new Set(members).size===playable.size&&members.every(id=>playable.has(id)),'appartenance de division invalide.');
  const partition=Object.fromEntries(IDS.map(id=>[id,w.leagues[id].members])),initialPartition=Object.fromEntries(IDS.map(id=>[id,REG.clubs.filter(c=>c.leagueId===id).map(c=>c.id)]));
  for(const id of IDS.filter(k=>k!=='elite'&&k!=='accession'&&!japanLeague(k)&&!nationallyMutable(k)))check(eq(partition[id],initialPartition[id]),'changement de championnat non autorisé.');
  const challengeDrawPolicy=w.qualification?.challengeDrawPolicy??null,challengeDrawStartSeason=w.qualification?.challengeDrawStartSeason??null;
  check(challengeDrawPolicy===null?challengeDrawStartSeason===null:challengeDrawPolicy===C.CHALLENGE_DRAW_POLICY&&saveInt(challengeDrawStartSeason,2,s.season),'ère du tirage de la Coupe continentale Accession inconnue.');
  check(saveArray(w.yearbook,DETAILED_SEASONS)&&w.yearbook.length===Math.min(DETAILED_SEASONS,s.season-1),'palmarès incomplet.');
  if(w.annualResults!==undefined){
   const firstDetailed=s.season-w.yearbook.length,competitions=[...IDS,...CUPS];
   check(saveArray(w.annualResults,firstDetailed-1)&&w.annualResults.length>0,'relevé annuel invalide.');
   for(const [i,y] of w.annualResults.entries()){
    check(V.keys(y,['season','standings','champions','finalists'])&&y.season===firstDetailed-w.annualResults.length+i&&
     V.keys(y.standings,IDS)&&V.keys(y.champions,competitions)&&V.keys(y.finalists,competitions),'relevé annuel invalide.');
    const all=IDS.flatMap(id=>y.standings[id]);
    check(all.length===playable.size&&new Set(all).size===all.length&&all.every(id=>playable.has(id)),'classements annuels incomplets.');
    for(const id of IDS){
     const table=y.standings[id];
     check(Array.isArray(table)&&table.length===edition.members[id]&&
      table.includes(y.champions[id])&&table.includes(y.finalists[id])&&y.champions[id]!==y.finalists[id],'palmarès annuel invalide.');
    }
    for(const id of CUPS)check([y.champions[id],y.finalists[id]].every(cid=>saveInt(cid,0,REG.clubs.length-1))&&y.champions[id]!==y.finalists[id],'palmarès annuel européen invalide.');
   }
  }
  let prior=null;
  for(const [i,y]of w.yearbook.entries()){
   check(V.keys(y,['season','standings','champions','finalists','movement','europe','draws',...(y?.challengeDraw===undefined?[]:['challengeDraw']),...(y?.detail===undefined?[]:['detail']),...(JP?['japan']:[]),...(N?['nationale']:[]),...(CH?['champ']:[])])&&y.season===s.season-w.yearbook.length+i&&V.keys(y.standings,IDS)&&V.keys(y.champions,IDS)&&V.keys(y.finalists,IDS),'archive de saison invalide.');
   check(y.detail===undefined||validArchiveDetail(y),'détail de saison archivée invalide.');
   if(CH){
    check(eq(y.champ,champBoundary()),'frontières de la Division d’accession anglaise archivées modifiées.');
    const seeds=y.standings.champ?.slice(0,6);
    check(Array.isArray(seeds)&&seeds.includes(y.champions.champ)&&seeds.includes(y.finalists.champ),'finalistes de la Division d’accession anglaise hors phase finale archivée.');
   }
   const all=IDS.flatMap(id=>y.standings[id]);check(all.length===playable.size&&new Set(all).size===playable.size&&all.every(id=>playable.has(id)),'classements archivés incomplets.');
   for(const id of IDS){const st=y.standings[id],expected=prior?.nationale?.movement[id]||prior?.movement[id]||prior?.japan?.movement[id]||initialPartition[id];check(Array.isArray(st)&&st.length===initialPartition[id].length&&st.includes(y.champions[id])&&st.includes(y.finalists[id])&&y.champions[id]!==y.finalists[id],'finalistes archivés invalides.');if(prior||y.season===1||id!=='elite'&&id!=='accession'&&!japanLeague(id)&&!nationallyMutable(id))check(st.every(cid=>expected.includes(cid)),'appartenance archivée discontinue.');}
   const m=y.movement;check(V.keys(m,['promoted','relegated','elite','accession'])&&saveArray(m.promoted,2)&&[1,2].includes(m.promoted.length)&&m.relegated?.length===m.promoted.length&&m.promoted[0]===y.champions.accession&&m.relegated[0]===y.standings.elite.at(-1),'mouvements archivés invalides.');
   if(m.promoted.length===2)check(m.promoted[1]===y.finalists.accession&&m.relegated[1]===y.standings.elite[12],'barrage archivé invalide.');
   for(const id of ['elite','accession']){const out=id==='elite'?m.relegated:m.promoted,up=id==='elite'?m.promoted:m.relegated,expected=y.standings[id].filter(cid=>!out.includes(cid)).concat(up);check(Array.isArray(m[id])&&m[id].length===expected.length&&new Set(m[id]).size===expected.length&&m[id].every(cid=>expected.includes(cid)),'partition archivée invalide.');}
   if(JP){
    const [one,two]=JP.leagues,j=y.japan;
    check(V.keys(j,['pairs','legs','outcomes','movement','members'])&&V.keys(j.members,JP.leagues),'archive des barrages Japon incomplète.');
    for(const id of JP.leagues){
     const initial=prior?.japan?.movement[id]||(y.season===1?initialPartition[id]:null);
     const members=j.members[id],standing=y.standings[id];
     check(Array.isArray(members)&&members.length===standing.length&&new Set(members).size===standing.length&&members.every(cid=>standing.includes(cid))&&(!initial||eq(initial,members)),'places japonaises archivées invalides.');
    }
    const synthetic=(id,played)=>y.standings[id].map((cid,i)=>({id:cid,rank:i+1,played,sportingTie:false}));
    const archived={season:y.season},p=JP.promotion({d1:synthetic(one,18),d2:synthetic(two,14),year:japanYear(archived),anchor:japanAnchor(archived)});
    check(eq(j.pairs,p.pairs)&&Array.isArray(j.legs)&&j.legs.length===4,'séries japonaises archivées invalides.');
    for(const [i,leg] of j.legs.entries()){
     const f=p.fixtures[i];
     check(V.keys(leg,['fixtureId','pair','score','tries','conversions'])&&leg.fixtureId===f.id&&eq(leg.pair,[f.homeId,f.awayId]),'manche japonaise archivée modifiée.');
    }
    const outcomes=p.pairs.map(pair=>JP.promotionDecision(pair,j.legs));
    check(eq(outcomes,j.outcomes)&&eq(JP.move(j.members,p.pairs,outcomes),j.movement),'mouvements japonais archivés modifiés.');
    check(y.champions[two]===y.standings[two][0]&&y.finalists[two]===y.standings[two][1]&&[y.champions[one],y.finalists[one]].every(cid=>y.standings[one].slice(0,6).includes(cid)),'palmarès japonais incompatible.');
   }
   if(N){
    const n=y.nationale,champion=y.champions.nationale,finalist=y.finalists.nationale;
    check(V.keys(n,['access','witness','movement','members'])&&V.keys(n.members,frenchIds),'archive de la Division fédérale française incomplète.');
    for(const id of frenchIds){
     const known=prior?.nationale?.movement[id]||(y.season===1?initialPartition[id]:null),members=n.members[id],standing=y.standings[id];
     check(Array.isArray(members)&&members.length===standing.length&&new Set(members).size===standing.length&&members.every(cid=>standing.includes(cid))&&(!known||eq(known,members)),'partition de la pyramide française archivée invalide.');
    }
    const historical={season:y.season},final={champion,finalist},proD2Rank=y.standings.accession,expected=N.accessPlan({...lowerInputs(historical,final),proD2Rank});
    const f=expected.fixture,r=n.witness;
    check(r&&f&&r.fixtureId===f.id&&r.season===y.season&&r.competitionId===f.competitionId&&r.phase===f.phase&&r.date===f.simulationDate&&eq(r.pair,[f.homeId,f.awayId]),'preuve de barrage de la Division fédérale française archivée absente ou incompatible.');
    V.result(r,{...f,season:y.season,date:f.simulationDate},null,edition.version);
    const lower=lowerInputs(historical,final,r),access=N.accessPlan({...lower,proD2Rank});
    const movement=N.combineFrenchMovements({members:n.members,ranks:{elite:y.standings.elite,accession:proD2Rank},topMovement:y.movement,lower});
    check(access.status==='ready'&&movement.status==='ready'&&eq(n.access,access)&&eq(n.movement,movement),'mouvements de la Division fédérale française archivés modifiés.');
   }
   check(V.keys(y.europe,['champions','challenge'])&&saveObject(y.draws),'archives européennes incomplètes.');
   const pastPools=Object.fromEntries(['champions','challenge'].map(id=>{
    const cup=y.europe[id],poolCount=id==='champions'?4:3;
    check(V.keys(cup,['pools','phase','champion','finalist','seeds',...(id==='champions'?['transfers']:[])])&&cup.phase==='ended'&&saveArray(cup.pools,poolCount)&&cup.pools.length===poolCount&&cup.pools.every(p=>saveArray(p,6)&&p.length===6&&p.every(cid=>N?[...y.standings.elite,...y.standings.prem,...y.standings.urc,...edition.guests].includes(cid):saveInt(cid,0,57))),'poules archivées invalides.');
    const ids=cup.pools.flat();check(new Set(ids).size===ids.length&&saveArray(cup.seeds,16)&&cup.seeds.length===16&&new Set(cup.seeds).size===16&&cup.seeds.includes(cup.champion)&&cup.seeds.includes(cup.finalist)&&cup.champion!==cup.finalist,'palmarès européen incomplet.');
    if(id==='champions')check(saveArray(cup.transfers,4)&&cup.transfers.length===4&&new Set(cup.transfers).size===4&&cup.transfers.every(cid=>ids.includes(cid)&&!cup.seeds.includes(cid))&&cup.seeds.every(cid=>ids.includes(cid)),'reversés archivés invalides.');
    else check(cup.seeds.every(cid=>ids.includes(cid)||y.europe.champions.transfers.includes(cid))&&y.europe.champions.transfers.every(cid=>cup.seeds.includes(cid)),'qualifiés de la Coupe continentale Accession archivés invalides.');
    V.draw(y.draws['pool:'+id],ids);return[id,ids];
   }));
   check(new Set([...pastPools.champions,...pastPools.challenge]).size===42,'club dans deux phases de poules archivées.');
   validateArchivedChallenge(s,y,pastPools.challenge,challengeDrawStartSeason);
   for(const id of IDS){const d=y.draws['league:'+id];check(d&&Array.isArray(d.clubIds)&&d.clubIds.length===y.standings[id].length&&new Set(d.clubIds).size===d.clubIds.length&&d.clubIds.every(cid=>y.standings[id].includes(cid)),'tirage de championnat archivé invalide.');V.draw(d,d.clubIds);}
   check(Object.keys(y.draws).length===IDS.length+2,'tirages archivés non reconnus.');
   prior=y;
  }
  for(const id of N?frenchIds:['elite','accession'])check(eq(partition[id],prior?(N?prior.nationale.movement[id]:prior.movement[id]):initialPartition[id]),'partition française sans provenance.');
  if(JP)for(const id of JP.leagues)check(eq(partition[id],prior?prior.japan.movement[id]:initialPartition[id]),'partition japonaise sans provenance.');
  check(eq(w.previousRanks,prior?previousRanksFor(prior.standings,partition):{}),'classements précédents incohérents.');
  const pools=Object.fromEntries(['champions','challenge'].map(id=>[id,w.europe[id].pools]));
  if(prior){const previous={europe:prior.europe,leagues:Object.fromEntries(IDS.map(id=>[id,{champion:prior.champions[id],finalist:prior.finalists[id]}]))},tables=Object.fromEntries(IDS.map(id=>[id,prior.standings[id].map(clubId=>({clubId}))]));check(saveObject(w.qualification?.drawOrders),'qualification annuelle absente.');const expected=annualEurope(s,previous,partition,tables,w.qualification.drawOrders,challengeDrawPolicy,challengeDrawStartSeason);const sansLegende=q=>({...q,provenance:q?.provenance&&{...q.provenance,caveat:undefined}});check(eq(sansLegende(w.qualification),sansLegende(expected.qualification))&&eq(pools,expected.pools),'qualification ou poules annuelles modifiées.');}
  else check(w.qualification===null&&eq(pools,REG.initialEurope),'poules initiales modifiées.');
  check(saveObject(w.draws),'registre de tirages invalide.');
  for(const [k,d]of Object.entries(w.draws)){const [kind,id]=k.split(':'),list=kind==='league'?partition[id]:kind==='pool'?pools[id]?.flat():null;check(k===kind+':'+id&&Array.isArray(list),'tirage inconnu.');V.draw(d,list);}
  check(Array.isArray(w.fixtures)&&w.fixtures.length<=(edition.limits?.maxMatches??1200),'calendrier invalide.');
  const seen=new Set(),played=new Set(),occupied=new Set();
  for(const f of w.fixtures){check(typeof f.id==='string'&&!seen.has(f.id)&&f.fixtureId===f.id&&f.season===s.season,'identifiant de rencontre invalide.');seen.add(f.id);check(Number.isInteger(f.week)&&f.week>=0&&f.week<WEEKS&&weekOf(s,f.date)===f.week,'date de rencontre invalide.');check([f.homeId,f.awayId].every(id=>Number.isInteger(id)&&id>=0&&id<REG.clubCount)&&f.homeId!==f.awayId,'équipes invalides.');check(f.bancVersion===undefined||typeof BANC_VERSION!=='undefined'&&f.bancVersion===BANC_VERSION,'version du banc de la rencontre invalide.');check(f.renvoiScoreVersion===undefined||f.renvoiScoreVersion===1,'version du renvoi de la rencontre invalide.');for(const id of[f.homeId,f.awayId]){const key=f.week+':'+id;check(!occupied.has(key),'deux rencontres dans une semaine.');occupied.add(key);}}
  const byFixture=new Map(w.fixtures.map(f=>[f.id,f]));
  for(const r of s.history){const f=byFixture.get(r.fixtureId);check(f&&!played.has(r.fixtureId),'résultat sans rencontre unique.');played.add(r.fixtureId);check(f.week<s.round&&eq(r.pair,[f.homeId,f.awayId])&&r.season===s.season&&r.competitionId===f.competitionId&&r.leagueId===f.competitionId&&r.phase===f.phase&&r.competitionRound===f.round&&r.round===f.week&&r.week===f.week&&r.date===f.date&&r.poolId===(f.poolId??null)&&r.neutral===f.neutral,'résultat incompatible avec le calendrier.');V.result(r,f,null,edition.version);}
  check(w.fixtures.filter(f=>f.week<s.round).every(f=>played.has(f.id)),'rencontres passées manquantes.');
  // Une saison générée avant le calendrier alterné (11/11/2026) est relue avec l’ancien générateur ; la saison suivante prend le nouveau.
  const shadowFor=legacyCalendar=>{const shadow={...s,worldMode:{...w,leagues:Object.fromEntries(IDS.map(id=>[id,{members:partition[id],phase:'league',champion:null,finalist:null}])),europe:Object.fromEntries(['champions','challenge'].map(id=>[id,{pools:pools[id],phase:'pool',champion:null,finalist:null}])),fixtures:baseFixtures(s,partition,pools,legacyCalendar).map(f=>fixtureShape(s,f)),movement:null,access:undefined,...(JP?{japan:null}:{}),...(N?{nationale:null}:{}),...(CH?{champ:champBoundary()}: {})}};
  planStages(shadow,false);shadow.worldMode.fixtures.sort(fixtureOrder);return shadow;};
  // Les versions du banc et du renvoi tiennent à la date de mise au calendrier, pas au calendrier recalculé.
  const calendrier=list=>list.map(({bancVersion,renvoiScoreVersion,...f})=>f),sauve=calendrier(w.fixtures);
  let shadow=shadowFor(false);if(!eq(sauve,calendrier(shadow.worldMode.fixtures))){const legacy=shadowFor(true);if(eq(sauve,calendrier(legacy.worldMode.fixtures)))shadow=legacy;}
  const requiredDraws=IDS.filter(id=>shadow.worldMode.leagues[id].seeds).map(id=>'league:'+id);
  if(shadow.worldMode.europe.champions.seeds)requiredDraws.push('pool:champions','pool:challenge');
  check(eq(Object.keys(w.draws).sort(),requiredDraws.sort()),'tirage enregistré hors de sa phase.');
  for(const key of ['fixtures','leagues','europe','access','movement',...(JP?['japan']:[]),...(N?['nationale']:[]),...(CH?['champ']:[])])check(key==='fixtures'?eq(sauve,calendrier(shadow.worldMode.fixtures)):eq(w[key],shadow.worldMode[key]),'calendrier ou phases finales modifiés : '+key+'.');
  check(eq(s.history.map(r=>r.fixtureId),w.fixtures.filter(f=>f.week<s.round).map(f=>f.id)),'ordre des résultats modifié.');
  check(eq(s.schedule,Array.from({length:WEEKS},(_,week)=>w.fixtures.filter(f=>f.week===week).map(f=>[f.homeId,f.awayId]))),'projection calendrier modifiée.');
  if(w.resultConfirmed!==undefined)check(w.resultConfirmed===true&&w.day!==undefined&&s.live?.finished===true,'confirmation de résultat incohérente.');
  if(w.day!==undefined){
   check(saveInt(w.day,0,6)&&(s.phase!=='ended'||w.day===0),'jour de carrière incohérent.');
   const f=userFixture(s),today=calendarToday(s),friendly=s.live?.worldContext?.competitionId==='amical';
   const coherent=!hasClubRole(s)?!s.live&&!w.resultConfirmed:w.resultConfirmed?f&&today>=f.date:(!f||today<=f.date)&&(!s.live||friendly||today===f?.date);
   check(coherent,'jour de carrière incohérent.');
  }
  const validCredits=credits=>saveArray(credits,200)&&credits.every(saveId)&&new Set(credits).size===credits.length;
  if(w.weeklySuspensionCredits!==undefined){
   check(s.trained&&s.phase!=='ended'&&saveObject(w.weeklySuspensionCredits)&&
    Object.entries(w.weeklySuspensionCredits).every(([id,credits])=>byFixture.get(id)?.week===s.round&&validCredits(credits)),
    'état des suspensions avant la séance invalide.');
  }
  if(w.suspensionPurges!==undefined){
   check(w.day!==undefined&&s.phase!=='ended'&&saveObject(w.suspensionPurges),'purges de suspension invalides.');
   const own=hasClubRole(s)?userFixture(s):null,today=calendarToday(s);
   for(const [id,credits] of Object.entries(w.suspensionPurges)){
    const f=byFixture.get(id);
    check(f?.week===s.round&&(f===own?w.resultConfirmed&&f.date<=today:f.date<today)&&validCredits(credits),'purge de suspension invalide.');
   }
  }
  if(s.live){
   const friendly=s.live.worldContext?.competitionId==='amical';
   if(friendly)check(typeof CDReprise!=='undefined'&&CDReprise.liveValide(s),'match amical en cours hors préparation.');
   const rencontre=friendly?s.live.worldContext:userFixture(s);
   V.live(s.live,rencontre,edition.version);
   // Renvoi disputé après des points : seulement pour une rencontre mise au calendrier depuis le lot. Contrôlé contre le
   // calendrier de la sauvegarde (CDWorldValidation.live, appelé seul sur une rencontre décrite à part, reste celui de main).
   check(s.live.renvoiScoreVersion===undefined||rencontre.renvoiScoreVersion===1,'version du renvoi hors de sa rencontre.');
   const credits=s.live.suspensionCredits;
   if(credits!==undefined){
    const suspended=new Set(s.live.pair.flatMap(id=>s.clubs[id].players.filter(p=>p.suspension>0).map(p=>p.id)));
    check(Array.isArray(credits)&&new Set(credits).size===credits.length&&credits.every(id=>suspended.has(id)),'suspensions du match invalides.');
   }
  }
  if(JP)CDWorldJapanQuota.validate(s);
  for(const id of IDS)for(const r of rows(s,id))for(const key of ['points','played','won','drawn','lost','pf','pa','bonus','form'])check(eq(s.clubs[r.clubId][key],r[key]),'classement incohérent.');
  const owned=[...s.clubs.flatMap(c=>c.players),...(s.development?.academy||[]),...(s.aiRoster?.academies||[]).flatMap(a=>a.players)],ownedIds=new Set(owned.map(p=>p.id));
  check(ownedIds.size===owned.length,'joueur dupliqué entre effectifs.');
  const market=[...(s.market||[]),...(s.economy?.freeAgents||[])],copies=new Map();
  for(const p of market){check(!ownedIds.has(p.id)&&saveNumber(p.price,0,1e9),'joueur déjà sous contrat ou prix du marché invalide.');check(!copies.has(p.id)||eq(copies.get(p.id),p),'copies du marché divergentes.');copies.set(p.id,p);}
  const players=[...owned,...market];
  for(const p of players){
   const source=SOURCES.get(p.id),profile=REG.worldProfiles[p.id]||LEGACY[p.id]?.worldProfile;
   // The saved display name belongs to the career: one started on an earlier table of base names keeps its names.
   if(String(p.id).startsWith('world:')||p.worldRatingsVersion!==undefined){
    check(source&&profile&&p.worldRatingsVersion===1&&p.lnrRatingsVersion===undefined,'identité de joueur mondiale inconnue.');
    check(p.worldProfile===profile||eq(p.worldProfile,profile),'référence initiale mondiale modifiée.');
    const facts=REAL_FACTS[p.id]?realFacts(copy(source)):source;
    for(const key of ['potential','birthYear','birthDate','ageEstimated','gameplayPosition','pos','fam']){
     const expected=key==='potential'&&s.careerVariation!==undefined?nativeCareerVariation.sourcePotential(source.potential,p.id,s.careerVariation):facts[key];
     check(p[key]===expected||eq(p[key],expected),'profil de joueur mondial incompatible : '+key);
    }
    const qualites=p.attributesV2;let valides=!!qualites&&Object.keys(qualites).length===36;
    if(valides)for(const k of Object.keys(source.attributesV2)){const v=qualites[k];if(!(Number.isFinite(v)&&v>=20&&v<=97)){valides=false;break;}}
    check(valides,'attributs mondiaux invalides.');
    check(p.hiddenTraitsV2===source.hiddenTraitsV2||eq(p.hiddenTraitsV2,source.hiddenTraitsV2),'traits initiaux mondiaux modifiés.');
   }else check(eq(p.worldProfile,profile),'référence initiale mondiale modifiée.');
  }
  return s;
 }
 // Vrai quand finishRound (global) mène à finishWeek : advanceDay passe alors par la chaîne des crochets.
 let weekChain=false;
 function installHooks(){
  const oldRanked=ranked,oldPairs=roundPairs,oldNext=nextMatch,oldLabel=label,oldFinish=finishRound,oldAdvance=advanceSeason,oldCreate=createRugbyMatch,oldFinishMatch=finishRugbyMatch;
  const oldBuild=buildSheet,oldBegin=rugbyBegin,oldTrain=trainWeek;
  ranked=function(){return active(S)?worldRanked(S):oldRanked();};
  roundPairs=function(){return active(S)?fixtures(S).map(f=>[f.homeId,f.awayId]):oldPairs();};
  nextMatch=function(){if(!active(S))return oldNext();const f=hasClubRole(S)?matchFixture(S):null;return f?[f.homeId,f.awayId]:undefined;};
  buildSheet=function(team,preferred=[],bench=[]){return oldBuild(active(S)?matchRoster(S,team):team,preferred,bench);};
  trainWeek=function(){
   if(active(S)&&S.worldMode.day===undefined&&!S.trained)rememberSuspensionsBeforeTraining(S);
   return oldTrain.apply(this,arguments);
  };
  rugbyBegin=function(reducedBench=false,afterTraining=null){
   if(active(S)&&!S.live&&S.phase!=='ended'){
    check(hasClubRole(S),'aucun mandat en club.');
    const fixture=matchFixture(S);
    if(fixture&&[...S.lineup,...S.reserves].some(id=>id&&clubReleaseOn(S,id,fixture.date))){
     if(feuilleMode()==='historique'){
      const sheet=buildSheet(matchRoster(S,club()),S.lineup,S.reserves);
      check([...sheet.lineup,...sheet.bench].filter(Boolean).length>=(reducedBench?22:23),'des joueurs sont en sélection. Complète la feuille de match du club.');
      S.lineup=sheet.lineup;S.reserves=sheet.bench;
     }else{
      clearReleasedSlots(S);
      if(feuilleMode()==='vides')repairSheet();
     }
    }
   }
   if(active(S)&&!S.live&&amical(S))return kickoffFriendly(reducedBench);
   const direct=S?.live,depart=oldBegin(reducedBench,afterTraining);
   if(active(S)&&S.live&&S.live!==direct&&typeof nativeSystems!=='undefined')nativeSystems.domain('enfantsPays').coupDEnvoi(S,S.live);
   return depart;
  };
  label=function(){return active(S)?worldLabel(S):oldLabel();};
  finishRound=function(afterTraining){return active(S)?finishWeek(afterTraining):oldFinish.apply(this,arguments);};weekChain=true;advanceSeason=function(){return active(S)?advance():oldAdvance();};
  finishRugbyMatch=function(l){if(!active(S)||!l.worldContext)return oldFinishMatch(l);if(l.worldContext.competitionId==='srp'?CDWorldSRPMatch.finish(l):JP&&CDWorldJapanMatch.isFixture(l.worldContext)?CDWorldJapanMatch.finish(l):CH&&CDWorldChampMatch.applies(l)?CDWorldChampMatch.finish(l):N&&typeof CDWorldNationaleMatch!=='undefined'&&CDWorldNationaleMatch.applies(l)?CDWorldNationaleMatch.finish(l):!japanPromotion(l.worldContext.competitionId)&&CDWorldKnockout.finish(l,edition.version))return;l.finished=true;l.paused=false;addEvent(l,'Coup de sifflet final.','end');};
  createRugbyMatch=function(pair,legacy=null,automated=false,preparation=null){
   if(!active(S))return oldCreate(pair,legacy,automated,preparation);
   const fixture=context(pair,!automated&&!legacy);
   // Rencontre sans version du banc (au calendrier avant le lot) : son match, direct ou de l'IA, garde l'ancien banc.
   // Pendant le rejeu du journal, une rencontre en banc v1 le garde même sous une ligne sans marque (worker.cjs).
   // Le contexte vm garde une copie des globales écrites de l'intérieur : bancForce (dist/rugby.js) plutôt que nativeBancVersion.
   const regimeRencontre=typeof BANC_VERSION==='undefined'?null:fixture.bancVersion!==BANC_VERSION?0:globalThis.nativeJournalReplay===true?BANC_VERSION:null;
   const forceAvant=typeof bancForce==='undefined'?null:bancForce;let match;
   if(regimeRencontre!==null)bancForce=regimeRencontre;
   try{match=createClubMatch(oldCreate,fixture,pair,legacy,automated,preparation);}
   finally{if(regimeRencontre!==null)bancForce=forceAvant;}
   match.worldContext=fixture;
   // Renvoi disputé après des points : rencontre mise au calendrier depuis le lot, match créé par une action du lot
   // (une ligne de journal écrite avant le lot se rejoue avec l'ancien renvoi).
   if(fixture.renvoiScoreVersion===1&&typeof versionRenvoiScoreCreation!=='undefined'&&versionRenvoiScoreCreation===1)match.renvoiScoreVersion=1;
   // Le direct peut être clôturé un autre jour, après un changement de disponibilité.
   if(!automated&&!legacy&&fixture.competitionId!=='amical'&&fixture.competitionId!=='selection')match.suspensionCredits=suspensionCredits(S,fixture);
   // Relâchement du favori (dist/tactical-plans.js) : tiré à la création, avant que la rencontre connaisse son
   // calendrier ; la clé n'avait pas l'identifiant du match (même tirage pour toutes les affiches d'une paire et d'une
   // journée, différent de celui du résultat rapide). On le retire une fois la rencontre rattachée à son match.
   if(match.relachementVersion===1&&typeof initializeRelachement==='function'){delete match.relachementVersion;delete match.relachementRisque;initializeRelachement(match);}
   return match;
  };
 }
 // Coup d'envoi d'un amical : celui de dist/rugby.js sans la séance d'entraînement qu'il déclenche.
 // Division fédérale française, pilier manquant : feuille à 22 comme en championnat (dist/rugby.js rugbyBegin).
 function kickoffFriendly(reducedBench=false){
  const reduced=reducedBench===true&&typeof CDNationaleReducedBench!=='undefined'?CDNationaleReducedBench:null;
  const vacantNumber=reduced?.vacancy(S);
  if(reducedBench===true&&!vacantNumber)return;
  if([...S.lineup,...S.reserves].some(id=>player(id)?.suspension>0))repairSheet();
  const preparation=matchDossier();
  if(S.manager?.delegation.lineup)autoLineup();
  if(!reduced&&sheetErrors().length)return;
  applyStaffSelection(reduced?22:23);
  if(reduced?reduced.vacancy(S)!==vacantNumber:sheetErrors().length)return;
  S.live=createRugbyMatch(nextMatch(),null,false,preparation);
  if(typeof initPilotage==='function')initPilotage(S.live);
  if(reduced){
   const sh=S.live.sheets[S.live.userSide];
   sh.bench=sh.bench.filter(Boolean);
   S.live.nationaleReducedBench={vacantNumber};
  }
  playback(S.live).cursor=0;if(!restartRules(S.live))addEvent(S.live,`Coup d’envoi. Météo : ${meteoLibelle(S.live)}.`);
  view='match';save();render();startTimer();
 }
 // Aliases prevent named inner functions shadowing the globals they replace.
 return Object.freeze({active,matchFixture,sizing,matchBonus,qualifyingPlaces,sourcePlayerKnown:id=>SOURCES.has(id),sourcePlayer:id=>SOURCES.get(id)||null,previewRoster,previewBaseNames,previewFixtures,nextClubCalendar,leagueId,ranked:worldRanked,rows,cupTables,resultatsDuJour,rowsDuJour,rankedDuJour,cupTablesDuJour,matchsEnSelection,phaseSpec,fixtures,userFixture,calendarToday,nextOpening,clubReleaseOn,clubReleaseFrom:(_s,call)=>clubFrom(call),clearReleasedSlots,prepareDailySheet,enableDaily,dailyStatus,feuilleStatus,advanceDay,purgeDailySuspensions,purgeConfirmedSuspensions,fixerMeteo,meteoAnnoncee,meteoMatch,meteoPrevue,meteoSelection,label:worldLabel,context,start,tirageEurope,finishWeek,multiplex,advance,validate,installFixture,sync,newSeason,planStages,installHooks});
};
