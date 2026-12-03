'use strict';
const {ouvrir,creer}=require('./helpers/carriere-monde.cjs');
const {refuseSavePublication}=require('./helpers/save-publication-refusal.cjs');
const {inflate}=require('../native/engine/save-compression.cjs');
// Controlled incidents use the actual native rules; the worker receives valid saves.
const assert=require('node:assert/strict'),fs=require('node:fs'),os=require('node:os'),path=require('node:path');
const {test}=require('node:test'),{spawnSync}=require('node:child_process');
const root=fs.mkdtempSync(path.join(os.tmpdir(),'cd-godot-final-fixes-'));
const graine=827381;
const club=0;
function preparer(){
const jeu=ouvrir({seed:graine,hebdomadaire:true,rapide:true,testVm:true});
const h=jeu.bridge.vm;
try{
jeu.regler(jeu.call('new_career',{mode:'world-champ',club,detailedLeagues:[]}));
assert.equal(h.run('CDWorldCareer.leagueId(S)'),'elite','les témoins du banc et des prolongations jouent en Élite');
h.run('while(!nextMatch()&&S.phase!=="ended")finishRound();autoLineup();beginMatch()');
assert.equal(h.run('CDWorldEditions.forState(S).mode'),'world-champ');
assert.equal(h.run('S.aiRosterVersion'),2);
assert.ok(h.run('!!S.aiRoster.population'));
assert.ok(h.run('!!S.live?.worldContext'),'première rencontre de la carrière Monde');
const debut=h.run('JSON.stringify(S)');
const debutGraine=h.seed();
function reprendre(etat, seed){
 h.ctx.etatRejeu=etat;
 try{h.run('S=JSON.parse(etatRejeu)');}finally{delete h.ctx.etatRejeu;}
 h.setSeed(seed);
}

function capture(garderTexte=false, verifierSauvegarde=true){
 h.run('syncMatchPresentation(S.live);nativeAttributeStore.complete(S)');
 const model={live:JSON.parse(h.run('JSON.stringify(nativeModel().live)'))};
 const text=h.run('JSON.stringify(createSaveDocument())');
 const sauvegarde=verifierSauvegarde?lireSauvegarde(h,text,'({halftime:s.live.halftime,atBreak:Object.hasOwn(s.live,"atBreak"),horloge:Object.hasOwn(s.live,"horloge")})'):null;
 return {model,text:garderTexte?text:null,sauvegarde,horlogeRegie:h.run('nativeMatchDirect.etat().horloge')};
}
function advance(n){h.run(`S.live.paused=false;for(let i=0;i<${n};i++)advanceRugby(S.live);pauseMatch();`);}
function incident(slots){
 reprendre(debut,debutGraine);
 // Une sauvegarde de match Monde antérieure au pilotage conserve le remplacement immédiat.
 h.run('delete S.live.pilotage;delete S.live.pilotageVersion');
 for(const slot of slots)assert.equal(h.run(`giveMatchCard(S.live,S.live.userSide,S.live.sheets[S.live.userSide].on[${slot}],'red20')`),true);
}
incident([8]);advance(19);const before20=capture(true,false);advance(2);const after20=capture(true,false);
incident([5,6]);advance(21);const twoVacancies=capture(true,false);
for(let tentative=0;tentative<40;tentative++){
 reprendre(debut,debutGraine+tentative);
 h.run('continueMatch();while(!S.live.paused&&!S.live.finished)advanceRugby(S.live)');
 if(h.run('S.live.minute===41&&atHalftime(S.live)'))break;
}
const halftime=capture();h.run('continueMatch();for(let i=0;i<25;i++)advanceRugby(S.live)');const resumed=capture();
h.run('pauseMatch()');const tactical=capture();
console.log('Témoins Monde du direct : '+JSON.stringify({club,avantCarton:before20.model.live.minute,apresCarton:after20.model.live.minute,miTemps:halftime.model.live.minute,reprise:resumed.model.live.minute}));
// Rencontres et scores produits par la vraie saison Monde, dont le match à élimination rejoué sans modifier le score.
reprendre(debut,debutGraine);
h.run('S.live=null');
const offices=[];
const lieux=new Set(['elite:semi','accession:semi','accession:final','access:access']);
let extraStart,extraPause,extraSecond,finished;
while(h.run('S.phase!=="ended"')&&(lieux.size||!extraStart)){
 const duJour=JSON.parse(h.run('JSON.stringify(CDWorldCareer.fixtures(S))'));
 for(const f of duJour){
  const cle=f.competitionId+':'+f.phase;
  if(!lieux.delete(cle))continue;
  const m=JSON.parse(h.run('JSON.stringify(nativeModel())'));
  const clubs=m.leagues.flatMap(l=>l.rows),home=clubs.find(c=>c.id===f.homeId),away=clubs.find(c=>c.id===f.awayId);
  assert.ok(home&&away,cle+' : clubs projetés');
  // Entrées de présentation uniquement. Le calendrier et l’état sauvegardé ne sont pas altérés.
  m.next={...f,pair:[f.homeId,f.awayId],home,away,leagueId:f.competitionId,label:m.meta.roundLabel};
  offices.push(m);
 }
 if(!extraStart&&duJour.some(f=>f.competitionId==='elite'&&f.phase!=='league'&&[f.homeId,f.awayId].includes(club))){
  h.run('autoLineup();beginMatch()');
  assert.ok(h.run('!!S.live?.worldContext'),'coup d’envoi de phase finale Monde');
  const arret=h.run('JSON.stringify(S)'), seed=h.seed();
  for(let tentative=0;tentative<40;tentative++){
   reprendre(arret,seed+tentative);
   if(h.run('for(let i=0;i<120&&!S.live.finished&&!S.live.knockout;i++){if(S.live.paused)continueMatch();advanceRugby(S.live)};S.live.knockout?.period===1')){
    extraStart=capture();h.run('pauseMatch()');extraPause=capture();
    h.run('continueMatch();while(!S.live.finished&&S.live.knockout.period===1)advanceRugby(S.live)');extraSecond=capture();
    h.run('while(!S.live.finished){if(S.live.paused)continueMatch();advanceRugby(S.live)}');finished=capture(true,false);
    break;
   }
  }
  assert.ok(extraStart,'une égalité réelle déclenche une prolongation en phase finale Monde');
 }
 if(lieux.size||!extraStart)h.run('finishRound()');
}
assert.equal(lieux.size,0,'quatre lieux de phase finale de la saison Monde');
assert.ok(extraStart,'le club témoin atteint une phase finale avec prolongation');
return {before20,after20,twoVacancies,halftime,resumed,tactical,extraStart,extraPause,extraSecond,finished,offices};
}finally{jeu.fermer();}
}
function lireSauvegarde(vm,text,expression){
 vm.ctx.texteFixture=text;
 try{return JSON.parse(vm.run(`(s=>JSON.stringify(${expression}))(parseSaveDocument(texteFixture).state)`));}
 finally{delete vm.ctx.texteFixture;}
}
const {before20,after20,twoVacancies,halftime,resumed,tactical,extraStart,extraPause,extraSecond,finished,offices}=preparer();
console.log('Native fixture receipts: '+JSON.stringify({root,halftime:halftime.model.live.minute,resumed:resumed.model.live.minute,extraStart:extraStart.model.live.minute,extraSecond:extraSecond.model.live.minute}));
function worker(name,fn){
 const w=ouvrir({dataDir:path.join(root,name),seed:graine,hebdomadaire:true,matchHighlights:null,now:1700000000000});
 try{return fn({good:w.call,call:w.brut,w});}finally{w.bridge.close();}
}
function unchangedRefusal(api,payload){const before=api.good('export').meta.exportText,file=path.join(api.good('snapshot').meta.dataDir,'donnees.json'),bytes=fs.readFileSync(file);const r=api.call('substitute',payload);assert.equal(r.ok,false,'must refuse '+JSON.stringify(payload));assert.ok(r.error);assert.ok(api.good('export').meta.exportText===before,'export inchangé après refus');assert.ok(fs.readFileSync(file).equals(bytes),'profil inchangé octet pour octet après refus');assert.equal(api.good('snapshot').meta.saveError,false);}

