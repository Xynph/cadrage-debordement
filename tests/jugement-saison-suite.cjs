'use strict';
// Jugement de fin de saison (29/12/2026), par les vraies commandes : la dernière semaine se joue, l'objectif raté est jugé, le conseil
// renvoie ou garde le manager, puis la carrière continue. Deux suites : un poste trouvé pendant l'été, ou un été sans club et la lettre
// d'un club à la reprise. Chaque fois : saison suivante ouverte, match joué, sauvegarde rechargée ; journal rejoué à l'identique.
// Les 45 premières semaines sont posées (tests/helpers/fin-de-saison-monde.cjs), le club joué perd tout : 16e sur 16.
const {test,before,after}=require('node:test'),assert=require('node:assert/strict');
const fs=require('node:fs'),os=require('node:os'),path=require('node:path');
const M=require('./helpers/carriere-monde.cjs');
const {preparerFin}=require('./helpers/fin-de-saison-monde.cjs');
const CLUB=18,options={testVm:true,mandatoryPress:false,renvoiManager:true,jugementSaison:true,reputationParcours:true};
let jeu,veille,renvoi;
const vm=code=>jeu.bridge.vm.run(code),lire=code=>JSON.parse(vm('JSON.stringify(('+code+')??null)'));
// Chaque chargement laisse une copie de sécurité ; leur quota (8) n'est pas le sujet.
const importer=text=>{fs.rmSync(path.join(jeu.dataDir,'PrototypeGodot','Copies-securite'),{recursive:true,force:true});return jeu.regler(jeu.call('import',{text}));};
const exporter=()=>jeu.call('export').meta.exportText;
before(()=>{
 jeu=M.ouvrir(options);
 jeu.regler(jeu.call('new_career',{mode:'world-champ',club:CLUB,start:'veille',detailedLeagues:[]}));
 preparerFin(jeu,{derniereSemaine:true,dernierClub:CLUB});
 // Les semaines posées n'ont pas fait avancer les sélections : le chargement les remet à la date du jour.
 vm('delete S.national');importer(exporter());
 for(let i=0;i<9&&!vm('S.worldMode.day===6');i++)jeu.regler(jeu.call('advance_day',{fromDate:vm('CDWorldCareer.calendarToday(S)')}));
 veille=exporter();
});
after(()=>jeu?.fermer());
// Dernier jour de la saison, à `retard` places de l'objectif et `trust` de confiance avant le verdict (objectif raté : −16).
function dernierJour(retard,trust){
 importer(veille);
 vm(`S.trust=${trust};S.nativeBoardCalendar.objectives.find(o=>o.type==='rank').target=16-(${retard});0`);
 const m=jeu.call('advance_day',{fromDate:vm('CDWorldCareer.calendarToday(S)')});
 assert.equal(m.meta.phase,'ended');
 return m;
}
const lettre=m=>m.clubLife.clubMail.mails.filter(x=>x.type==='renvoi_saison');

