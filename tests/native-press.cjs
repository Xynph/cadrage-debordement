'use strict';
// Presse native en lecture seule (la conférence de presse n'existe plus depuis le 29/11/2026) : projection pure du journal
// (classements, faits passés), validation stricte des archives conservées (pressRelations, pressConference), crochet de
// changement de saison. Les archives sont posées directement dans l'état, comme les écrivait l'ancienne conférence.
const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path'),vm=require('node:vm');
const press=require('../native/engine/press.cjs');
const ctx=vm.createContext({CDNativeHeadless:true,console,Math:Object.assign(Object.create(Math),{random(){throw Error('RNG interdit en lecture');}}),document:{addEventListener(){throw Error('Installation web interdite');}},save(){},render(){}});
for(const file of press.files)vm.runInContext(fs.readFileSync(path.join(__dirname,'../dist',file),'utf8'),ctx);
const run=s=>vm.runInContext(s,ctx);
run(`S={season:1,round:0,club:29,morale:75,trust:70,live:null,phase:'league',clubs:Array.from({length:30},(_,id)=>({id,name:'Club '+id,points:id,played:0,pf:0,pa:0,players:[]})),history:[],franceMode:{version:1,week:34,leagues:{elite:{members:Array.from({length:14},(_,i)=>i)},accession:{members:Array.from({length:16},(_,i)=>i+14)}}}};const nativePress=(${press.factory.toString()})();`);
const before=run('JSON.stringify(S)');const p=JSON.parse(run('JSON.stringify(nativePress.project())'));
assert.equal(p.context.week,34);assert.equal(p.conference.available,false,'Plus de conférence de presse');assert.deepEqual(p.conference.questions,[]);assert.deepEqual(p.invitations,[]);
assert.equal(run('JSON.stringify(S)'),before,'Projection pure sans initialisation');
assert.equal(p.journal.divisions.length,2);assert.equal(p.journal.divisions[1].standings[0].clubId,29);
// Archive conservée d'une ancienne conférence (semaine 34) : relations, échange cité, mémoire du journaliste.
run(`S.pressRelations=CDPressRelations.interview(CDPressRelations.create('club-29'),{season:1,week:34,topic:'form',tone:'honest'}).state;
 {const bank=CDPressQuestionBank,j=bank.journalists[0],q=bank.questions[17],a=q.answers[1];
  S.pressConference={version:1,history:[{id:q.id,season:1,week:34,club:29,answerId:a.id,questionText:q.variants[0],answerText:a.text,journalist:{id:j.id,name:j.name,outlet:j.outlet}}]};
  S.pressPeople=CDPressRelations.recordDialogue(undefined,j,{season:1,week:34,club:29,questionId:q.id,answerId:a.id},1);}
 nativePress.validate(S)`);
assert.equal(run('S.pressRelations.week'),34);
const lu=JSON.parse(run('JSON.stringify(nativePress.project())'));
assert.equal(lu.history.length,1,'L’archive est relue dans l’historique');assert.equal(lu.history[0].week,34);assert.equal(lu.people.find(x=>x.encounters===1).memory.length,1);
assert.equal(lu.conference.available,false,'Une archive ne rouvre aucune conférence');
const saved=run('JSON.stringify(S)');
for(const mutate of ["S.pressRelations.version=999","S.pressRelations.week=35","S.pressRelations.history=[{}]","S.pressRelations.used=['1:0:form','1:0:form']","S.pressConference.history[0].answerId='r9'","S.pressConference.history[0].week=35","S.pressConference.history.push({...S.pressConference.history[0]})"]){run('S='+saved);run(mutate);assert.throws(()=>run('nativePress.validate(S)'),/presse|conférence|Interview/i,mutate);}
run('delete S.pressRelations;delete S.pressConference;delete S.pressPeople');
run("S.history=[{season:2,week:0,pair:[0,1],score:[30,10]},{season:1,week:35,pair:[1,2],score:[10,0]},{season:1,week:33,pair:[28,29],score:[12,17],leagueId:'accession'}]");
const facts=JSON.parse(run('JSON.stringify(nativePress.project().journal.divisions.flatMap(d=>d.results))'));assert.equal(facts.length,1);assert.deepEqual(facts[0].clubIds,[28,29]);assert.deepEqual(facts[0].score,[12,17]);assert.equal(facts[0].title,undefined);
run("S.franceMode=null;S.clubs=S.clubs.slice(0,14);S.club=0;S.round=26;S.history=[]");const historic=JSON.parse(run('JSON.stringify(nativePress.project())'));assert.equal(historic.context.week,26);
run("S.pressRelations=CDPressRelations.create('club-0');S.pressRelations.mediaTrust=20;function advanceSeason(){S.season++;S.round=0;return 'saison';}nativePress.installHooks();nativePress.installHooks();");
assert.equal(run('advanceSeason()'),'saison');assert.equal(run('S.pressRelations.season'),2);assert.equal(run('S.pressRelations.mediaTrust'),25,'Rapprochement annuel une seule fois.');
run("S.season=3;S.pressRelations=CDPressRelations.nextSeason(CDPressRelations.nextSeason(CDPressRelations.interview(CDPressRelations.create('club-0'),{topic:'form',tone:'honest',season:1,week:0}).state));");
assert.doesNotThrow(()=>run('nativePress.validate(S)'),'Les anciennes histoires restent valides après expiration des clés anti-doublons.');
run('S.pressRelations.stories.push({...S.pressRelations.stories[0]})');assert.throws(()=>run('nativePress.validate(S)'),/presse/i,'Une histoire ne doit pas apparaître deux fois.');
run("S.pressRelations=CDPressRelations.interview(CDPressRelations.create('club-0'),{topic:'form',tone:'honest',season:1,week:2}).state;S.pressRelations.week=0");assert.throws(()=>run('nativePress.validate(S)'),/presse/i,'Les historiques ne doivent pas être postérieurs au namespace presse.');
// Migration de sauvegarde : l'agenda des invitations et la délégation disparaissent, les archives restent.
run("S.pressRelations=CDPressRelations.create('club-0');S.pressInvitations={version:1,entries:[]};S.pressDelegation={version:1,ordinary:'moi',delegated:[]}");
assert.equal(run('nativePress.migrateLegacy(S)'),true);assert.equal(run('S.pressInvitations===undefined&&S.pressDelegation===undefined&&!!S.pressRelations'),true);assert.equal(run('nativePress.migrateLegacy(S)'),false);
console.log('Presse native : lecture pure, semaines34/26, archives, contexte, historique strict, divisions, faits futurs exclus, migration PASS.');
