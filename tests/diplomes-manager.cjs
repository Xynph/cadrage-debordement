'use strict';
// Diplômes du manager (native/engine/diplomes-manager.cjs, marque de création diplomesManager) : choix de départ avec son appui et son
// poids, demande au président (accord, refus dit, blocages dits), coût, cours, examen, rattrapage, diplôme maximum ; rien sans la règle.
const {test,after}=require('node:test'),assert=require('node:assert/strict');
const {context}=require('./monde-harness.cjs');
const D="nativeSystems.domain('diplomesManager')",R=require('../native/engine/diplomes-manager.json');
const fiche={genre:'f',prenom:'Camille',nom:'Arrabet',naissance:'1981-03-14',nation:'FRA',visage:{type:'banque',id:'manager-f15'},passe:'pro',poste:5,diplome:'confirme',rugby:'equilibre',caractere:'calme',clubCoeur:null};
const c=context(4242,{club:29,selections:true,career:{detailedLeagues:[],manager:fiche},bridge:{dailyCalendar:true,mandatoryPress:false,renvoiManager:true,passeManager:true,diplomesManager:true}});
after(()=>c.close());
const lire=code=>JSON.parse(c.run('JSON.stringify(('+code+')??null)'));
c.run("S.clubMail?.last||nativeSystems.domain('clubMail').recevoir(S,CDWorldCareer.calendarToday(S))");
c.run("nativeSystems.domain('passeManager').observe()");
const depart=c.checkpoint();
// Une saison entamée : dix semaines au club, caisse et confiance réglées.
function avec(niveau='confirme',{confiance=60,caisse=2e6,semaine=10}={}){
 c.restore(depart);c.run(`S.identiteManager.diplome='${niveau}';Object.assign(S.diplomesManager,{depart:'${niveau}',niveau:'${niveau}'});S.worldMode.week=${semaine};S.trust=${confiance};S.clubs[S.club].cash=${caisse};if(S.renvoi)S.renvoi.depuis={saison:1,semaine:0}`);
}
// Le jour du calendrier avance sans jouer les semaines.
const jour=d=>assert.equal(lire(`(()=>{const w=S.worldMode;for(let k=0;k<53;k++)for(let j=0;j<7;j++){w.week=S.round=k;w.day=j;if(CDWorldCareer.calendarToday(S)==='${d}')return '${d}';}return CDWorldCareer.calendarToday(S)})()`),d);
const demander=cible=>lire(`(()=>{try{return ${D}.execute('diplome_demander',{cible:'${cible}',confirmed:true}).diplome}catch(e){return {erreur:e.message}}})()`);
const lettres=type=>lire("nativeSystems.domain('clubMail').project().mails").filter(m=>m.type===type);
const etat=()=>lire('S.diplomesManager');