test('Clearing two compatible selection slots removes both players and preserves all other assignments/export',()=>worker('clear',({good,w})=>{
 const first=creer(w,club),original=[...first.lineup,...first.reserves];
 good('set_lineup',{slot:16,playerId:null});const m=good('set_lineup',{slot:0,playerId:null}),expected=original.slice();expected[16]=null;expected[0]=null;
 assert.deepEqual([...m.lineup,...m.reserves],expected);assert.equal(m.squad.find(p=>p.id===original[0]).status,'Hors groupe');
 const exporte=JSON.parse(good('export').meta.exportText);
 const {state}=exporte.exportVersion===4?JSON.parse(inflate(exporte.data,96*1024*1024)):exporte;
 assert.deepEqual([...state.lineup,...state.reserves],expected);
}));
test('A real eligible player still swaps into the previous compatible slot',()=>worker('swap',({good,w})=>{
 const m=creer(w,club),a=m.lineup[0],b=m.reserves[1];const result=good('set_lineup',{slot:0,playerId:b});assert.equal(result.lineup[0],b);assert.equal(result.reserves[1],a);
}));
test('Every substitution option carries its exact slot and native position, including vacancies',()=>{
 assert.deepEqual(after20.model.live.substitutions.map(s=>s.slot),Array.from({length:15},(_,i)=>i));
 assert.equal(after20.model.live.substitutions[8].label,'Demi de mêlée');assert.equal(after20.model.live.lineup[8],null);assert.ok(after20.model.live.substitutions[8].inIds.length);
});
test('Vacant changes revalidate delay, slot bounds, identity, running/finished states and roll back refusals',()=>worker('refusals',api=>{
 const incoming=after20.model.live.substitutions[8].inIds[0];api.good('import',{text:before20.text});assert.equal(api.good('snapshot').live.substitutions[8].inIds.length,0);unchangedRefusal(api,{slot:8,outId:null,inId:incoming});
 api.good('import',{text:after20.text});
 for(const payload of [{outId:null,inId:incoming},{inId:incoming},...[-1,15,1.5,'8',null].map(slot=>({slot,inId:incoming})),{slot:8,outId:'stale',inId:incoming},{slot:8,inId:'absent'}])unchangedRefusal(api,payload);
 api.good('pause',{paused:false});unchangedRefusal(api,{slot:8,inId:incoming});api.good('import',{text:finished.text});unchangedRefusal(api,{slot:8,inId:incoming});
}));
test('Post-red20 change targets the chosen vacancy; old non-null outId payload remains usable',()=>worker('changes',api=>{
 let m=api.good('import',{text:after20.text});const incoming=m.live.substitutions[8].inIds[0];m=api.good('substitute',{slot:8,outId:null,inId:incoming});assert.equal(m.live.lineup[8].id,incoming);
 unchangedRefusal(api,{slot:8,outId:null,inId:incoming}); // Vacancy became occupied since the displayed decision.
 m=api.good('import',{text:twoVacancies.text});const replacement=m.live.substitutions[6].inIds[0];assert.ok(replacement);assert.ok(m.live.substitutions[5].inIds.includes(replacement));
 m=api.good('substitute',{slot:6,inId:replacement});assert.equal(m.live.lineup[5],null);assert.equal(m.live.lineup[6].id,replacement);
 const other=m.live.substitutions.find(s=>s.outId&&s.inIds.length);assert.ok(other);m=api.good('substitute',{outId:other.outId,inId:other.inIds[0]});assert.equal(m.live.lineup[other.slot].id,other.inIds[0]);
 const exported=api.good('export').meta.exportText;assert.equal(api.good('import',{text:exported}).live.lineup[6].id,replacement);
}));
test('Disk refusal of a legal vacant change restores the match before retry',()=>worker('disk',api=>{
 const m=api.good('import',{text:after20.text}),before=api.good('export').meta.exportText,file=path.join(m.meta.dataDir,'donnees.json'),bytes=fs.readFileSync(file);
 const p={slot:8,inId:m.live.substitutions[8].inIds[0]},r=refuseSavePublication(file,()=>api.call('substitute',p));assert.equal(r.ok,false);assert.match(r.error,/sauvegarde/);assert.ok(api.good('export').meta.exportText===before,'export inchangé après refus disque');assert.ok(fs.readFileSync(file).equals(bytes),'profil inchangé octet pour octet après refus disque');assert.equal(api.good('substitute',p).live.lineup[8].id,p.inId);
}));
test('Projection distinguishes real halftime from historical marker, tactical pause and real extra-time transitions',()=>{
 assert.equal(halftime.model.live.minute,41);assert.equal(resumed.model.live.minute,66);
 for(const [name,fixture,atBreak,horloge] of [['halftime',halftime,true,'40+1′'],['resumed',resumed,false,'65′'],['tactical',tactical,false,'65′'],['extra start',extraStart,false,'80′'],['extra pause',extraPause,false,'80′'],['extra second',extraSecond,false,'90′']]){
  assert.equal(fixture.model.live.halftime,true,name+' preserves historical marker');assert.equal(fixture.model.live.atBreak,atBreak,name+' actual break');
  assert.deepEqual(fixture.sauvegarde,{halftime:true,atBreak:false,horloge:false},'projection is not written into saves');
  assert.equal(fixture.model.live.direct,undefined,'projection de repli sans temps forts');
  assert.equal(fixture.model.live.horloge,horloge,name+' horloge du match');
  assert.equal(fixture.model.live.horloge,fixture.horlogeRegie,name+' même horloge côté régie');
 }
 assert.ok(extraStart.model.live.events.some(e=>e.type==='break'&&e.text.includes('Prolongation')));assert.ok(extraSecond.model.live.events.some(e=>e.type==='break'&&e.text.includes('Changement de camp')));
});
// Appel direct en CI pour la recette complète. Un require exécute les contrôles Node autonomes.
if(require.main===module)test('Actual Godot bench, clock and venue views consume native fixture projections',()=>{
 const executable=process.env.CD_GODOT_EXECUTABLE||process.env.CD_GODOT_EXE;
 assert.ok(executable,'CD_GODOT_EXECUTABLE ou CD_GODOT_EXE requis');
 const fixtureFile=path.join(root,'fixtures.json');
 const ecrire=({text},nom)=>{const file=path.join(root,nom+'.json');fs.writeFileSync(file,text);return file;};
 fs.writeFileSync(fixtureFile,JSON.stringify({offices,before20:ecrire(before20,'before20'),after20:ecrire(after20,'after20'),twoVacancies:ecrire(twoVacancies,'twoVacancies'),halftime:halftime.model.live,resumed:resumed.model.live,tactical:tactical.model.live,extraStart:extraStart.model.live,extraPause:extraPause.model.live,extraSecond:extraSecond.model.live,finished:finished.model.live}));
 const result=spawnSync(executable,[...(process.env.CD_GODOT_FINAL_RENDER==='1'?[]:['--headless']),'--audio-driver','Dummy','--max-fps','120','--path','native/godot','--script',path.resolve(__dirname,'godot-career-final-fixes.gd')],{cwd:path.resolve(__dirname,'..'),env:{...process.env,CD_NODE_EXECUTABLE:process.execPath,CD_GODOT_SELF_TEST:'0',CD_GODOT_DATA_DIR:path.join(root,'ui'),CD_GODOT_FIXTURES:fixtureFile,CD_GODOT_SEED:String(graine),CD_MATCH_TEMPS_FORTS:'0'},windowsHide:true,encoding:'utf8',timeout:60000});
 const output=(result.stdout||'')+(result.stderr||'');console.log(output.trim());fs.writeFileSync(path.join(root,'godot.log'),output);assert.equal(result.status,0,result.error?.message||output);assert.doesNotMatch(output,/SCRIPT ERROR|Parse Error|ERROR:/);
});
