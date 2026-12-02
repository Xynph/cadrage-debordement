'use strict';
// Championnats actifs « comme FM » : choix détaillé / résultats rapides par championnat du Monde.
const test=require('node:test');
const assert=require('node:assert/strict');
const fs=require('node:fs'),os=require('node:os'),path=require('node:path'),vm=require('node:vm');
const {settleClubMeetings}=require('./helpers/club-meetings.cjs');
const leagueDetail=require('../native/engine/league-detail.cjs');

// Le contexte VM du worker est capturé pour interroger directement le moteur.
let captured=null;
const createContext=vm.createContext;
vm.createContext=function(...args){const c=createContext.apply(this,args);if(!captured)captured=c;return c;};
const {createBridge}=require('../native/engine/worker.cjs');

const WORLD=['elite','accession','prem','urc','srp','jlo-d1','jlo-d2','nationale','champ'];

test('Estimation : plus de championnats détaillés, jamais plus rapide',()=>{
 const machines=[{},{serialMs:leagueDetail.REFERENCE.benchmarkMs.serial*2,computeMs:leagueDetail.REFERENCE.benchmarkMs.compute*2,cores:2,memoryGb:4},{cores:16,memoryGb:32}];
 const order=leagueDetail.LEVELS.map(l=>l.id);
 for(const machine of machines){
  let prior=null;
  for(let n=0;n<=WORLD.length;n++){
   const e=leagueDetail.estimate({detailed:WORLD.slice(0,n),machine});
   assert.ok(e.weekMs>0&&e.seasonMs>=e.weekMs);
   if(prior){assert.ok(e.seasonMs>prior.seasonMs,'championnat ajouté : '+WORLD[n-1]);assert.ok(order.indexOf(e.level)>=order.indexOf(prior.level));}
   prior=e;
  }
 }
 const slow=leagueDetail.estimate({detailed:WORLD,machine:machines[1]}),fast=leagueDetail.estimate({detailed:WORLD,machine:machines[2]});
 assert.ok(slow.seasonMs>fast.seasonMs,'une machine deux fois plus lente est estimée plus lente');
 assert.throws(()=>leagueDetail.estimate({detailed:'elite'}),/Championnats actifs/);
 const table=leagueDetail.costTable({});
 assert.deepEqual(table.levels.map(l=>l.stars),[5,4,3,2,1],'jauge à 5 étoiles');
 assert.deepEqual(table.levels.map(l=>l.state),['succes','succes','alerte','danger','danger'],'couleurs d’état du thème');
 for(const id of WORLD)assert.ok(table.leagues[id].extraDetailedMs>0&&table.leagues[id].quickMs>=0,id);
 const sum=table.baseSeasonMs+WORLD.reduce((n,id)=>n+table.leagues[id].extraDetailedMs,0);
 assert.ok(Math.abs(sum-leagueDetail.estimate({detailed:WORLD}).seasonMs)<=WORLD.length,'la jauge de l’interface additionne le même tableau');
});

test('Vitesse estimée : seuils en données, de 5 étoiles sous 12 s à 1 étoile dès 30 s',()=>{
 const data=require('../native/engine/vitesse-jeu.json');
 assert.equal(data.cibleChoixAuto,4);assert.equal(leagueDetail.AUTO_TARGET,4);
 assert.deepEqual(data.crans.map(c=>c.sousSemaineMs),[12000,20000,24000,30000,null]);
 // Machine simulée : on choisit la vitesse de calcul pour viser une semaine donnée.
 const R=leagueDetail.REFERENCE,base=leagueDetail.estimate({detailed:[]}).weekMs;
 const at=week=>{const f=week/base;return {serialMs:R.benchmarkMs.serial*f,computeMs:R.benchmarkMs.compute*f,cores:8,memoryGb:16};};
 for(const [week,stars] of [[11000,5],[11999,5],[12001,4],[19999,4],[20001,3],[23999,3],[24001,2],[29999,2],[30001,1],[40000,1]])
  assert.equal(leagueDetail.estimate({detailed:[],machine:at(week)}).stars,stars,week+' ms');
});

