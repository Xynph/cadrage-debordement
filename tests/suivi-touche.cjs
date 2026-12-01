'use strict';
const assert = require('node:assert/strict');
const vm = require('node:vm');
const fs = require('node:fs');
const path = require('node:path');
const planning = require('../native/engine/calendar-planning.cjs');
const analysis = require('../native/engine/performance-analysis.cjs');
const pourquoi = require('../native/engine/match-pourquoi.cjs');

const club = {id: 5};
const fixture = {id:'m1',date:'2026-09-26',home:club,away:{id:7}};
const model = {club,meta:{season:1},calendar:[fixture]};
const today = '2026-09-20';
const agenda = planning.project(model,undefined,today);
const option = agenda.sessionCatalogue.find(row=>row.label==='Atelier touche');
assert.ok(option, 'L’atelier Touche doit être un choix de la fiche existante.');
assert.ok(option.qualites.avants.includes('lineoutThrow'));
const slot = agenda.sessions.find(row=>row.kind==='team');
const chosen = planning.swapSession(model,undefined,{sessionId:slot.id,kind:option.kind,label:option.label},today);
assert.deepEqual(planning.swapSession(model,chosen,{sessionId:slot.id,kind:option.kind,label:option.label},today),chosen);
const resumed = JSON.parse(JSON.stringify(chosen));
planning.validateState(resumed);
assert.equal(planning.project(model,resumed,today).sessions.filter(row=>row.label===option.label).length,1);
const remember = planning.applyTemplate({...model,calendar:[fixture,{...fixture,id:'m2',date:'2026-10-03'}]},resumed,{fixtureId:'m2',template:'standard'},'2026-09-27');
const noted = planning.project(model,remember,'2026-09-27').sessions.find(row=>row.label===option.label);
assert.ok(noted.completed && noted.forwards==='Touche' && noted.date===slot.date);

const scope = {S:{club:5,season:1,clubs:[{id:7,name:'Adversaire'}],history:[
 {fixtureId:'m0',date:'2026-09-12',pair:[7,5],score:[7,14],stats:[{lineoutThrows:12,lineoutsWon:11},{lineouts:9,lineoutThrows:7,lineoutsWon:4}]},
 {fixtureId:'old',date:'2026-09-19',pair:[5,7],score:[14,7],stats:[{lineouts:6,lineoutsWon:3},{lineoutThrows:8,lineoutsWon:8}]}
]}};
const rows = vm.runInNewContext('('+analysis.factory.toString()+')().project().matches',scope);
assert.equal(rows[1].date,'2026-09-12');
assert.equal(rows[1].stats.lineoutThrows,7);
assert.equal(rows[1].stats.lineoutsWon,4);
assert.equal(rows[0].stats.lineoutThrows,undefined);

// Appel de la vraie résolution d’une phase, avec tirage fixe et arbitre déterministe.
const rules = fs.readFileSync(path.resolve(__dirname,'../dist/rugby.js'),'utf8');
const read = name => rules.split('\n').find(line=>line.startsWith('function '+name+'('));
const stub = {
 restartRules:()=>false, frontRowRules:()=>false,
 createRugbyMatch:()=>({userSide:1,territory:50,pair:[0,1],events:[],stats:[{},{}]}),
 uniteConquete:()=>50, penaliteConquete:()=>true,
 setPieceEffects:()=>({win:0,gain:0}), conqueteBase:()=>1, collectivePreparationBonus:()=>0,
 lineoutThrowEdge:()=>0,lineoutPressureEdge:()=>0,conqueteMax:()=>.97,
 Math:{random:()=>0,max:Math.max},clamp:x=>x,rand:()=>6,addEvent:()=>{},playbookRules:()=>false,
 actionPlayer:()=>null,S:{clubs:[{abbr:'A'},{abbr:'B'}]}
};
vm.createContext(stub);
vm.runInContext(read('makeStats')+'\n'+read('contestSetPiece')+'\n('+analysis.factory.toString()+')().installHooks();',stub);
const live = stub.createRugbyMatch();
const stats = live.stats = live.stats.map(row=>({...vm.runInContext('makeStats()',stub),...row}));
stub.contestSetPiece(live,0,'lineout');
assert.equal(stats[0].lineouts,1);
assert.equal(stats[0].lineoutThrows,0,'La faute avant le lancer ne compte pas.');
stub.penaliteConquete = ()=>false;
stub.contestSetPiece(live,1,'lineout');
assert.equal(stats[1].lineoutThrows,1);
assert.equal(stats[1].lineoutsWon,1);
assert.equal(stats[0].lineoutThrows,0,'Le lancer adverse reste dans son camp.');
const old = {...live, stats:live.stats.map(row=>({...row,lineoutThrows:undefined}))};
stub.contestSetPiece(old,0,'lineout');
assert.equal(old.stats[0].lineoutThrows,undefined,'Un match sans relevé complet reste sans mesure.');
const {validate} = analysis.factory();
assert.equal(validate({live:{stats:[{lineouts:4,lineoutsWon:3}]},history:[{stats:[{lineouts:9,lineoutThrows:7,lineoutsWon:4}]}]}),true);
assert.equal(stub.createRugbyMatch([0,1],{minute:40}).stats[0].lineoutThrows,undefined);
for(const value of [-1,1.5,'4',null,10,3]){
 const invalid = {stats:[{lineouts:9,lineoutThrows:value,lineoutsWon:4}]};
 assert.throws(()=>validate({history:[invalid]}),/Relevé des lancers/);
 assert.throws(()=>validate({live:invalid}),/Relevé des lancers/);
}
const verdict = pourquoi.faits({camp:1,score:[41,17],tableau:[{cle:'touches',valeurs:[8,4],sur:[9,8],lancersJoues:true}]});
assert.match(pourquoi.raisons(verdict).raisons[0].texte,/4\/8 ballons conservés sur nos lancers joués \(8\/9 en face\)/);
console.log('Suivi de la touche : compteurs, deux orientations et atelier daté après reprise.');