test('accord : le club paie le montant annoncé, cours répartis, examen daté, une lettre',()=>{
 avec();jour('2026-10-19');const v=lire(D+'.project()');assert.equal(v.suivant.cible,'avance');assert.equal(v.bloque,null);
 const caisse=lire('S.clubs[S.club].cash'),confiance=lire('S.trust'),r=demander('avance');assert.equal(r.accorde,true);
 assert.equal(lire('S.clubs[S.club].cash'),caisse-R.formations.avance.cout);assert.equal(lire('S.trust'),confiance,'la confiance ne bouge pas');
 const f=etat().formation;assert.equal(f.seances.length,4);assert.ok(f.seances.every((x,i)=>x>(f.seances[i-1]??f.debut)&&x<f.fin&&new Date(x+'T12:00:00Z').getUTCDay()===2));
 const [l]=lettres('diplome_accord');assert.ok(l);assert.doesNotMatch(l.sujet+l.corps+l.expediteur,/[{}]|undefined/);assert.match(l.corps,/12 000 €/);
 assert.match(demander('avance').erreur,/déjà en cours/);c.run(D+'.validate(S)');
});
test('refus : une raison vraie, dite, sans rien coûter ; nouvelle demande plus tard',()=>{
 for(const [cas,raison] of [[{confiance:30},'confiance'],[{caisse:50000},'caisse']]){
  avec('confirme',cas);jour('2026-10-19');const caisse=lire('S.clubs[S.club].cash'),confiance=lire('S.trust'),r=demander('avance');
  assert.equal(r.accorde,false);assert.equal(r.raison,raison);assert.equal(lire('S.clubs[S.club].cash'),caisse);assert.equal(lire('S.trust'),confiance);
  const [l]=lettres('diplome_refus');assert.doesNotMatch(l.sujet+l.corps,/[{}]|undefined/);assert.match(demander('avance').erreur,/déjà répondu/);
  jour('2026-12-20');c.run('S.trust=60;S.clubs[S.club].cash=2e6');assert.equal(demander('avance').accorde,true,'redemandé après le délai');
 }
 // Un débutant est soutenu plus volontiers qu'un manager arrivé déjà très diplômé.
 avec('confirme',{confiance:45});jour('2026-10-19');assert.equal(demander('avance').accorde,true);
 avec('avance',{confiance:45});jour('2026-10-19');assert.equal(demander('elite').raison,'confiance');
});
test('blocages dits : arrivée récente, diplôme maximum, demande invalide',()=>{
 avec('confirme',{semaine:3});jour('2026-09-01');assert.match(demander('avance').erreur,/te voir travailler/);
 avec('elite');jour('2026-10-19');assert.equal(lire(D+'.project()').suivant,null);assert.match(lire(D+'.project()').bloque,/plus haut diplôme/);assert.match(demander('elite').erreur,/plus haut diplôme/);
 avec('initial');jour('2026-10-19');assert.match(demander('elite').erreur,/invalide/,'un diplôme à la fois');assert.equal(etat().formation,null);
});
test('cours : l’adjoint écrit, la progression baisse cette semaine-là seulement ; examen, diplôme inscrit, effet acquis',()=>{
 const issues=new Set();
 for(let g=1;g<=12;g++){
  avec('initial');c.run('S.careerVariation.seed='+g);jour('2026-10-19');assert.equal(demander('confirme').accorde,true);
  const f=etat().formation,d=f.seances[0],lundi=new Date(Date.parse(d+'T12:00:00Z')-864e5).toISOString().slice(0,10);
  assert.equal(lire(`${D}.progression(S,'${lundi}')`),-R.absence);assert.equal(lire(`${D}.progression(S,'2026-10-19')`),0);
  for(const x of f.seances){jour(x);c.run(D+'.observe();'+D+'.observe()');}
  assert.equal(lettres('diplome_seance').length,3);assert.equal(new Set(lettres('diplome_seance').map(l=>l.sujet)).size,3,'trois lettres différentes');
  const moral=lire('S.morale');jour(f.fin);c.run(D+'.observe()');
  if(etat().niveau==='initial'){
   issues.add('ajourne');assert.equal(lettres('diplome_ajourne').length,1);const e=etat().formation;assert.equal(e.essai,2);c.run(D+'.validate(S)');
   jour(e.fin);c.run(D+'.observe()');
  }else issues.add('recu');
  const s=etat();assert.equal(s.niveau,'confirme');assert.equal(s.formation,null);assert.equal(s.obtenus.length,1);assert.equal(s.depart,'initial');
  assert.ok(lire('S.morale')<=moral+R.moral);assert.equal(lettres('diplome_obtenu').length,1);assert.equal(lire(`${D}.progression(S,'2026-10-19')`),1);
  assert.doesNotMatch(JSON.stringify([...lettres('diplome_obtenu'),...lettres('diplome_ajourne'),...lettres('diplome_seance')].map(l=>[l.sujet,l.corps])),/\{\w+\}|undefined/);
  c.run(D+'.validate(S)');
 }
 assert.ok(issues.has('recu'));
});
test('partir tout en haut se paie, y monter non',()=>{
 avec('elite');assert.equal(lire(D+'.patience(S)'),1);assert.equal(lire(D+'.presse(S,50,47)'),45);assert.equal(lire(D+'.presse(S,50,53)'),53);assert.equal(lire(D+".progression(S,'2026-10-19')"),3);
 avec('initial');c.run("S.diplomesManager.niveau='elite'");assert.equal(lire(D+'.patience(S)'),0);assert.equal(lire(D+'.presse(S,50,47)'),47);assert.equal(lire(D+".progression(S,'2026-10-19')"),3);
});
test('sans la règle : rien',()=>{
 avec();c.run('delete S.diplomesManager');assert.equal(lire(D+'.project()'),null);assert.equal(c.run(D+'.observe()'),0);assert.equal(lire(D+".progression(S,'2026-10-19')"),0);assert.equal(lire(D+'.patience(S)'),0);assert.equal(lire(D+'.presse(S,50,40)'),40);assert.match(demander('avance').erreur,/indisponibles/);
});
