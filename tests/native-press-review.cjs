'use strict';
const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path'),vm=require('node:vm'),press=require('../native/engine/press.cjs');
const ctx=vm.createContext({CDNativeHeadless:true,console,save(){},render(){}}),run=s=>vm.runInContext(s,ctx);
run(fs.readFileSync(path.join(__dirname,'../dist/france-competition.js'),'utf8'));
for(const file of press.files)run(fs.readFileSync(path.join(__dirname,'../dist',file),'utf8'));
run(`S={season:1,round:2,club:1,morale:75,trust:70,live:null,clubs:[{id:0,name:'A',points:4,played:2,pf:30,pa:40,players:[]},{id:1,name:'B',points:4,played:2,pf:50,pa:30,players:[]}],history:[{leagueId:'elite',phase:'league',pair:[0,1],score:[20,10],tries:[2,1]}],franceMode:{version:1,catalogue:'france-territories-2026-10-31-v1',week:2,leagues:{elite:{members:[0,1]},accession:{members:[]}}}};const nativePress=(${press.factory.toString()})();`);
const before=run('JSON.stringify(S)');assert.equal(run("JSON.stringify(nativePress.project().journal.divisions[0].standings.map(x=>x.clubId))"),run("JSON.stringify(CDFranceCompetition.ranked(S,'elite').map(c=>c.id))"),'Classement presse et départage canonique identiques.');assert.equal(run('JSON.stringify(S)'),before);
run("S.franceMode=null;S.clubs[0].pf=30;S.clubs[0].pa=20;S.clubs[1].pf=50;S.clubs[1].pa=40;function ranked(){return [...S.clubs].sort((a,b)=>b.points-a.points||(b.pf-b.pa)-(a.pf-a.pa)||b.pf-a.pf||a.id-b.id)}");assert.equal(run("JSON.stringify(nativePress.project().journal.divisions[0].standings.map(x=>x.clubId))"),run('JSON.stringify(ranked().map(c=>c.id))'),'Départage historique par points marqués conservé.');
// Citations archivées (plus de conférence depuis le 29/11/2026 : l'échange est posé dans l'état comme l'écrivait l'ancienne
// conférence). Les libellés exacts restent relus, résistent à l'aller-retour de l'état, et les anciens libellés absents
// ressortent explicitement vides ; les libellés hostiles sont refusés.
run("S={season:1,round:2,club:1,morale:75,trust:70,live:null,clubs:Array.from({length:30},(_,id)=>({id,name:'Club '+id,points:0,played:0,pf:0,pa:0,players:[]})),history:[],franceMode:{version:1,catalogue:'france-territories-2026-10-31-v1',week:2,leagues:{elite:{members:Array.from({length:14},(_,i)=>i)},accession:{members:Array.from({length:16},(_,i)=>i+14)}}}}");
run(`{const bank=CDPressQuestionBank;S.pressConference={version:1,history:[0,1].map(i=>{const j=bank.journalists[i],q=bank.questions[(i+1)*17],a=q.answers[1];return {id:q.id,season:1,week:2,club:1,answerId:a.id,questionText:q.variants[0],answerText:a.text,journalist:{id:j.id,name:j.name,outlet:j.outlet}};})};}nativePress.validate(S)`);
const expected=JSON.parse(run('JSON.stringify(S.pressConference.history.map(h=>({id:h.id,question:h.questionText,answer:h.answerText})))'));
const quotes=()=>JSON.parse(run('JSON.stringify(nativePress.project().history.map(({id,question,answer})=>({id,question,answer})))'));
assert.deepEqual(quotes(),expected,'Question et réponse exactes conservées');
const state=run('JSON.stringify(S)');run('S=JSON.parse('+JSON.stringify(state)+');nativePress.validate(S)');assert.deepEqual(quotes(),expected);
run('delete S.pressConference.history[0].questionText;delete S.pressConference.history[0].answerText;nativePress.validate(S)');assert.equal(run('nativePress.project().history[0].question'),null,'Ancien libellé absent explicitement.');assert.equal(run('nativePress.project().history[0].answer'),null);
for(const mutate of ["S.pressConference.history[0].questionText='x'.repeat(601);S.pressConference.history[0].answerText='ok'","S.pressConference.history[0].questionText='ok';delete S.pressConference.history[0].answerText","S.pressConference.history[0].questionText=3;S.pressConference.history[0].answerText='ok'"]){run('S=JSON.parse('+JSON.stringify(state)+')');run(mutate);assert.throws(()=>run('nativePress.validate(S)'),/presse|conférence/i);}
const {createBridge}=require('../native/engine/worker.cjs');
const {signerExport}=require('./helpers/signature-export.cjs');
const {ajouterArchive}=require('./helpers/archive-presse.cjs');
for(const club of [1,6]){
 const root=fs.mkdtempSync(path.join(process.env.CD_PRESS_TEST_ROOT||require('node:os').tmpdir(),'cd-press-review-'));let b=createBridge({testVm:true,dataDir:root,seed:398,now:1700000000000}),n=0;
 const good=(command,payload={})=>{const r=b.handle({id:++n,command,payload});assert.equal(r.ok,true,command+': '+r.error);return r.model;};
 try{
  let m=good('new_career',{mode:'world-champ',club});assert.equal(m.clubLife.press.conference.available,false);assert.deepEqual(m.clubLife.press.history,[]);
  const doc=JSON.parse(good('export').meta.exportText);const rows=ajouterArchive(doc.state,{ids:['presse-0','presse-1'],answerId:'r1'});signerExport(doc,b.vm);
  const expected=rows.map(h=>({id:h.id,question:h.questionText,answer:h.answerText})),quotes=model=>model.clubLife.press.history.map(({id,question,answer})=>({id,question,answer}));
  m=good('import',{text:JSON.stringify(doc)});assert.deepEqual(quotes(m),expected);
  const text=good('export').meta.exportText;
  good('shutdown');b=createBridge({testVm:true,dataDir:root,now:1700000000000});assert.deepEqual(quotes(good('snapshot')),expected,'Vrais libellés repris, club '+club);
  const old=JSON.parse(text);old.state.pressConference.history.forEach(h=>{delete h.questionText;delete h.answerText;});signerExport(old,b.vm);
  m=good('import',{text:JSON.stringify(old)});assert.ok(m.clubLife.press.history.every(h=>h.question===null&&h.answer===null),'Ancien export compatible sans fausse citation.');
 }finally{b.close();}
}
console.log('Revue presse : départages canoniques France/historique, citations archivées exactes, export/import/reprise du vrai worker et anciens libellés absents PASS.');