test('trois places de retard, confiance de 40 ou objectif tenu : pas renvoyé, bilan de saison comme avant',{timeout:900000},()=>{
 for(const [retard,trust,fin] of [[3,50,34],[15,56,40],[0,20,30]]){
  const m=dernierJour(retard,trust),cas=retard+' places, '+trust;
  assert.equal(vm('S.trust'),fin,cas);
  assert.equal(vm('S.national.role.club'),true,cas);assert.equal(m.clubLife.renvoiManager.etape,'serein',cas);
  assert.deepEqual(lettre(m),[],cas);
 }
});
test('saison ratée : renvoyé, lettre lisible, sauvegarde rechargée',{timeout:900000},()=>{
 const m=dernierJour(15,55);
 assert.equal(vm('S.trust'),39);
 assert.equal(m.clubLife.renvoiManager.etape,'sans_club');
 const [l]=lettre(m);assert.ok(l);assert.match(l.corps,/16e sur 16/);assert.match(l.corps,/la première place/);assert.match(l.corps,/39 sur 100/);
 assert.equal(m.clubLife.managerCareer.window,true,'candidatures ouvertes dès le renvoi');
 renvoi=exporter();
 assert.equal(importer(renvoi).clubLife.renvoiManager.etape,'sans_club');
 assert.equal(lire('S.renvoi.renvois').length,1,'jugé une seule fois');
});
// Été puis « Nouvelle saison », comme le manager sans club.
function nouvelleSaison(m){
 for(let n=0;n<120&&!m.meta.canAdvanceSeason;n++)m=jeu.regler(jeu.call('advance_until_event',{fromDate:m.meta.calendarToday}));
 assert.equal(m.meta.canAdvanceSeason,true);
 return jeu.regler(jeu.call('next_season',{confirmed:true}));
}
function jouable(m,club){
 assert.equal(m.club.id,club);assert.equal(vm('S.national.role.club'),true);assert.equal(m.clubLife.renvoiManager.etape,'serein');
 assert.equal(vm('S.renvoi.finSaison'),true,'la règle vaut aussi au nouveau club');
 assert.ok(lire("S.nativeBoardCalendar.objectives.find(o=>o.type==='rank'&&o.id.startsWith('pres:'))"),'objectif du nouveau conseil');
 m=M.jouerLeMatch(jeu,M.jusquAuMatch(jeu,m));
 const avant=lire('[S.season,S.worldMode.week,S.club,S.trust,S.renvoi]');
 assert.equal(importer(exporter()).club.id,club);
 assert.deepEqual(lire('[S.season,S.worldMode.week,S.club,S.trust,S.renvoi]'),avant,'sauvegarde rechargée');
}
test('poste trouvé pendant l’été : saison suivante jouable au nouveau club',{timeout:1500000},()=>{
 let m=importer(renvoi);
 const career=m.clubLife.managerCareer,cible=career.opportunities.find(o=>o.accepted);
 assert.ok(cible,'au moins un club accepte');
 m=jeu.call('manager_career_apply',{context:career.context,clubId:cible.clubId});
 m=jeu.regler(jeu.call('manager_career_accept',{context:m.clubLife.managerCareer.context,offerId:'job-1-'+cible.clubId,confirmed:true}));
 m=nouvelleSaison(m);
 assert.equal(vm('S.season'),2);
 jouable(m,cible.clubId);
});
test('été sans club : un club écrit à la reprise, poste accepté, saison jouable',{timeout:1500000},()=>{
 let m=nouvelleSaison(importer(renvoi));
 assert.equal(m.clubLife.renvoiManager.etape,'sans_club');
 const offre=()=>lire("S.clubMail.mails.find(x=>x.type==='renvoi_poste'&&x.status==='nouveau')");
 for(let j=0;j<120&&!offre();j++)m=jeu.regler(jeu.call('advance_day',{fromDate:m.meta.calendarToday}));
 const o=offre();assert.ok(o,'une lettre de club');
 m=jeu.regler(jeu.call('club_mail_reply',{id:o.id,choice:'prendre_poste'}));
 for(let j=0;j<9&&vm('S.national.role.club===false');j++)m=jeu.regler(jeu.call('advance_day',{fromDate:m.meta.calendarToday}));
 jouable(m,o.club);
});
test('carrière d’avant inchangée ; renvoi rejoué à l’identique après un arrêt brutal',{timeout:900000},()=>{
 jeu.fermer();jeu=null;
 const dir=fs.mkdtempSync(path.join(os.tmpdir(),'rl27-jugement-')),copie=fs.mkdtempSync(path.join(os.tmpdir(),'rl27-jugement-rejeu-'));
 const ouvrir=(d,o={})=>M.ouvrir({...options,dataDir:d,deferredCommits:true,journal:true,savePolicy:'mois',...o});
 const etat=()=>vm('JSON.stringify({...S,calendarMail:null})');
 // Arrêt brutal : copie du profil et de son journal, rouverte par un autre moteur.
 const rouvrir=()=>{
  fs.rmSync(copie,{recursive:true,force:true});fs.cpSync(dir,copie,{recursive:true});fs.rmSync(path.join(copie,'PrototypeGodot','profil.lock'),{force:true});
  jeu.bridge.close();jeu=ouvrir(copie);
 };
 try{
  // Carrière créée avant la règle : elle ne la reçoit jamais, même rouverte par le jeu d'aujourd'hui.
  jeu=ouvrir(dir,{jugementSaison:false,reputationParcours:false});
  jeu.call('new_career',{mode:'world-champ',club:CLUB,start:'veille',detailedLeagues:[]});jeu.call('save');
  rouvrir();assert.equal(vm('!!S.renvoi&&S.renvoi.finSaison===undefined'),true,'carrière d’avant : règle absente');assert.equal(vm('S.parcoursManager===undefined'),true,'ni parcours noté');
  jeu.bridge.close();jeu=ouvrir(dir);
  jeu.call('import',{text:veille});vm("S.trust=55;0");jeu.call('save');
  jeu.call('advance_day',{fromDate:vm('CDWorldCareer.calendarToday(S)')});
  assert.equal(vm('S.national.role.club'),false);
  assert.ok(fs.readFileSync(path.join(dir,'PrototypeGodot','journal-actions.jsonl'),'utf8').includes('"c":"advance_day"'),'dernier jour au journal');
  assert.equal(lire('S.parcoursManager.saisons').length,1,'saison notée avant le jugement');assert.ok(lire('S.parcoursManager.saisons[0].faits').includes('relegation'));
  const fin=etat();rouvrir();assert.equal(etat(),fin,'renvoi rejoué à l’identique');
 }finally{jeu?.bridge.close();jeu=null;for(const d of [dir,copie])fs.rmSync(d,{recursive:true,force:true});}
});