test('Choix automatique selon le PC : déterministe, vise 4 étoiles, pays du club d’abord',()=>{
 const all=Object.keys(leagueDetail.SEASON_MATCHES);
 const machine=(serialMs,computeMs)=>({serialMs,computeMs,cores:8,memoryGb:16});
 // Un PC rapide tient sous 20 s avec tous les championnats ; le PC de référence garde le club seul.
 assert.deepEqual(leagueDetail.autoChoice({own:'elite',machine:machine(7,19)}),all);
 assert.deepEqual(leagueDetail.autoChoice({own:'elite',machine:{}}),['elite']);
 assert.deepEqual(leagueDetail.autoChoice({own:'elite',machine:machine(13.3,47)}),['elite']);
 assert.deepEqual(leagueDetail.autoChoice({own:'elite',machine:machine(7.7,20.7)}),['elite','accession','nationale','prem','champ','srp','jlo-d2']);
 // Machine moyenne simulée : résultat figé, toujours sous la cible ou le club seul.
 const mid=machine(8.7,20.8),first=leagueDetail.autoChoice({own:'prem',machine:mid});
 for(let i=0;i<5;i++)assert.deepEqual(leagueDetail.autoChoice({own:'prem',machine:mid}),first,'même machine, même choix');
 assert.ok(first.includes('prem'));
 assert.ok(leagueDetail.estimate({detailed:first,machine:mid}).stars>=4);
 const extra=all.filter(id=>!first.includes(id));
 for(const id of extra)assert.ok(leagueDetail.estimate({detailed:[...first,id],machine:mid}).stars<4,'ajouter '+id+' passerait sous 4 étoiles');
 // Le Championship (même pays) passe avant les autres ; la D2 japonaise ne tient plus sous la cible.
 assert.deepEqual(first,['elite','prem','champ','srp']);
 // L'interface lit le même choix dans le tableau des coûts.
 const table=leagueDetail.costTable(mid);
 assert.deepEqual(table.auto.prem,first);assert.equal(table.autoTarget,4);assert.deepEqual(table.auto[''],leagueDetail.autoChoice({own:'',machine:mid}));
});

test('Banc d’essai : mesure positive et stable',()=>{
 const b=leagueDetail.benchmark();
 assert.equal(b.version,2);assert.ok(b.serialMs>0&&b.computeMs>0);
});

test('Banc d’essai : une passe aberrante ne change ni les étoiles ni le choix automatique',()=>{
 const normale={serialMs:8.7,computeMs:20.8,checksum:123};
 const mesurer=passes=>{
  let i=0;
  const mesure=leagueDetail.benchmark(()=>passes[i++]);
  assert.equal(i,passes.length,'les trois passes doivent être prises en compte');
  return mesure;
 };
 const reference=mesurer([normale,normale,normale]);
 assert.deepEqual([reference.serialMs,reference.computeMs],[8.7,20.8]);
 for(const aberrante of [{serialMs:40,computeMs:100},{serialMs:0.1,computeMs:0.1}]){
  const mesure=mesurer([{...aberrante,checksum:123},normale,normale]);
  assert.deepEqual(mesure,reference);
  const machine={...mesure,cores:8,memoryGb:16};
  assert.equal(leagueDetail.estimate({detailed:['elite'],machine}).stars,4);
  assert.equal(leagueDetail.estimate({detailed:WORLD,machine}).stars,3);
  assert.deepEqual(leagueDetail.costTable(machine).auto.prem,['elite','prem','champ','srp']);
 }
 assert.deepEqual(mesurer([{...normale,serialMs:40},normale,{...normale,computeMs:100}]),reference);
});

