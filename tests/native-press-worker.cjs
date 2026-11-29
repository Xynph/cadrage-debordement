'use strict';
// Presse du vrai worker en lecture seule (la conférence n'existe plus depuis le 29/11/2026) : projection publiée, lecture
// pure (snapshot, export), commande retirée refusée, archives d'ancienne conférence importées / exportées / reprises à
// l'identique, espaces presse hostiles refusés à l'import, anciens libellés et mémoire personnelle compris.
const {signerExport}=require('./helpers/signature-export.cjs');
const {ajouterArchive}=require('./helpers/archive-presse.cjs');
const relations=require('../dist/press-relations.js');
const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');

const loaded={exports:require('../native/engine/worker.cjs')};
const root=fs.mkdtempSync(path.join(process.env.CD_PRESS_TEST_ROOT||require('node:os').tmpdir(),'cd-native-press-'));let b,n=0;
const good=(command,payload={})=>{const r=b.handle({id:++n,command,payload});assert.equal(r.ok,true,command+': '+r.error);return r.model;};
const bad=(command,payload={})=>{const r=b.handle({id:++n,command,payload});assert.equal(r.ok,false,command+' doit être refusé');return r;};
const sign=doc=>signerExport(doc,b.vm);
try{
 b=loaded.exports.createBridge({dataDir:root,seed:398,now:1700000000000});let m=good('new_career',{mode:'world-champ',club:29});
 assert.ok(m.clubLife?.press,'Le vrai worker doit publier la projection presse.');
 assert.equal(m.clubLife.press.conference.available,false);assert.deepEqual(m.clubLife.press.invitations,[]);
 let text=good('export').meta.exportText;const file=path.join(root,'PrototypeGodot','donnees.json'),bytes=fs.readFileSync(file);
 for(let i=0;i<4;i++)good('snapshot');assert.equal(good('export').meta.exportText,text);assert.deepEqual(fs.readFileSync(file),bytes);
 for(const command of ['press_conference','press_delegate','press_policy']){bad(command,{});assert.equal(good('export').meta.exportText,text,command+' retirée : aucun effet');}
 // Archive d'une ancienne conférence (échanges, mémoire des journalistes, relations de presse).
 const doc=JSON.parse(text);ajouterArchive(doc.state,{ids:['presse-0','presse-1','presse-2'],answerId:'r0'});
 doc.state.pressRelations=relations.interview(relations.create('club-'+doc.state.club),{season:doc.state.season,week:doc.state.round,topic:'form',tone:'honest'}).state;
 m=good('import',{text:sign(doc)});
 assert.equal(m.clubLife.press.history.length,3);assert.equal(m.clubLife.press.people.filter(j=>j.encounters===1).length,3);assert.equal(m.clubLife.press.conference.available,false,'Une archive ne rouvre aucune conférence');
 text=good('export').meta.exportText;
 good('shutdown');b=loaded.exports.createBridge({dataDir:root,now:1700000000000});assert.equal(good('export').meta.exportText,text,'Reprise exacte des namespaces presse.');
 good('import',{text});assert.equal(good('export').meta.exportText,text,'Import/export presse exact.');
 for(const alter of [s=>s.pressConference.version=999,s=>s.pressConference.history[0].week=35,s=>s.pressRelations.mediaTrust=-1,s=>s.pressRelations.history=[{}],
   s=>s.pressPeople.version=2,s=>s.pressPeople.contacts.unknown={score:0,encounters:1,memory:[]},s=>{const c=s.pressPeople.contacts;c[Object.keys(c)[0]].memory[0].answerId='r9';},s=>{const c=s.pressPeople.contacts;c[Object.keys(c)[0]].encounters=0;},s=>{const c=s.pressPeople.contacts;c[Object.keys(c)[0]].memory[0].secret='x';}]){
  const d=JSON.parse(text);alter(d.state);const r=bad('import',{text:sign(d)});assert.match(r.error,/presse|conférence|journaliste|relation/i);assert.equal(good('export').meta.exportText,text);}
 // Ancienne archive sans citations ni signature de journaliste : acceptée, sans fausse citation ni mémoire.
 const legacy=JSON.parse(text);delete legacy.state.pressPeople;for(const h of legacy.state.pressConference.history){delete h.journalist;delete h.questionText;delete h.answerText;h.answerId='r3';}
 m=good('import',{text:sign(legacy)});assert.ok(m.clubLife.press.people.every(j=>!j.encounters));assert.ok(m.clubLife.press.history.every(h=>h.question===null&&h.answer===null&&h.journalist===undefined));
 good('shutdown');b=loaded.exports.createBridge({dataDir:root,now:1700000000000});assert.equal(good('snapshot').clubLife.press.history.length,3);
 // Le budget de mémoire reste compact au pire cas (tous les journalistes, trois échanges chacun).
 const bank=require('../dist/press-question-bank.js');let full;
 for(const j of bank.journalists)for(let week=0;week<3;week++)full=relations.recordDialogue(full,j,{season:1,week,club:0,questionId:'avant_match-0-'+week,answerId:'r4'},1);
 assert.equal(Object.keys(full.contacts).length,bank.journalists.length);assert.ok(Buffer.byteLength(JSON.stringify(full))<1000*bank.journalists.length);
 console.log('Presse vrai worker en lecture seule : projection, commandes retirées refusées, archives import/export/reprise, états hostiles, anciens libellés, budget mémoire PASS. Profils : '+root);
}finally{b?.close();}
