'use strict';
<<<<<<< HEAD
// Attributs et sauvegarde (attributs-staff.cjs, attributs-manager.cjs) : la carrière rouverte est la même et son journal se rejoue à l'identique ; à la
=======
// Attributs et sauvegarde (attributs-staff.cjs) : la carrière rouverte est la même et son journal se rejoue à l'identique ; à la
>>>>>>> claude/n31-attributs
// veille du premier match, seuls les joueurs et les jeunes du centre portent déjà l'effet (été joué) ; une carrière d'avant rouverte aujourd'hui ne la reçoit jamais.
const {test}=require('node:test'),assert=require('node:assert/strict');
const fs=require('node:fs'),os=require('node:os'),path=require('node:path');
const M=require('./helpers/carriere-monde.cjs');
const REGLES=['attributsStaff','attributsManager'];
const manager={genre:'h',prenom:'Bastien',nom:'Orvalle',naissance:'1981-03-14',nation:'FRA',visage:{type:'banque',id:'manager-h15'},passe:'pro',poste:5,diplome:'initial',rugby:'equilibre',caractere:'calme',clubCoeur:null};
const ouvrir=(dataDir,regle)=>M.ouvrir({testVm:true,mandatoryPress:false,dataDir,deferredCommits:true,journal:true,savePolicy:'mois',...Object.fromEntries(REGLES.map(k=>[k,regle]))});
const etat=(jeu,sans=[])=>jeu.bridge.vm.run(`JSON.stringify({...S,calendarMail:null},(k,v)=>${JSON.stringify(sans)}.includes(k)?undefined:v)`);
const creer=jeu=>jeu.regler(jeu.call('new_career',{mode:'world-champ',club:18,start:'veille',detailedLeagues:[],manager}));

test('attributs : réouverture, rejeu et carrière d’avant',{timeout:800000},()=>{
 const dir=fs.mkdtempSync(path.join(os.tmpdir(),'rl27-attributs-')),copie=dir+'-copie';let jeu;
 try{
  jeu=ouvrir(dir,true);creer(jeu);const depart=etat(jeu,REGLES);jeu.call('save');
  jeu.regler(jeu.call('train',{mode:'normal'}));
  for(let i=0;i<3;i++){const jour=jeu.bridge.vm.run('CDWorldCareer.calendarToday(S)'),r=jeu.brut('advance_day',{fromDate:jour});if(!r.ok)break;jeu.regler(r.model);if(jeu.bridge.vm.run('!!S.live'))break;}
  const fin=etat(jeu),journal=fs.readFileSync(path.join(dir,'PrototypeGodot','journal-actions.jsonl'),'utf8');assert.ok(journal.includes('advance_day')||journal.includes('"train"'),'actions au journal');
  fs.cpSync(dir,copie,{recursive:true});fs.rmSync(path.join(copie,'PrototypeGodot','profil.lock'),{force:true});
  // Rouverte par un moteur dont l'option est éteinte : la règle est portée par la carrière.
  jeu.bridge.close();jeu=ouvrir(copie,false);assert.equal(etat(jeu)===fin,true,'même carrière après rejeu');
  jeu.bridge.close();fs.rmSync(copie,{recursive:true,force:true});fs.mkdirSync(copie);
  jeu=ouvrir(copie,false);creer(jeu);{const a=JSON.parse(depart),b=JSON.parse(etat(jeu));assert.deepEqual(Object.keys({...a,...b}).filter(k=>JSON.stringify(a[k])!==JSON.stringify(b[k])),['clubs','development'],'à la veille du premier match, l’été a déjà joué : séances et jeunes du centre seulement');}
  for(const k of REGLES)assert.equal(jeu.bridge.vm.run('S.'+k+'===undefined'),true,k);
  jeu.call('save');jeu.bridge.close();jeu=ouvrir(copie,true);
  for(const k of REGLES)assert.equal(jeu.bridge.vm.run('S.'+k+'===undefined'),true,'carrière d’avant : jamais ajoutée ('+k+')');
 }finally{try{jeu?.bridge.close();}catch(e){}for(const d of [dir,copie])fs.rmSync(d,{recursive:true,force:true});}
});
