'use strict';
// Carrière commune aux trois suites des championnats suivis (tests/league-detail.cjs, -sauvegarde, -changement) :
// une seule suite était coupée à 188 s sur un runner lent (07/12/2026). Même graine, mêmes options, mêmes commandes.
const assert=require('node:assert/strict');
const fs=require('node:fs'),os=require('node:os'),path=require('node:path'),vm=require('node:vm');
const {settleClubMeetings}=require('./club-meetings.cjs');

// Le contexte VM du worker est capturé pour interroger directement le moteur.
let captured=null;
const createContext=vm.createContext;
vm.createContext=function(...args){const c=createContext.apply(this,args);if(!captured)captured=c;return c;};
const {createBridge}=require('../../native/engine/worker.cjs');

function ouvrir(){
 const root=fs.mkdtempSync(path.join(process.env.CD_WORLD_TEST_ROOT||os.tmpdir(),'cd-league-detail-'));
 let serial=0,bridge;
 const raw=(command,payload={})=>bridge.handle({id:++serial,command,payload});
 const go=(command,payload={})=>{const r=raw(command,payload);assert.equal(r.ok,true,command+' : '+r.error);return r.model;};
 const fermer=()=>{if(bridge)bridge.close();fs.rmSync(root,{recursive:true,force:true});};
 try{
  bridge=createBridge({dataDir:root,seed:827381,now:1794178800000});vm.createContext=createContext;
  assert.ok(captured,'contexte du moteur capturé');
 }catch(error){fermer();throw error;}
 const run=code=>vm.runInContext(code,captured);
 return {root,raw,go,run,fermer};
}

// Carrière Monde du Top 14 avec l’URC détaillé en plus.
const creer=go=>settleClubMeetings(go('new_career',{mode:'world-champ',club:0,detailedLeagues:['urc']}),go);

// Une saison complète de Premiership (résultats rapides) jouée par le moteur léger.
const saisonRapide=run=>JSON.parse(run(`(()=>{
   const fixtures=S.worldMode.fixtures.filter(f=>f.competitionId==='prem'&&f.phase==='league');
   const before=Object.fromEntries(S.worldMode.leagues.prem.members.flatMap(id=>S.clubs[id].players).map(p=>[p.id,p.dev?.minutes||0]));
   const quick=fixtures.every(f=>CDLeagueDetail.quickFixture(S,f));
   // Semaine après semaine : l'entraînement hebdomadaire soigne et récupère comme en carrière.
   let week=null;
   const results=fixtures.slice().sort((a,b)=>a.week-b.week).map(f=>{if(f.week!==week){week=f.week;S.trained=false;trainWeek();S.trained=false;}const r=CDLeagueDetail.simulate(S,f);CDWorldValidation.result({...r,fixtureId:f.id,competitionId:f.competitionId,season:S.season,phase:f.phase},f,null,5);return r;});
   const players=S.worldMode.leagues.prem.members.flatMap(id=>S.clubs[id].players);
   const table=Object.fromEntries(S.worldMode.leagues.prem.members.map(id=>[id,0]));
   for(const r of results){const d=r.score[0]-r.score[1];table[r.pair[0]]+=d>0?4:d===0?2:0;table[r.pair[1]]+=d<0?4:d===0?2:0;}
   const power=id=>{const c=S.clubs[id];return c.players.map(p=>p.rating).sort((a,b)=>b-a).slice(0,15).reduce((a,b)=>a+b,0)/15;};
   const own=S.worldMode.fixtures.filter(f=>f.phase==='league'&&(f.homeId===S.club||f.awayId===S.club));
   return JSON.stringify({quick,matches:results.length,
    points:results.reduce((n,r)=>n+r.score[0]+r.score[1],0)/results.length,
    tries:results.reduce((n,r)=>n+r.tries[0]+r.tries[1],0)/results.length,
    homeWins:results.filter(r=>r.score[0]>r.score[1]).length/results.length,
    table:Object.entries(table).map(([id,pts])=>[power(Number(id)),pts]),
    injured:players.filter(p=>p.injury>0).length/players.length,
    played:players.filter(p=>(p.dev?.minutes||0)>before[p.id]).length/players.length,
    detailedFixtures:{elite:S.worldMode.fixtures.filter(f=>f.competitionId==='elite').some(f=>CDLeagueDetail.quickFixture(S,f)),
     urc:S.worldMode.fixtures.filter(f=>f.competitionId==='urc').some(f=>CDLeagueDetail.quickFixture(S,f)),
     own:own.some(f=>CDLeagueDetail.quickFixture(S,f)),
     knockout:S.worldMode.fixtures.filter(f=>!['league','pool'].includes(f.phase)).some(f=>CDLeagueDetail.quickFixture(S,f))}});
  })()`));

// Une journée réelle : match délégué s'il y en a un, puis clôture et rendez-vous réglés.
function journee(model,go){
 if(model.next){if(!model.selection.valid){go('auto_lineup');if(!go('snapshot').selection.valid)go('promote_cover',{confirmed:true});}go('begin_match');go('delegate');}
 return settleClubMeetings(go('finish_round'),go);
}

module.exports={ouvrir,creer,saisonRapide,journee};