test('Carrière Monde : choix enregistré, validé, résultats rapides cohérents sur une saison',()=>{
 const root=fs.mkdtempSync(path.join(process.env.CD_WORLD_TEST_ROOT||os.tmpdir(),'cd-league-detail-'));
 let serial=0,bridge;
 const raw=(command,payload={})=>bridge.handle({id:++serial,command,payload});
 const go=(command,payload={})=>{const r=raw(command,payload);assert.equal(r.ok,true,command+' : '+r.error);return r.model;};
 try{
  bridge=createBridge({dataDir:root,seed:827381,now:1794178800000});vm.createContext=createContext;
  assert.ok(captured,'contexte du moteur capturé');
  const run=code=>vm.runInContext(code,captured);
  // Banc d'essai sans carrière.
  const cache=path.join(root,'PrototypeGodot','banc-essai.json');
  const ancienBanc={version:1,runtime:process.version,serialMs:80,computeMs:200};
  fs.writeFileSync(cache,JSON.stringify(ancienBanc));
  const bench=go('league_benchmark',{cores:8,memoryGb:16}).meta.leagueBenchmark;
  assert.ok(bench.serialMs>0&&bench.costs.leagues.urc.extraDetailedMs>0&&bench.cores===8);
  assert.equal(bench.version,2,'l’ancienne mesure à passe unique doit être remplacée');
  assert.equal(bench.cached,false);
  assert.deepEqual(go('league_benchmark',{cores:8,memoryGb:16}).meta.leagueBenchmark,{...bench,cached:true});
  assert.equal(go('league_benchmark',{cores:8,memoryGb:16,refresh:true}).meta.leagueBenchmark.cached,false);
  assert.equal(raw('league_benchmark',{gpu:1}).ok,false);
  // Choix invalides refusés avant toute création.
  for(const bad of ['urc',['inconnu'],['urc','urc'],[1]])assert.equal(raw('new_career',{mode:'world-champ',club:0,detailedLeagues:bad}).ok,false,JSON.stringify(bad));
  let model=settleClubMeetings(go('new_career',{mode:'world-champ',club:0,detailedLeagues:['urc']}),go);
  const own=model.clubLife.leagueDetail.own;
  assert.equal(own,'elite');
  let state=JSON.parse(go('export').meta.exportText).state;
  const {salt,...rest}=state.leagueDetail;
  assert.deepEqual(rest,{version:2,policy:'league-detail-v2',detailed:['elite','urc'],pending:null},'le championnat du club est toujours détaillé');
  assert.ok(Number.isInteger(salt)&&salt>=0&&salt<=0xffffffff,'graine du flux séparé');
  assert.deepEqual(model.clubLife.leagueDetail.leagues.filter(l=>l.detailed).map(l=>l.id),['elite','urc']);

  // Une saison complète de Premiership (résultats rapides) jouée par le moteur léger.
  const season=JSON.parse(run(`(()=>{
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
  console.log(JSON.stringify({points:season.points,tries:season.tries,homeWins:season.homeWins,injured:season.injured,played:season.played}));
  assert.equal(season.quick,true);assert.equal(season.matches,90);
  assert.ok(season.points>=35&&season.points<=65,'points par match : '+season.points);
  // Premiership : jeu ouvert, calé sur le moteur complet depuis le 18/11 (8,8 essais par match au complet, 7,96 en 2024-25 ;
  // docs/top14-dispute-20261117.md §14 quater) ; l'ancienne borne de 8 datait d'un résultat rapide à 5,9 essais partout.
  assert.ok(season.tries>=6&&season.tries<=10,'essais par match : '+season.tries);
  assert.ok(season.homeWins>=.45&&season.homeWins<=.85,'victoires à domicile : '+season.homeWins);
  assert.ok(season.injured<.2,'blessés en fin de saison : '+season.injured);
  assert.ok(season.played>.3,'progression : des joueurs gagnent du temps de jeu');
  // Les équipes les plus fortes finissent en moyenne devant (corrélation positive).
  const xs=season.table.map(r=>r[0]),ys=season.table.map(r=>r[1]),mx=xs.reduce((a,b)=>a+b)/xs.length,my=ys.reduce((a,b)=>a+b)/ys.length;
  const cov=xs.reduce((n,x,i)=>n+(x-mx)*(ys[i]-my),0);assert.ok(cov>0,'la hiérarchie sportive est respectée');
  assert.deepEqual(season.detailedFixtures,{elite:false,urc:false,own:false,knockout:false});

  // Deux semaines réelles : les résultats rapides passent la validation de sauvegarde et l'import.
  for(let week=0;week<2;week++){
   if(model.next){if(!model.selection.valid){go('auto_lineup');if(!go('snapshot').selection.valid)go('promote_cover',{confirmed:true});}go('begin_match');go('delegate');}
   model=settleClubMeetings(go('finish_round'),go);
  }
  const text=go('export').meta.exportText;state=JSON.parse(text).state;
  assert.ok(state.history.some(r=>r.competitionId==='nationale'),'la Nationale a joué en résultats rapides');
  go('import',{text});

  // Changement en cours de partie (Paramètres) : prévu, puis appliqué à la journée suivante.
  model=go('league_detail_set',{detailed:['prem','jlo-d1']});
  assert.deepEqual(model.clubLife.leagueDetail.pending,['elite','prem','jlo-d1']);
  assert.deepEqual(model.clubLife.leagueDetail.leagues.filter(l=>l.detailed).map(l=>l.id),['elite','urc'],'aucun effet avant la journée suivante');
  assert.equal(raw('league_detail_set',{detailed:['nulle-part']}).ok,false);
  assert.equal(raw('league_detail_set',{detailed:[],extra:1}).ok,false);
  if(model.next){if(!model.selection.valid){go('auto_lineup');if(!go('snapshot').selection.valid)go('promote_cover',{confirmed:true});}go('begin_match');go('delegate');}
  model=settleClubMeetings(go('finish_round'),go);
  const applied=JSON.parse(run('JSON.stringify(S.leagueDetail)'));
  assert.deepEqual([applied.detailed,applied.pending],[['elite','prem','jlo-d1'],null],'appliqué dès la journée suivante');
  assert.deepEqual(model.clubLife.leagueDetail.leagues.filter(l=>l.detailed).map(l=>l.id),['elite','prem','jlo-d1']);
  // Sauvegardes trafiquées refusées.
  const forged=JSON.parse(text);
  for(const breakage of [s=>{s.leagueDetail.detailed=['inconnu'];},s=>{s.leagueDetail.extra=1;},s=>{s.leagueDetail.detailed=['urc','elite'];},s=>{s.leagueDetail.pending=[];},s=>{s.leagueDetail.salt=-1;},s=>{delete s.leagueDetail.salt;}]){
   const copy=JSON.parse(JSON.stringify(forged));breakage(copy.state);
   const r=raw('import',{text:JSON.stringify(copy)});assert.equal(r.ok,false);assert.match(r.error,/Championnats actifs/);
  }
 }finally{if(bridge)bridge.close();fs.rmSync(root,{recursive:true,force:true});}
});
