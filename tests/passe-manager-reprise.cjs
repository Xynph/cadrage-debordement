'use strict';
// Passé du manager et sauvegarde : avec la règle, la carrière rouverte est la même et son journal se rejoue à l'identique (lettre
// d'arrivée comprise) ; sans la règle, la même identité et les mêmes jours donnent la même carrière, aux seules traces de la règle
// près tant qu'aucun effet n'a joué (création, diplôme sans poids de départ : un diplôme avancé pèse dès la conférence d'arrivée) ; une carrière d'avant rouverte aujourd'hui ne la reçoit jamais.
const {test}=require('node:test'),assert=require('node:assert/strict');
const fs=require('node:fs'),os=require('node:os'),path=require('node:path');
const M=require('./helpers/carriere-monde.cjs');
const fiche={genre:'f',prenom:'Camille',nom:'Arrabet',naissance:'1981-03-14',nation:'FRA',visage:{type:'banque',id:'manager-f15'},passe:'pro',poste:5,diplome:'confirme',rugby:'large',caractere:'franc',clubCoeur:20};
const REGLES=['passeManager','diplomesManager'];
const ouvrir=(dataDir,regle)=>M.ouvrir({testVm:true,mandatoryPress:false,renvoiManager:true,dataDir,deferredCommits:true,journal:true,savePolicy:'mois',...Object.fromEntries(REGLES.map(k=>[k,regle]))});
const etat=(jeu,sans=[])=>jeu.bridge.vm.run(`JSON.stringify({...S,calendarMail:null},(k,v)=>${JSON.stringify(sans)}.includes(k)?undefined:v)`);
const creer=jeu=>jeu.regler(jeu.call('new_career',{mode:'world-champ',club:18,start:'veille',detailedLeagues:[],manager:fiche}));

test('règle active : lettre d’arrivée, jours joués, réouverture et rejeu identiques',{timeout:800000},()=>{
 const dir=fs.mkdtempSync(path.join(os.tmpdir(),'rl27-passe-')),copie=dir+'-copie';let jeu;
 try{
  jeu=ouvrir(dir,true);creer(jeu);const depart=etat(jeu,REGLES);jeu.call('save');
  for(let i=0;i<3;i++){const jour=jeu.bridge.vm.run('CDWorldCareer.calendarToday(S)'),r=jeu.brut('advance_day',{fromDate:jour});if(!r.ok)break;jeu.regler(r.model);if(jeu.bridge.vm.run('!!S.live'))break;}
  assert.equal(jeu.bridge.vm.run("S.passeManager.contact?.sorte"),'entraineur');assert.equal(jeu.bridge.vm.run("S.clubMail.mails.filter(m=>m.type==='passe_lettre').length"),1);
  const fin=etat(jeu),journal=fs.readFileSync(path.join(dir,'PrototypeGodot','journal-actions.jsonl'),'utf8');assert.ok(journal.includes('advance_day'),'jours au journal');
  fs.cpSync(dir,copie,{recursive:true});fs.rmSync(path.join(copie,'PrototypeGodot','profil.lock'),{force:true});
  // Rouverte par un moteur dont l'option est éteinte : la règle est portée par la carrière.
  jeu.bridge.close();jeu=ouvrir(copie,false);assert.equal(etat(jeu),fin,'même carrière après rejeu');
  jeu.bridge.close();fs.rmSync(copie,{recursive:true,force:true});fs.mkdirSync(copie);
  // Sans la règle : à la création, rien d'autre ne change ; ensuite, aucune trace.
  jeu=ouvrir(copie,false);creer(jeu);const a=JSON.parse(depart),b=JSON.parse(etat(jeu,REGLES));assert.deepEqual(Object.keys({...a,...b}).filter(k=>JSON.stringify(a[k])!==JSON.stringify(b[k])),['clubMail'],'à la création, seule la première lettre s’ajoute');
  for(const k of REGLES)assert.equal(jeu.bridge.vm.run('S.'+k+'===undefined'),true,k);
  jeu.call('save');jeu.bridge.close();jeu=ouvrir(copie,true);
  for(const k of REGLES)assert.equal(jeu.bridge.vm.run('S.'+k+'===undefined'),true,'carrière d’avant : jamais ajoutée ('+k+')');
 }finally{try{jeu?.bridge.close();}catch(e){}for(const d of [dir,copie])fs.rmSync(d,{recursive:true,force:true});}
});
