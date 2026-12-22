'use strict';
process.env.CD_MATCH_3D = '1'; // Cette suite couvre aussi le match 3D, coupé dans le jeu (native/godot/match_3d.gd).
const {ouvrir}=require('./helpers/carriere-monde.cjs');
// Controlled incidents use the actual native rules; the worker receives valid saves.
const assert=require('node:assert/strict'),fs=require('node:fs'),os=require('node:os'),path=require('node:path');
const {test}=require('node:test'),{spawnSync}=require('node:child_process');
const graine=827381;
const club=0;
function avecCarriere(exercer){
const jeu=ouvrir({seed:graine,hebdomadaire:true,rapide:true,testVm:true,matchHighlights:null});
const h=jeu.bridge.vm;
try{
// Rejouer la politique historique dès l’initialisation, avant tout recrutement ou vivier v2.
h.run(`const fixtureBaseAiSetup=aiRosterSetup;
aiRosterSetup=function(){const result=fixtureBaseAiSetup();if(S?.aiRoster){S.aiRosterVersion=1;S.aiRoster.version=1;delete S.aiRoster.population;}return result;};
const fixtureModernAcademy=CDNativeAcademyGroups.start;
CDNativeAcademyGroups.start=function(s){if(s.aiRosterVersion!==1)fixtureModernAcademy(s);};`);
try{jeu.regler(jeu.call('new_career',{mode:'world-champ',club,detailedLeagues:[]}));}
finally{h.run('aiRosterSetup=fixtureBaseAiSetup;CDNativeAcademyGroups.start=fixtureModernAcademy');}
return exercer(h);
}finally{jeu.fermer();}
}

// Moins d'actes de marque (3, 5 ou 7 points, pour l'un ou l'autre camp) qui ramènent l'écart à zéro.
function actesPourEgaliser(ecart){
 const vus=new Set([ecart]);
 for(let file=[[ecart,[]]];file.length;){
  const [reste,actes]=file.shift();
  if(reste===0)return actes;
  for(const points of [7,5,3])for(const side of [reste<0?0:1,reste<0?1:0]){
   const suite=reste+(side===0?points:-points);
   if(Math.abs(suite)>Math.abs(ecart)+7||vus.has(suite))continue;
   vus.add(suite);file.push([suite,[...actes,{side,points}]]);
  }
 }
 throw Error('écart impossible à combler : '+ecart);
}
// Amène la rencontre en cours à une vraie fin de temps réglementaire à égalité, sans dépendre des tirages du monde :
// le temps réglementaire est joué normalement jusqu'à sa dernière minute, puis l'écart est comblé par les actes de
// marque du moteur (pénalité, essai transformé ou non : score, statistiques et journal restent cohérents), enfin
// l'arbitre siffle la fin de la période. La prolongation est alors ouverte par le moteur lui-même, et jouée sans
// intervention. Rend vrai si la première prolongation est ouverte.
function egaliteAuTempsReglementaire(h){
 h.run('while(!S.live.finished&&!S.live.knockout&&!(S.live.flow.period===2&&S.live.minute>=S.live.flow.fullEnd-1)){if(S.live.paused)continueMatch();advanceRugby(S.live)}');
 assert.equal(h.run('!S.live.finished&&!S.live.knockout'),true,'dernière minute du temps réglementaire atteinte');
 // Un avantage en cours tombe ici comme il tomberait au coup de sifflet (endFlowPeriod).
 h.run('S.live.flow.advantage=null');
 const avant=h.run('S.live.score.join("-")'),actes=actesPourEgaliser(h.run('S.live.score[0]-S.live.score[1]'));
 console.log('Égalité du temps réglementaire : '+JSON.stringify({minute:h.run('S.live.minute'),score:avant,actes}));
 for(const {side,points} of actes){
  const marque=h.run(`(()=>{
   const l=S.live,avant=l.score[${side}],hasard=Math.random,poteaux=wantsPosts,consigne=l.penaltyPolicies[${side}];
   // Tirages figés le temps de l'acte : 0 réussit le tir au but, 0,999 le manque. La graine de la carrière ne bouge pas.
   Math.random=()=>${points===5?0.999:0};
   try{
    if(${points}===3){
     ballPossession(l,${side},${side===0?78:22});
     l.penaltyPolicies[${side}]='points';wantsPosts=()=>true;
     executePenaltyChoice(l,${side});
    }else{
     ballPossession(l,${side},${side===0?90:10});
     scoreTry(l,${side},'open');
    }
   }finally{Math.random=hasard;wantsPosts=poteaux;l.penaltyPolicies[${side}]=consigne;}
   return l.score[${side}]-avant;
  })()`);
  assert.equal(marque,points,'acte de marque du moteur appliqué');
  assert.equal(h.run('!S.live.finished&&!S.live.knockout'),true,'le temps réglementaire court encore après l’acte de marque');
 }
 assert.equal(h.run('S.live.score[0]===S.live.score[1]'),true,'égalité avant le coup de sifflet');
 return h.run('S.live.minute=S.live.flow.fullEnd;endFlowPeriod(S.live);S.live.knockout?.period===1');
}

