'use strict';
const {settleClubMeetings}=require('./helpers/club-meetings.cjs');
const {test}=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),os=require('node:os'),path=require('node:path');
const {createBridge}=require('../native/engine/worker.cjs');
const {signerExport}=require('./helpers/signature-export.cjs');
const {advanceToNextMatch}=require('./helpers/monde-matchs.cjs');
// Option de carrière « En fourchette » (25/11/2026) : les autres clubs ne montrent aucune qualité exacte ; en « Précises »
// (défaut) ils sont exacts, test ci-dessous.
test('canonical worker (mode fourchette): exact internals, pure reads, paid targeted reports, weekly completion, deep replay and failures',t=>{
 const dataDir=fs.mkdtempSync(path.join(os.tmpdir(),'oval-knowledge-worker-')),options={dataDir,seed:12345,now:1794178800000,testVm:true};let bridge=createBridge(options),id=0;
 t.after(()=>{bridge.close();fs.rmSync(dataDir,{recursive:true,force:true});});
 const request=(command,payload={})=>bridge.handle({id:++id,command,payload}),good=(command,payload)=>{const r=request(command,payload);assert.equal(r.ok,true,r.error);return r.model;};
 const file=path.join(dataDir,'PrototypeGodot','donnees.json'),bytes=()=>fs.readFileSync(file),state=()=>JSON.parse(JSON.parse(bytes()).store['bdt-v1']);
 const find=(m,pid)=>{let result=null;function visit(x){if(!x||typeof x!=='object')return;if(x.id===pid&&x.knowledge)result=x;for(const y of Object.values(x))if(y&&typeof y==='object')visit(y);}visit(m);return result;};
 let model=settleClubMeetings(good('new_career',{club:4,mode:'world-champ',qualites:'fourchette'}),good),raw=state();assert.equal(raw.playerKnowledge,undefined);assert.equal(model.squad[0].potential,null);assert.equal(model.squad[0].potentialRange.max-model.squad[0].potentialRange.min,4);
 // Keep the two-week observation contract with the club's actual level-69 recruiter.
 const scouts=raw.staffCareer.people.flat().filter(p=>p.clubId===4&&p.role==='scout');assert.ok(scouts.length&&scouts.every(p=>p.level<70));
 const foreign=raw.clubs[29].players[0],target=foreign.id;assert.ok(Number.isFinite(foreign.rating));assert.ok(Number.isFinite(foreign.dev.potential));
 const source=model.market[0];assert.equal(source.rating,null);assert.equal(source.ratingRange,null);assert.equal(source.potential,null);assert.equal(source.potentialRange,null);assert.equal(source.niveauCalcule,undefined);
 // Jamais observé (Léo, 01/01/2027) : ses 36 attributs sont là, en fourchettes de 11 points ; Niveau et notes restent inconnus.
 assert.equal(source.knowledge.stage,'unobserved');assert.equal(Object.keys(source.attributesV2).length,36);assert.equal(Object.keys(source.attributesV2Range).length,36);
 for(const [cle,r] of Object.entries(source.attributesV2Range)){assert.equal(r.max-r.min,10,cle);assert.equal(source.attributesV2[cle],(r.min+r.max)/2,cle);}assert.deepEqual(source.positionRatings,{});
 const unchanged=bytes();good('snapshot');good('export');assert.deepEqual(bytes(),unchanged);assert.equal(JSON.parse(good('export').meta.exportText).state.clubs[29].players[0].dev.potential,foreign.dev.potential);
 model=advanceToNextMatch(model,good);// Monde : la première semaine de rencontre du club, après la préparation.
 const context={season:model.meta.season,week:model.meta.week,club:4};const beforeBad=bytes();assert.equal(request('observe_player',{playerId:target,confirmed:false,context}).ok,false);assert.deepEqual(bytes(),beforeBad);
 const cash=model.finance.cash;model=good('observe_player',{playerId:target,confirmed:true,context});assert.equal(model.finance.cash,cash-5000);assert.equal(state().playerKnowledge.jobs[0].remaining,2);assert.equal(state().playerKnowledge.records.length,0);
 const rejected=bytes();assert.equal(request('observe_player',{playerId:target,confirmed:true,context}).ok,false);assert.deepEqual(bytes(),rejected);
 function week(){if(model.next){model=good('auto_lineup');model=good('begin_match');model=good('delegate');assert.equal(model.live.finished,true);}model=settleClubMeetings(good('finish_round'),good);return model;}
 week();assert.equal(state().playerKnowledge.jobs[0].remaining,1);assert.ok(state().playerKnowledge.records.flat().some(r=>r[0]!==target),'real played opponent observed');assert.equal(state().playerKnowledge.records.flat().some(r=>r[0]===target),false);
 week();let record=state().playerKnowledge.records.flat().find(r=>r[0]===target);assert.ok(record);assert.equal(record[1],'observed');assert.equal(record[8]-record[7],8);assert.equal(record[10]-record[9],10);const first=find(model,target);assert.ok(first);assert.equal(first.rating,null);assert.equal(first.ratingRange.max-first.ratingRange.min,8);fs.mkdirSync('/tmp/oval-knowledge-models',{recursive:true});fs.writeFileSync('/tmp/oval-knowledge-models/first.json',JSON.stringify(model));
 const reportsBefore=state().playerKnowledge.records;const snap=bytes();good('snapshot');good('export');assert.deepEqual(bytes(),snap);assert.deepEqual(state().playerKnowledge.records,reportsBefore);
 // A second paid, distinct report deepens the same player, under contract.
 model=good('observe_player',{playerId:target,confirmed:true,context:{season:model.meta.season,week:model.meta.week,club:4}});week();week();record=state().playerKnowledge.records.flat().find(r=>r[0]===target);assert.equal(record[1],'deep');assert.equal(record[8]-record[7],4);assert.equal(record[10]-record[9],4);const deep=find(model,target);assert.equal(deep.rating,null);assert.equal(deep.ratingRange.max-deep.ratingRange.min,4);fs.writeFileSync('/tmp/oval-knowledge-models/deep.json',JSON.stringify(model));
 const replay=bytes();bridge.close();bridge=createBridge(options);model=good('snapshot');assert.deepEqual(bytes(),replay);assert.deepEqual(state().playerKnowledge.records.flat().find(r=>r[0]===target),record);
 // Corrupted manifest is refused before checkpoint creation or persistent RNG.
 const document=JSON.parse(good('export').meta.exportText);document.state.playerKnowledge.records[0][0][8]++;signerExport(document,bridge.vm);const pristine=bytes();const refused=request('import',{text:JSON.stringify(document)});assert.equal(refused.ok,false);assert.match(refused.error,/Connaissance des joueurs/);assert.deepEqual(bytes(),pristine);
 const rename=fs.renameSync,stable=bytes(),money=model.finance.cash;
 fs.renameSync=function(from,to){if(to===file&&String(from).includes('donnees.tmp-'))throw Error('test disk full');return rename.apply(this,arguments);};
 let denied;try{denied=request('observe_player',{playerId:state().clubs[28].players[0].id,confirmed:true,context:{season:model.meta.season,week:model.meta.week,club:4}});}finally{fs.renameSync=rename;}
 assert.equal(denied.ok,false);assert.match(denied.error,/Écriture de sauvegarde impossible/);assert.deepEqual(bytes(),stable);assert.equal(denied.model.finance.cash,money);
 console.log('weekly target completed twice; source',target,'profile',dataDir);
});
test('canonical worker (mode Précises, défaut): qualités des autres clubs exactes, Niveau et potentiel cachés, aucun chiffre de Niveau dans le rapport',t=>{
 const dataDir=fs.mkdtempSync(path.join(os.tmpdir(),'oval-knowledge-precise-')),bridge=createBridge({dataDir,seed:12345,now:1794178800000});let id=0;
 t.after(()=>{bridge.close();fs.rmSync(dataDir,{recursive:true,force:true});});
 const good=(command,payload={})=>{const r=bridge.handle({id:++id,command,payload});assert.equal(r.ok,true,r.error);return r.model;};
 let model=settleClubMeetings(good('new_career',{club:4,mode:'world-champ'}),good);
 // Jamais observé, un joueur d'un autre club reste incertain (vedettes-petits-clubs.cjs) : la piste est d'abord observée.
 const piste=model.market[0].id;model=advanceToNextMatch(model,good);
 model=good('observe_player',{playerId:piste,confirmed:true,context:{season:model.meta.season,week:model.meta.week,club:4}});
 for(let i=0;i<3&&model.market.find(p=>p.id===piste)?.knowledge.stage==='unobserved';i++){
  if(model.next){model=good('auto_lineup');model=good('begin_match');model=good('delegate');}model=settleClubMeetings(good('finish_round'),good);}
 const raw=JSON.parse(JSON.parse(fs.readFileSync(path.join(dataDir,'PrototypeGodot','donnees.json'))).store['bdt-v1']);assert.equal(raw.qualitesJoueurs,undefined);
 const source=model.market.find(p=>p.id===piste);assert.ok(source,'une piste de recrutement');

 assert.equal(source.knowledge.owned,false);assert.equal(source.knowledge.exact,true);assert.equal(source.knowledge.qualitesLargeur,undefined);
 assert.equal(source.rating,null,'Niveau caché');const vrai=raw.clubs.flatMap(c=>c.players).find(p=>p.id===source.id);if(vrai){assert.deepEqual(source.attributesV2,vrai.attributesV2);}assert.equal(Object.keys(source.attributesV2).length,36);assert.equal(source.attributesV2Range,undefined);
 assert.ok(Object.keys(source.positionRatings).length>0);assert.ok(source.niveauCalcule&&Number.isInteger(source.niveauCalcule.niveau));
 assert.equal(source.potential,null,'le potentiel reste une estimation du staff');
 assert.ok(!JSON.stringify(source.assessment||{}).match(/Niveau : d|Potentiel : d/));
});
