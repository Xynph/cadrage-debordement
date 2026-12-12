'use strict';
// Travail du club, « Confié au staff » : suivi médical et briefing du match (commande support_delegate). Éteints par
// défaut et absents de la carrière tant qu'on n'y touche pas ; confiés, le médecin choisit à la séance et l'adjoint
// pour la rencontre sans choix du manager. Carrière Monde, vrai worker.
const {settleClubMeetings}=require('./helpers/club-meetings.cjs');
const {advanceToNextMatch}=require('./helpers/monde-matchs.cjs');
const {signerExport}=require('./helpers/signature-export.cjs');
const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path'),{createBridge}=require('../native/engine/worker.cjs');
const root=fs.mkdtempSync(path.join(require('node:os').tmpdir(),'cd-support-delegation-'));
const b=createBridge({dataDir:root,seed:411,now:1700000000000,testVm:true});let n=0;
const good=(command,payload={})=>{const r=b.handle({id:++n,command,payload});assert.equal(r.ok,true,command+': '+r.error);return r.model;};
const bad=(command,payload={})=>{const r=b.handle({id:++n,command,payload});assert.equal(r.ok,false,command+' doit être refusé');return r;};
const doc=()=>JSON.parse(good('export').meta.exportText);
const importer=d=>{signerExport(d,b.vm);return settleClubMeetings(good('import',{text:JSON.stringify(d)}),good);};
try{
 let m=settleClubMeetings(good('new_career',{mode:'world-champ',club:29}),good),s=m.clubLife.clubSupport;
 assert.deepEqual(s.delegation,{training:false,medical:false,briefing:false},'Tout est à la main du manager au départ');
 const base=doc();
 assert.equal(base.state.manager.delegation.medical,undefined);assert.equal(base.state.manager.delegation.briefing,undefined);
 bad('support_delegate',{context:s.context,key:'lineup',enabled:true});bad('support_delegate',{context:s.context,key:'medical',enabled:'oui'});
 const blesse=base.state.clubs[29].players[25].id,retour=base.state.clubs[29].players[26].id;
 const preparer=medical=>{const d=structuredClone(base),players=d.state.clubs[29].players;
  const a=players.find(p=>p.id===blesse);a.injury=3;
  const r=players.find(p=>p.id===retour);r.injury=0;r.medicalV68={version:1,protocol:'standard',stage:'reprise'};
  if(medical)d.state.manager.delegation.medical=true;
  return d;};
 const lire=id=>doc().state.clubs[29].players.find(p=>p.id===id);
 // Sans délégation : la séance garde le suivi standard ; un joueur resté en reprise sans décision reçoit le conseil du médecin
 // (reprise progressive, repriseConseillee, 12/12/2026) au lieu d'y rester indéfiniment.
 importer(preparer(false));settleClubMeetings(good('train'),good);
 assert.equal(lire(blesse).medicalV68.protocol,'standard');assert.equal(lire(retour).medicalV68.stage,'progressif');
 // Confié : à la séance, rééducation prudente et reprise progressive.
 importer(preparer(true));settleClubMeetings(good('train'),good);
 assert.equal(lire(blesse).medicalV68.protocol,'prudent');assert.equal(lire(retour).medicalV68.stage,'progressif');
 // Confié d'un clic : le médecin agit tout de suite.
 m=importer(preparer(false));s=m.clubLife.clubSupport;
 m=settleClubMeetings(good('support_delegate',{context:s.context,key:'medical',enabled:true}),good);
 assert.equal(m.clubLife.clubSupport.delegation.medical,true);
 assert.equal(lire(blesse).medicalV68.protocol,'prudent');assert.equal(lire(retour).medicalV68.stage,'progressif');
 // Briefing : le plan de l'adjoint vaut sans choix du manager, jamais par-dessus un choix.
 m=advanceToNextMatch(importer(structuredClone(base)),good);s=m.clubLife.clubSupport;
 assert.ok(s.briefing.available);assert.equal(s.briefing.selected,'neutre');assert.equal(s.briefing.manual,false);
 m=good('support_delegate',{context:s.context,key:'briefing',enabled:true});s=m.clubLife.clubSupport;
 assert.equal(s.briefing.selected,s.advice.briefing,'Plan de l’adjoint retenu');assert.equal(s.briefing.manual,false);
 const autre=s.briefing.plans.map(p=>p.key).find(k=>k!==s.advice.briefing);
 m=good('strategic_briefing',{context:s.context,fixture:s.briefing.fixture,plan:autre});s=m.clubLife.clubSupport;
 assert.equal(s.briefing.selected,autre);assert.equal(s.briefing.manual,true);
 const hostile=doc();hostile.state.manager.delegation.briefing='oui';signerExport(hostile,b.vm);bad('import',{text:JSON.stringify(hostile)});
 console.log('Travail du club, responsabilités confiées (médical, briefing) : PASS');
}finally{b.close();}
