'use strict';
const {graine}=require('./helpers/graines.cjs');
const {settleClubMeetings}=require('./helpers/club-meetings.cjs');
const {playNextMatch}=require('./helpers/monde-matchs.cjs');
const {refuseSavePublication}=require('./helpers/save-publication-refusal.cjs');
const {signerExport}=require('./helpers/signature-export.cjs');
const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path'),{createBridge}=require('../native/engine/worker.cjs');
const root=fs.mkdtempSync(path.join(process.env.TEMP||require('node:os').tmpdir(),'cd-press-followups06-'));let b,seq=0;
const open=()=>b=createBridge({dataDir:root,seed:graine(10606),now:1700000000000,testVm:true});
const call=(command,payload={})=>b.handle({id:++seq,command,payload});
const good=(command,payload={})=>{const r=call(command,payload);assert.equal(r.ok,true,command+': '+r.error);return r.model;};
// Empreinte comme le jeu, export réduit compris (état reconstruit dans la VM du pont) : tests/helpers/signature-export.cjs.
const signed=doc=>signerExport(doc,b.vm);
try{
 open();let m=good('new_career',{mode:'world-champ',club:0});
 m=settleClubMeetings(m,good);const initial=JSON.parse(good('export').meta.exportText),candidate=initial.state.market[0],cash=m.club.cash;
 // Pin this explicit available-player fixture as the normal watch list would,
 // so a weekly market refresh cannot remove every match for this mission.
 const pinned=initial.state.economy.freeAgents.find(p=>p.id===candidate.id);
 if(pinned)assert.deepEqual(pinned,candidate,'V2 market and free-agent entries remain canonical');
 else initial.state.economy.freeAgents.push({...candidate,contractEnd:null});
 good('import',{text:signed(initial)});
 m=good('scout_mission',{family:candidate.fam,maxAge:40,budget:10000000,maxWage:100000,confirmed:true});
 assert.equal(m.club.cash,cash-5000,'Coût natif inchangé');assert.equal(m.decisions.recruitment.missions[0].remaining,2);
 for(let i=0;i<2;i++)m=playNextMatch(good('snapshot'),good,{settle:i<1});
 assert.ok(m.decisions.recruitment.reports.length>0,'Vrais rapports après deux journées de travail natives : '+JSON.stringify({missions:m.decisions.recruitment.missions,messages:m.messages.slice(0,3)}));
 assert.ok(m.decisions.recruitment.reports.every(r=>r.assessment&&r.assessment.observed.length&&r.assessment.source.includes('Saison')));
 const doc=JSON.parse(good('export').meta.exportText),q=m.clubLife.press.conference.questions.find(q=>!['avant_match','phase_finale','victoire','defaite','derby'].includes(q.theme)&&!/^(Pour |Après le )/.test(q.question));
 // Explicit archive fixture to test native persistence, never a real-world quotation.
 const history=doc.state.pressConference?.history||[];
 // Jamais la semaine du dernier bilan : ses journalistes doivent rester ceux des questions vraiment posées (press.cjs, validateExchanges).
 const bilan=doc.state.pressConference?.lastOutcome?.context;
 const archiveWeek=Array.from({length:doc.state.round},(_,week)=>week).reverse().filter(week=>!(bilan?.season===doc.state.season&&bilan.week===week&&bilan.club===doc.state.club)).find(week=>history.filter(h=>h.season===doc.state.season&&h.week===week&&h.club===doc.state.club).length<4);assert.notEqual(archiveWeek,undefined,'Une conférence passée peut recevoir cet échange sans dépasser quatre questions');
 const source=require('../dist/press-question-bank.js').questions.find(source=>source.theme===q.theme&&source.id.slice(0,source.id.lastIndexOf('-'))===q.id.slice(0,q.id.lastIndexOf('-'))&&source.id!==q.id&&!history.some(h=>h.id===source.id&&h.season===doc.state.season&&h.week===archiveWeek&&h.club===doc.state.club));assert.ok(source);
 const quotation='Nous avançons ensemble à Béziers, sans promettre le résultat.';
 // Keep the real conferences backing journalist memory; add a separate,
 // coherent archive entry rather than overwriting an existing exchange.
 history.push({id:source.id,season:doc.state.season,week:archiveWeek,club:doc.state.club,answerId:'r4',questionText:'Quelle méthode pour ce groupe ?',answerText:quotation,journalist:{id:q.journalist.id,name:q.journalist.name,outlet:q.journalist.outlet}});
 history.sort((a,b)=>a.season-b.season||a.week-b.week);
 doc.state.pressConference={...doc.state.pressConference,version:1,history};
 m=good('import',{text:signed(doc)});const follow=m.clubLife.press.conference.questions.find(q=>q.followUp?.quote===quotation);assert.ok(follow);
 const before=good('export').meta.exportText,disk=path.join(m.meta.dataDir,'donnees.json'),bytes=fs.readFileSync(disk);
 fs.writeFileSync(path.join(root,'avant-conference.json'),before);
 for(let i=0;i<3;i++)good('snapshot');assert.equal(good('export').meta.exportText,before);assert.deepEqual(fs.readFileSync(disk),bytes);
 const payload={context:m.clubLife.press.context,answers:m.clubLife.press.conference.questions.map(q=>({questionId:q.id,answerId:'r4'}))};
 const refused=refuseSavePublication(disk,()=>call('press_conference',payload));
 assert.equal(refused.ok,false);
 assert.equal(good('export').meta.exportText,before);assert.deepEqual(fs.readFileSync(disk),bytes,'Refus disque atomique');
 m=good('press_conference',payload);assert.equal(m.clubLife.press.history.find(h=>h.id===follow.id&&h.week===payload.context.week).question,follow.question);
 const text=good('export').meta.exportText,expected=m.clubLife.press.history,reports=m.decisions.recruitment.reports;
 fs.writeFileSync(path.join(root,'apres-conference.json'),text);
 assert.deepEqual(good('import',{text}).clubLife.press.history,expected);good('shutdown');open();m=good('snapshot');
 assert.deepEqual(m.clubLife.press.history,expected);assert.deepEqual(m.decisions.recruitment.reports,reports);assert.equal(good('export').meta.exportText,text);
 // Une sauvegarde Monde pèse bien plus que l'ancienne France 30 : le quota de copies de sécurité (256 Mio) est atteint ; on supprime explicitement les copies, comme le fait un joueur, avant l'import de l'ancienne archive et la nouvelle carrière.
 for(const e of good('snapshot').meta.profileSafety.entries)good('remove_checkpoint',{id:e.id,confirmed:true});
 const legacy=JSON.parse(text);for(const h of legacy.state.pressConference.history){delete h.questionText;delete h.answerText;}m=good('import',{text:signed(legacy)});assert.ok(m.clubLife.press.history.every(h=>h.question===null&&h.answer===null));
 m=good('new_career',{mode:'world-champ',club:0});assert.equal(m.clubLife.press.history.length,0);assert.ok(m.clubLife.press.conference.questions.every(q=>!q.followUp));assert.equal(m.decisions.recruitment.reports.length,0);
 console.log('Presse/recrutement06 vrai worker PASS : mission5000/deux journées, lecture pure, relance exacte Unicode, refus disque/rollback, export/import/reprise, anciennes archives et nouvelle carrière. Profil : '+root);
}finally{b?.close();}
