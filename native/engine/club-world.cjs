'use strict';
module.exports={files:['interclub-world-v124-v130.js'],commands:[],prelude:require('./echos-varies.cjs').prelude,factory:function nativeClubWorld(){
 const object=x=>x!==null&&typeof x==='object'&&!Array.isArray(x);
 const integer=(x,a=0,b=1000000)=>Number.isSafeInteger(x)&&x>=a&&x<=b;
 const text=(x,max=200)=>typeof x==='string'&&x.length>0&&x.length<=max&&!/[\u0000-\u001f]/.test(x);
 const check=(ok,what)=>{if(!ok)throw Error('Monde interclubs incohérent : '+what+'.');};
 const keys=(x,allowed)=>object(x)&&Object.keys(x).every(k=>allowed.includes(k));
 const world=s=>typeof CDWorldCareer!=='undefined'&&CDWorldCareer.active(s);
 const phases=['league','barrage','semi','final','access'],worldPhases=[...phases,'pool','r16','quarter'],worldCompetitions=['elite','accession','prem','urc','champions','challenge','access'];
 const copy=x=>JSON.parse(JSON.stringify(x));
 function validate(s){
  if(!s||s.interclubWorld===undefined)return true;
  const international=world(s),mode=international?CDWorldCareer.edition(s).mode:null,champ=mode==='world-champ',nationale=champ||mode==='world-nationale',japan=nationale||mode==='world-japan',pacific=japan||mode==='world-pacific',maxWeek=international?CDWorldCareer.sizing(s).maxRound:34,maxMatches=international?(CDWorldCareer.edition(s).limits?.maxMatches??1200):600,maxRivalries=international?s.clubs.length*(s.clubs.length-1)/2:435;
  const w=s.interclubWorld,clubs=new Set(s.clubs.map(c=>c.id)),club=x=>clubs.has(x),season=x=>integer(x,1,s.season);
  const allowedJapan=id=>japan&&['jlo-d1','jlo-d2','jlo-d1-d2'].includes(id);
  const allowedNationale=id=>nationale&&['nationale','access-nationale'].includes(id);
  const allowedChamp=id=>champ&&id==='champ';
 const competitionPhases=id=>allowedChamp(id)?['league','quarter','semi','final','relegation','access']:allowedNationale(id)?(id==='nationale'?['league','barrage','semi','final']:['access']):pacific&&id==='srp'?['league','elimination','semi','final']:allowedJapan(id)?({
   'jlo-d1':['league','quarter','semi','third-place','final'],'jlo-d2':['league'],'jlo-d1-d2':['promotion'],
  })[id]:worldPhases;
  const history=international?new Map(s.history.map(r=>[s.season+':'+r.fixtureId,r])):null;
  check(keys(w,['version','pairs','coaches','events','years','lastSeason','observedSeason','seen','seasonMatches'])&&w.version===1&&object(w.pairs)&&Object.keys(w.pairs).length<=clubs.size*(clubs.size-1)/2&&object(w.coaches)&&Object.keys(w.coaches).length<=clubs.size&&Array.isArray(w.events)&&w.events.length<=140&&Array.isArray(w.years)&&w.years.length<=20&&integer(w.lastSeason,0,s.season-1),'version/collections');
  for(const [key,p] of Object.entries(w.pairs)){
   check(keys(p,['a','b','games','winsA','winsB','draws','tension','years','lastWinner','lastSeason','rivalry'])&&club(p.a)&&club(p.b)&&p.a<p.b&&key===p.a+':'+p.b&&integer(p.games,1)&&integer(p.winsA)&&integer(p.winsB)&&integer(p.draws)&&p.games===p.winsA+p.winsB+p.draws&&integer(p.tension,0,100)&&Array.isArray(p.years)&&p.years.length>=1&&p.years.length<=20&&p.years.every((x,i)=>season(x)&&(!i||x>p.years[i-1]))&&p.lastSeason===p.years.at(-1)&&(p.lastWinner===null||[p.a,p.b].includes(p.lastWinner)),'face-à-face');
   if(p.rivalry!==undefined){
    const r=p.rivalry;
    check(international&&keys(r,['games','season','winner'])&&integer(r.games,0,p.games-1)&&
     (r.games===0?r.season===0&&r.winner===null&&p.tension===0:
      integer(r.season,1,p.lastSeason)&&(r.winner===null||[p.a,p.b].includes(r.winner))),'historique de rivalité');
   }
  }
  for(const [key,c] of Object.entries(w.coaches))check(keys(c,['clubId','style','pressure','consecutiveLosses','season','lastReaction','lastRound'])&&key===String(c.clubId)&&club(c.clubId)&&['Analytique','Prudent','Combattif','Protecteur','Exigeant'].includes(c.style)&&integer(c.pressure,0,100)&&integer(c.consecutiveLosses,0,20)&&season(c.season)&&text(c.lastReaction,400)&&integer(c.lastRound,0,maxWeek),'banc simulé');
  const seen=new Set();for(const e of w.events){
   check(keys(e,['id','season','round','phase','fixtureId','week','leagueId','a','b','home','away','winner','type','tension','clubId','reaction','pressure','close','upset'])&&text(e.id)&&!seen.has(e.id)&&season(e.season)&&integer(e.round,0,maxWeek)&&(international?competitionPhases(e.leagueId):phases).includes(e.phase)&&club(e.a)&&club(e.b)&&e.a!==e.b&&integer(e.home,0,250)&&integer(e.away,0,250)&&(e.winner===null||[e.a,e.b].includes(e.winner))&&['surprise','rivalite','large_ecart','nul','rencontre'].includes(e.type)&&integer(e.tension,0,100)&&club(e.clubId)&&text(e.reaction,400)&&integer(e.pressure,0,100)&&typeof e.close==='boolean'&&typeof e.upset==='boolean','résultat');
   if(international){
    check(text(e.fixtureId)&&e.id===e.season+':'+e.fixtureId&&integer(e.week,0,maxWeek-1)&&e.round===e.week&&(worldCompetitions.includes(e.leagueId)||pacific&&e.leagueId==='srp'&&e.fixtureId.startsWith('srp:')||allowedJapan(e.leagueId)&&e.fixtureId.startsWith('jlo:')||allowedNationale(e.leagueId)&&e.fixtureId.startsWith(e.leagueId+':')||allowedChamp(e.leagueId)&&e.fixtureId.startsWith('champ:')),'identité mondiale');
    if(e.season===s.season){const r=history.get(e.id);const winner=r&&(r.pair.includes(r.winner)?r.winner:r.score[0]===r.score[1]?null:r.pair[r.score[0]>r.score[1]?0:1]);check(r&&r.competitionId===e.leagueId&&r.phase===e.phase&&r.week===e.week&&r.pair[0]===e.a&&r.pair[1]===e.b&&r.score[0]===e.home&&r.score[1]===e.away&&winner===e.winner,'résultat mondial non corroboré');}
   }else if(e.fixtureId!==undefined)check(text(e.fixtureId)&&e.id===e.season+':'+e.fixtureId&&integer(e.week,0,33)&&['elite','accession','access'].includes(e.leagueId),'identité France');
   seen.add(e.id);
  }
  let previous=0;for(const y of w.years){check(keys(y,['season','matches','mostIntense','rivalries'])&&season(y.season)&&y.season>previous&&y.season<=w.lastSeason&&integer(y.matches,0,maxMatches)&&integer(y.rivalries,0,maxRivalries)&&(y.mostIntense===null||Object.hasOwn(w.pairs,y.mostIntense)),'archive saisonnière');previous=y.season;}
  // Les premières sauvegardes web n’avaient pas de registre de déduplication.
  // S’il est présent, son intégrité est requise ; aucune migration en lecture.
  if(w.observedSeason!==undefined||w.seen!==undefined||w.seasonMatches!==undefined){
   check(integer(w.observedSeason,0,s.season)&&Array.isArray(w.seen)&&w.seen.length<=maxMatches&&new Set(w.seen).size===w.seen.length&&w.seen.every(x=>text(x)&&x.startsWith(w.observedSeason+':'))&&integer(w.seasonMatches,0,maxMatches)&&w.seasonMatches===w.seen.length,'registre des rencontres');
  }
  if(international){
   const registered=new Set(w.seen);
   check(Array.isArray(w.seen)&&(!history.size||w.observedSeason===s.season)&&(w.observedSeason!==s.season||w.seen.every(id=>history.has(id)))&&w.events.every(e=>e.season!==s.season||registered.has(e.id)),'registre des rencontres mondiales');
  }
  return true;
 }
 function recoverHistory(s){
  if(!world(s)||CDWorldCareer.edition(s).mode!=='world-champ')return false;
  const current=CDInterclubWorld.state(s),stamp=r=>s.season+':'+r.fixtureId;
  const seen=new Set(current.observedSeason===s.season?current.seen:[]);
  const missing=s.history.filter(r=>r.season===s.season&&r.week<s.round&&CDInterclubWorld.historyOnly(r)&&!seen.has(stamp(r)));
  if(!missing.length)return false;
  // Les résultats existent déjà : le rattrapage passe uniquement par la mémoire.
  const shadow={...s,interclubWorld:{...current,events:[]}};
  for(const r of missing){
   shadow.round=r.week;
   const [a,b]=r.pair,key=Math.min(a,b)+':'+Math.max(a,b);
   const winner=current.pairs[key]?.lastWinner;
   const newer=s.history.some(h=>h.week>r.week&&seen.has(stamp(h))&&h.pair.includes(a)&&h.pair.includes(b));
   if(CDInterclubWorld.accept(shadow,r)&&newer)shadow.interclubWorld.pairs[key].lastWinner=winner;
  }
  const recovered=shadow.interclubWorld;
  if(!recovered.events.length)return false;
  const order=new Map(s.history.map((r,i)=>[stamp(r),i]));
  recovered.events=current.events.concat(recovered.events)
   .sort((a,b)=>a.season-b.season||(order.get(a.id)??-1)-(order.get(b.id)??-1)).slice(-140);
  recovered.seen.sort((a,b)=>order.get(a)-order.get(b));
  s.interclubWorld=recovered;
  return true;
 }
 // Compétitions › Rivalités (08/12/2026), lecture seule, rien n'est écrit : prochaine affiche de chaque duel au calendrier
 // (rencontres déjà tirées et non jouées), dernières rencontres, et chaleur du derby quand elle dépasse la tension du
 // registre (rivalité ancienne : la même valeur que le match et la presse, `derbyTension`).
 function completerDuels(s,pairs){
  const cle=(a,b)=>Math.min(a,b)+':'+Math.max(a,b),joues=new Set((s.history||[]).map(r=>r.fixtureId)),prochains=new Map();
  for(const f of s.worldMode?.fixtures||[]){
   if(f.homeId==null||f.awayId==null||typeof f.date!=='string'||joues.has(f.id))continue;
   const k=cle(f.homeId,f.awayId),connu=prochains.get(k);
   if(!connu||f.date<connu.date||f.date===connu.date&&String(f.id)<String(connu.fixtureId))prochains.set(k,{fixtureId:f.id,date:f.date,homeId:f.homeId,neutral:!!f.neutral,competitionId:f.competitionId??null});
  }
  const rencontres=nativeSystems.domain('clubSheet').rencontresDuels(s);
  for(const p of pairs){
   const k=cle(p.a,p.b),suivant=prochains.get(k),liste=rencontres.get(k);
   if(suivant){p.next=suivant;
    // Veille du derby (courrier « veille_derby » déjà reçu pour cette rencontre) : état discret, sans texte.
    if(s.clubMail?.sent?.['veille_derby:'+suivant.fixtureId]!==undefined)p.veille=true;}
   if(liste)p.meetings=liste;
   const chaleur=typeof derbyTension==='function'?derbyTension(s,p.a,p.b):0;
   if(chaleur>p.tension)p.heat=chaleur;
  }
 }
 function project(){
  if(!S)return null;const w=CDInterclubWorld.state(S);
  const france=typeof CDFranceCompetition!=='undefined'&&CDFranceCompetition.active(S);
  const archives=world(S)?copy(S.worldMode.yearbook):france?S.franceMode.yearbook.map(y=>({season:y.season,champions:y.champions.map((clubId,i)=>({leagueId:i?'accession':'elite',clubId})),movement:copy(y.movement)})):(S.worldManagement?.yearbook||[]).map(y=>copy(y));
  const events=copy(w.events).reverse();
  for(const event of events){
   if(event.leagueId==='jlo-d1'&&event.phase==='third-place')event.phaseLabel='Petite finale';
   if(event.leagueId==='jlo-d1-d2'&&event.phase==='promotion'){
    const leg=/:m0([12])$/.exec(event.fixtureId)?.[1];
    if(leg)event.phaseLabel='Manche '+leg;
    if(event.winner===null)event.reaction=CDInterclubWorld.drawReaction();
   }
  }
  const pairs=copy(Object.values(w.pairs)).sort((a,b)=>b.tension-a.tension||b.games-a.games||a.a-b.a||a.b-b.b);
  if(world(S)){
   const cumuls=nativeSystems.domain('clubSheet').cumulsConfrontations(S,Object.keys(w.pairs));
   completerDuels(S,pairs);
   // Phrases des échos : variées à l'affichage (echos-varies.cjs), la réaction enregistrée ne change pas.
   CDEchosVaries.varier(S,events,r=>CDInterclubWorld.matchWinner(r,r.phase),(a,b)=>typeof derbySeed==='function'&&derbySeed(a,b)>0);
   for(const p of pairs){
    const {dernier,...cumul}=cumuls.get(p.a+':'+p.b);
    Object.assign(p,cumul);
    if(dernier&&dernier.season>=p.lastSeason){
     p.lastSeason=dernier.season;
     p.lastWinner=dernier.winner;
    }
   }
  }
  return {events,pairs,coaches:copy(Object.values(w.coaches)),years:copy(w.years).reverse(),archives,notice:'Les confrontations, leurs résultats et les réactions du vestiaire s’inscrivent dans l’histoire de cette carrière.'};
 }
 let installed=false;
 function installHooks(){
  if(installed)return true;installed=true;
  const prior=worldRecordResult;worldRecordResult=function(r){
   const out=prior.apply(this,arguments);
   if(S&&r&&S.history.some(h=>world(S)?r.fixtureId&&h.fixtureId===r.fixtureId&&h.competitionId===r.competitionId&&h.week===r.week&&h.phase===r.phase&&h.pair[0]===r.pair[0]&&h.pair[1]===r.pair[1]&&h.score[0]===r.score[0]&&h.score[1]===r.score[1]:r.franceContext?.fixtureId?h.fixtureId===r.franceContext.fixtureId:h.round===S.round&&h.phase===S.phase&&h.pair[0]===r.pair[0]&&h.pair[1]===r.pair[1]&&h.score[0]===r.score[0]&&h.score[1]===r.score[1])){
    CDInterclubWorld.accept(S,r);
    if(r.competitionId==='jlo-d1-d2'&&r.phase==='promotion'&&r.fixtureId.endsWith(':m02'))recoverHistory(S);
   }
   return out;
  };
  const priorSeason=worldNewSeason;worldNewSeason=function(){const out=priorSeason.apply(this,arguments);if(S)CDInterclubWorld.season(S,S.season-1);return out;};return true;
 }
 function execute(){throw Error('Le monde observe les résultats ; aucune commande de score.');}
 return {project,validate,execute,installHooks,recoverHistory};
}};