// partie : 'direct' s'arrête avant la saison ; 'prolongation' ne cherche pas la mi-temps. Les suites moteur se partagent
// ainsi les témoins (limite de 180 s par suite).
function preparer({bancSeul=false,partie='tout'}={}){
const depart=performance.now();
return avecCarriere(h=>{
assert.equal(h.run('CDWorldCareer.leagueId(S)'),'elite','les témoins du banc et des prolongations jouent en Élite');
h.run('while(!nextMatch()&&S.phase!=="ended")finishRound();autoLineup();beginMatch()');
assert.equal(h.run('CDWorldEditions.forState(S).mode'),'world-champ');
assert.equal(h.run('S.aiRosterVersion'),1);
assert.equal(h.run('S.aiRoster.population'),undefined);
assert.ok(h.run('!!S.live?.worldContext'),'première rencontre de la carrière Monde');
const debut=h.run('JSON.stringify(S)');
const debutGraine=h.seed();
function reprendre(etat, seed){
 h.ctx.etatRejeu=etat;
 try{h.run('S=JSON.parse(etatRejeu)');}finally{delete h.ctx.etatRejeu;}
 h.setSeed(seed);
}

function capture(garderTexte=false, verifierSauvegarde=true){
 h.run('syncMatchPresentation(S.live);nativeAttributeStore.complete(S);validateCareer(S)');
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
assert.ok(before20.model.live.reserves.some(player=>typeof player?.id==='string'),'des entrants projetés permettent de vérifier le banc avant 20 minutes');
assert.deepEqual(before20.model.live.substitutions[8].inIds,[],'aucun entrant autorisé avant 20 minutes');
assert.equal(h.run('continueMatch();S.live.paused'),false,'la reprise quitte effectivement la pause');
incident([5,6]);advance(21);const twoVacancies=capture(true,false);
const banc={before20,after20,twoVacancies};
if(bancSeul){
 console.log(`Préparation des témoins Monde du banc : ${((performance.now()-depart)/1000).toFixed(3)} s`);
 return banc;
}
let halftime,resumed,tactical;
if(partie!=='prolongation'){
for(let tentative=0;tentative<40;tentative++){
 reprendre(debut,debutGraine+tentative);
 h.run('continueMatch();while(!S.live.paused&&!S.live.finished)advanceRugby(S.live)');
 if(h.run('S.live.minute===41&&atHalftime(S.live)'))break;
}
halftime=capture();h.run('continueMatch();for(let i=0;i<25;i++)advanceRugby(S.live)');resumed=capture();
h.run('pauseMatch()');tactical=capture();
console.log('Témoins Monde du direct : '+JSON.stringify({club,avantCarton:before20.model.live.minute,apresCarton:after20.model.live.minute,miTemps:halftime.model.live.minute,reprise:resumed.model.live.minute}));
}
if(partie==='direct'){
 console.log(`Préparation des témoins Monde du direct, sans la saison : ${((performance.now()-depart)/1000).toFixed(3)} s`);
 return {...banc,halftime,resumed,tactical};
}
// Match à élimination produit par la vraie saison Monde ; l'égalité vient de points marqués par les actes du moteur.
reprendre(debut,debutGraine);
h.run('S.live=null');
let extraStart,extraPause,extraSecond,finished;
while(h.run('S.phase!=="ended"')&&!extraStart){
 const duJour=JSON.parse(h.run('JSON.stringify(CDWorldCareer.fixtures(S))'));
 if(duJour.some(f=>f.competitionId==='elite'&&f.phase!=='league'&&[f.homeId,f.awayId].includes(club))){
  h.run('autoLineup();beginMatch()');
  assert.ok(h.run('!!S.live?.worldContext'),'coup d’envoi de phase finale Monde');
  if(egaliteAuTempsReglementaire(h)){
   extraStart=capture();h.run('pauseMatch()');extraPause=capture();
   h.run('continueMatch();while(!S.live.finished&&S.live.knockout.period===1)advanceRugby(S.live)');extraSecond=capture();
   h.run('while(!S.live.finished){if(S.live.paused)continueMatch();advanceRugby(S.live)}');finished=capture(true,false);
   console.log('Issue de la prolongation : '+h.run('JSON.stringify({score:S.live.score,vainqueur:S.live.winner,decision:S.live.decision?.method,minute:S.live.minute})'));
  }
  assert.ok(extraStart,'une égalité réelle déclenche une prolongation en phase finale Monde');
 }
 if(!extraStart)h.run('finishRound()');
}
assert.ok(extraStart,'le club témoin atteint une phase finale avec prolongation');
console.log(`Préparation des témoins Monde du direct : ${((performance.now()-depart)/1000).toFixed(3)} s`);
return {...banc,halftime,resumed,tactical,extraStart,extraPause,extraSecond,finished};
});
}

function preparerBureaux(){
const depart=performance.now();
return avecCarriere(h=>{
assert.equal(h.run('CDWorldEditions.forState(S).mode'),'world-champ');
const offices=[];
const lieux=new Set(['elite:semi','accession:semi','accession:final','access:access']);
const datesFinalesEpcr={champions:'2027-05-22',challenge:'2027-05-21'};
const stadeNomme='Stade des Deux Fleuves · Lyon';
let stadeNeutreTrouve=false;
while(h.run('S.phase!=="ended"')&&(lieux.size||!stadeNeutreTrouve)){
 const duJour=JSON.parse(h.run('JSON.stringify(CDWorldCareer.fixtures(S))'));
 for(const f of duJour){
  const cle=f.competitionId+':'+f.phase;
  if(!stadeNeutreTrouve&&f.phase==='final'&&f.neutral&&datesFinalesEpcr[f.competitionId]===f.date){
   // Observer la finale depuis l'un des deux clubs, sans modifier la carrière qui poursuit la saison.
   const modele=JSON.parse(h.run(`(()=>{
    const carriere=S;
    try{
     S=JSON.parse(JSON.stringify(carriere));
     S.club=${f.homeId};
     autoLineup();
     nativeAttributeStore.complete(S);
     return JSON.stringify(nativeModel());
    }finally{S=carriere;}
   })()`));
   const {next}=modele;
   assert.equal(modele.meta.edition,'world-champ');
   assert.equal(modele.club.id,f.homeId,'le Bureau projeté appartient à un finaliste');
   assert.deepEqual(next?.pair,[f.homeId,f.awayId],'la projection porte sur les deux finalistes');
   assert.deepEqual([next.competitionId,next.phase,next.date,next.neutral],[f.competitionId,'final',f.date,true]);
   assert.equal(next.venue,stadeNomme,'la projection Monde doit nommer le stade neutre publié');
   const sansNom={...next};
   delete sansNom.venue;
   offices.push(modele,{...modele,next:sansNom});
   stadeNeutreTrouve=true;
  }
  if(!lieux.delete(cle))continue;
  const m=JSON.parse(h.run('nativeAttributeStore.complete(S);JSON.stringify(nativeModel())'));
  const clubs=m.leagues.flatMap(l=>l.rows),home=clubs.find(c=>c.id===f.homeId),away=clubs.find(c=>c.id===f.awayId);
  assert.ok(home&&away,cle+' : clubs projetés');
  // Entrées de présentation uniquement. Le calendrier et l’état sauvegardé ne sont pas altérés.
  m.next={...f,pair:[f.homeId,f.awayId],home,away,leagueId:f.competitionId,label:m.meta.roundLabel};
  offices.push(m);
 }
 if(lieux.size||!stadeNeutreTrouve)h.run('finishRound()');
}
assert.equal(lieux.size,0,'quatre lieux de phase finale de la saison Monde');
assert.ok(stadeNeutreTrouve,'une finale Monde sur le stade neutre publié est rejouée avec et sans nom');
console.log(`Préparation des témoins Monde du Bureau : ${((performance.now()-depart)/1000).toFixed(3)} s`);
return offices;
});
}
function lireSauvegarde(vm,text,expression){
 vm.ctx.texteFixture=text;
 try{return JSON.parse(vm.run(`(s=>JSON.stringify(${expression}))(parseSaveDocument(texteFixture).state)`));}
 finally{delete vm.ctx.texteFixture;}
}
function worker(fn){
 const w=ouvrir({seed:graine,hebdomadaire:true,matchHighlights:null,now:1700000000000});
 try{return fn({good:w.call,call:w.brut,w});}finally{w.fermer();}
}
function refusalBaseline(api){
 const {meta}=api.good('export'),file=path.join(meta.dataDir,'donnees.json');
 return {exportText:meta.exportText,file,bytes:fs.readFileSync(file)};
}
function unchangedRefusal(api,payload,before=refusalBaseline(api)){
 const r=api.call('substitute',payload);
 assert.equal(r.ok,false,'must refuse '+JSON.stringify(payload));
 assert.ok(r.error);
 const {meta}=api.good('export');
 assert.ok(meta.exportText===before.exportText,'export inchangé après refus');
 assert.ok(fs.readFileSync(before.file).equals(before.bytes),'profil inchangé octet pour octet après refus');
 assert.equal(meta.saveError,false);
}

function lancerGodot(executable,root,fixtureFile,parcours){
 const env={
  ...process.env,
  CD_NODE_EXECUTABLE:process.execPath,
  CD_GODOT_SELF_TEST:'0',
  CD_GODOT_DATA_DIR:path.join(root,parcours),
  CD_GODOT_FIXTURES:fixtureFile,
  CD_GODOT_SEED:String(graine),
  CD_GODOT_FINAL_CASE:parcours,
 };
 if(parcours==='standard'){
  delete env.CD_MATCH_TEMPS_FORTS;
  delete env.CD_MATCH_TEMPS_FORTS_NIVEAU;
  delete env.CD_MATCH_TEMPS_FORTS_HORLOGE;
  delete env.CD_MATCH_TEMPS_FORTS_VITESSE;
 }else{
  env.CD_MATCH_TEMPS_FORTS='0';
 }
 const result=spawnSync(executable,[
  ...(process.env.CD_GODOT_FINAL_RENDER==='1'?[]:['--headless']),
  '--audio-driver','Dummy','--max-fps','120','--path','native/godot',
  '--script',path.resolve(__dirname,'godot-career-final-fixes.gd'),
 ],{cwd:path.resolve(__dirname,'..'),env,windowsHide:true,encoding:'utf8',timeout:60000});
 const output=(result.stdout||'')+(result.stderr||'');
 console.log(output.trim());
 fs.writeFileSync(path.join(root,parcours+'.log'),output);
 assert.equal(result.status,0,result.error?.message||output);
 assert.doesNotMatch(output,/SCRIPT ERROR|Parse Error|ERROR:/);
}

module.exports={preparer,preparerBureaux,lancerGodot,club,worker,refusalBaseline,unchangedRefusal};
// La préparation est aussi utilisée par la suite moteur autonome.
const executable=process.env.CD_GODOT_EXECUTABLE;
if(require.main===module)test('Actual Godot bench in both live modes, clock and extra time consume native fixtures',{skip:!executable&&'SDK Godot requis : CD_GODOT_EXECUTABLE absent'},async t=>{
 assert.ok(executable,'SDK Godot requis : CD_GODOT_EXECUTABLE absent');
 const root=fs.mkdtempSync(path.join(os.tmpdir(),'cd-godot-final-fixes-'));
 const {before20,after20,twoVacancies,halftime,resumed,tactical,extraStart,extraPause,extraSecond,finished}=preparer();
 console.log('Native fixture receipts: '+JSON.stringify({root,halftime:halftime.model.live.minute,resumed:resumed.model.live.minute,extraStart:extraStart.model.live.minute,extraSecond:extraSecond.model.live.minute}));
 const fixtureFile=path.join(root,'fixtures.json');
 const ecrire=({text},nom)=>{const file=path.join(root,nom+'.json');fs.writeFileSync(file,text);return file;};
 const banc={before20:ecrire(before20,'before20'),after20:ecrire(after20,'after20'),twoVacancies:ecrire(twoVacancies,'twoVacancies')};
 fs.writeFileSync(fixtureFile,JSON.stringify({...banc,halftime:halftime.model.live,resumed:resumed.model.live,tactical:tactical.model.live,extraStart:extraStart.model.live,extraPause:extraPause.model.live,extraSecond:extraSecond.model.live,finished:finished.model.live}));
 await t.test('Direct de repli : banc, chrono et prolongation',()=>lancerGodot(executable,root,fixtureFile,'repli'));
 await t.test('Direct standard : banc, chrono sans données de rejeu et prolongation',()=>lancerGodot(executable,root,fixtureFile,'standard'));
});
