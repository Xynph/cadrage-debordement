'use strict';
const {test}=require('node:test'),assert=require('node:assert/strict');
const {context}=require('./harness.cjs');
const {factory}=require('../native/engine/staff-mentoring.cjs');
const {factory:youth}=require('../native/engine/youth-development.cjs');
function setup(install=true){const h=context(),r=h.run;r('start(0);var p=S.development.academy.find(p=>p.fam===0);p.age=19;p.rating=60;p.skillBase=60;p.dev.potential=94;p.dev.xp=0;S.staffCareer={version:1,people:[[{id:"mentor:test",name:"Mentor témoin",role:"formation",clubId:0,contractEnd:3,level:60,sourceKind:"retired-player"}]]};var CDYouthDevelopment=('+youth.toString()+')();var mentor=('+factory.toString()+')();');if(install)r('mentor.installHooks()');return {...h,r,command:(c,p={})=>{h.ctx.command=c;h.ctx.payload=p;return r('mentor.execute(command,{context:{season:S.season,week:S.round,club:S.club},confirmed:true,...payload})');}};}
const near=(x,y)=>assert(Math.abs(x-y)<1e-8,`${x} != ${y}`);
test('old career consultation is pure and explicit enable is required',()=>{const h=setup(),r=h.r,before=r('JSON.stringify(S)');r('mentor.project();mentor.validate(S)');assert.equal(r('JSON.stringify(S)'),before);assert.throws(()=>h.command('staff_mentor_assign',{staffId:'mentor:test',playerId:r('p.id'),focus:'scrum'}),/activer/);h.command('staff_mentoring_enable');assert.equal(r('mentor.project().enabled'),true);});
test('mentoring routes existing training XP and records only completed unique sessions',()=>{const h=setup(),r=h.r;h.command('staff_mentoring_enable');h.command('staff_mentor_assign',{staffId:'mentor:test',playerId:r('p.id'),focus:'scrum'});r('var expected=.055*ageGrowth(p)*growthFitnessFactor(p);developmentTraining(p,"normal",0)');near(r('p.dev.xp'),r('expected*.75'));near(r('p.dev.specialization.xp'),r('expected*.25'));near(r('p.dev.xp+p.dev.specialization.xp'),r('expected'));assert.equal(r('mentor.project().assignments[0].sessions'),1);r('developmentTraining(p,"normal",0)');assert.equal(r('mentor.project().assignments[0].sessions'),1);});
test('observed mentor experience unlocks concentration, never extra XP',()=>{const h=setup(),r=h.r;h.command('staff_mentoring_enable');h.command('staff_mentor_assign',{staffId:'mentor:test',playerId:r('p.id'),focus:'scrum'});r('for(let i=0;i<8;i++){S.round=i;developmentTraining(p,"normal",0)}');assert.equal(r('mentor.project().assignments[0].sessions'),8);assert.equal(r('mentor.project().assignments[0].targetShare'),.5);r('p.dev.xp=0;p.dev.specialization.xp=0;S.round=9;developmentTraining(p,"normal",0)');near(r('p.dev.xp'),r('p.dev.specialization.xp'));});
test('explicit youth plan wins over mentor, no experience for a bypassed assignment',()=>{const h=setup(),r=h.r;h.command('staff_mentoring_enable');h.command('staff_mentor_assign',{staffId:'mentor:test',playerId:r('p.id'),focus:'scrum'});r('CDYouthDevelopment.enable(S);CDYouthDevelopment.setPlan(S,p.id,"specialist","scrum");developmentTraining(p,"normal",0)');near(r('p.dev.xp'),r('p.dev.specialization.xp'));assert.equal(r('mentor.project().assignments[0].sessions'),0);});
test('rest injury departed mentor and annual players never receive mentoring',()=>{for(const scenario of ['p.injury=2','S.staffCareer.people[0][0].clubId=null','p.lnrRatingsVersion=1']){const h=setup(),r=h.r;h.command('staff_mentoring_enable');h.command('staff_mentor_assign',{staffId:'mentor:test',playerId:r('p.id'),focus:'scrum'});r(scenario+';developmentTraining(p,"normal",0)');assert.equal(r('S.staffMentoring.experience[0].sessions.length'),0);}const h=setup();h.command('staff_mentoring_enable');h.command('staff_mentor_assign',{staffId:'mentor:test',playerId:h.r('p.id'),focus:'scrum'});h.r('developmentTraining(p,"repos",0)');assert.equal(h.r('mentor.project().assignments[0].sessions'),0);});
test('strict roundtrip and refused commands preserve state',()=>{const h=setup(),r=h.r;h.command('staff_mentoring_enable');h.command('staff_mentor_assign',{staffId:'mentor:test',playerId:r('p.id'),focus:'scrum'});r('developmentTraining(p,"normal",0);var imported=JSON.parse(JSON.stringify(S));mentor.validate(imported)');const before=r('JSON.stringify(S)');assert.throws(()=>h.command('staff_mentor_assign',{staffId:'mentor:test',playerId:r('p.id'),focus:'goal'}));assert.equal(r('JSON.stringify(S)'),before);assert.throws(()=>r('imported.staffMentoring.experience[0].sessions.push({...imported.staffMentoring.experience[0].sessions[0]});mentor.validate(imported)'));r('imported=JSON.parse(JSON.stringify(S));imported.staffMentoring.experience[0].sessions[0].amount=Infinity');assert.throws(()=>r('mentor.validate(imported)'));});

test('mobility clears six dormant assignments and departed experience only on a successful assignment',()=>{const h=setup(),r=h.r;h.command('staff_mentoring_enable');r('S.staffMentoring.assignments=Array.from({length:6},(_,i)=>({staffId:"old:"+i,playerId:"former:"+i,focus:"scrum",clubId:1,season:1,week:0}));S.staffMentoring.experience=Array.from({length:64},(_,i)=>({staffId:"old:"+i,sessions:[]}));mentor.validate(S)');const before=r('JSON.stringify(S)');assert.throws(()=>h.command('staff_mentor_assign',{staffId:'mentor:test',playerId:r('p.id'),focus:'goal'}));assert.equal(r('JSON.stringify(S)'),before);h.command('staff_mentor_assign',{staffId:'mentor:test',playerId:r('p.id'),focus:'scrum'});assert.equal(r('S.staffMentoring.assignments.length'),1);assert.equal(r('S.staffMentoring.experience.length'),1);});
test('a mentor assignment cannot alter or bypass a different explicit youth plan',()=>{const h=setup(),r=h.r;h.command('staff_mentoring_enable');r('CDYouthDevelopment.enable(S);CDYouthDevelopment.setPlan(S,p.id,"specialist","power")');h.command('staff_mentor_assign',{staffId:'mentor:test',playerId:r('p.id'),focus:'scrum'});assert.equal(r('developmentFocusValue(p)'),'power');r('developmentTraining(p,"normal",0)');near(r('p.dev.xp'),r('p.dev.specialization.xp'));assert.equal(r('mentor.project().assignments[0].sessions'),0);});
test('a quality point gained still counts a real teaching session with its consumed XP',()=>{const h=setup(),r=h.r;h.command('staff_mentoring_enable');h.command('staff_mentor_assign',{staffId:'mentor:test',playerId:r('p.id'),focus:'scrum'});r('p.dev.specialization.xp=.49;developmentTraining(p,"normal",0)');assert.equal(r('focusedBonus(p,"scrum")'),1);assert.equal(r('mentor.project().assignments[0].sessions'),1);});
test('without activation training and RNG are identical, and match lock refusals are atomic',()=>{const a=setup(),b=setup(false);for(const h of [a,b])h.r('developmentTraining(p,"normal",0)');assert.equal(a.r('JSON.stringify(S)'),b.r('JSON.stringify(S)'));assert.equal(a.r('Math.random()'),b.r('Math.random()'));a.command('staff_mentoring_enable');a.r('S.live={};');const before=a.r('JSON.stringify(S)');assert.throws(()=>a.command('staff_mentor_assign',{staffId:'mentor:test',playerId:a.r('p.id'),focus:'scrum'}),/hors match/);assert.equal(a.r('JSON.stringify(S)'),before);});

test('an orphan imported mentoring domain without its staff career is rejected',()=>{const h=setup();h.command('staff_mentoring_enable');h.r('var imported=JSON.parse(JSON.stringify(S));delete imported.staffCareer');assert.throws(()=>h.r('mentor.validate(imported)'),/cycle staff requis/);});

// Suivi des duos (écran « Mentorat des jeunes ») : faits notés à partir de maintenant, jamais reconstitués.
const demarrer=(h,focus='scrum')=>{h.command('staff_mentoring_enable');h.command('staff_mentor_assign',{staffId:'mentor:test',playerId:h.r('p.id'),focus});};
const json=(h,x)=>JSON.parse(h.r('JSON.stringify('+x+')'));
test('une fin de duo garde séances réelles, motif et vrai sens de l’évolution',()=>{
 const h=setup(),r=h.r;demarrer(h);assert.deepEqual(json(h,'mentor.project().assignments[0].courbe'),[],'rien avant la première semaine');
 r('for(let i=0;i<10;i++){S.round=i;if(i===2)p.dev.specialization.xp=.49;developmentTraining(p,"normal",0)}');
 const duo=json(h,'mentor.project().assignments[0]');
 assert.equal(duo.sessions,8);assert.equal(json(h,'S.mentoratSuivi.courbes[0].seances'),10,'les séances du duo ne sont pas plafonnées à 8');
 assert.equal(duo.tendance,1);assert.equal(duo.courbe.length,9);assert.ok(duo.courbe.every(v=>v>=0&&v<=1),'hauteurs relatives, jamais la valeur de la qualité');
 r('S.round=10');h.command('staff_mentor_remove',{staffId:'mentor:test'});
 const fini=json(h,'mentor.project().termines');assert.equal(fini.length,1);
 assert.deepEqual([fini[0].motif,fini[0].seances,fini[0].evolution,fini[0].saison],['libere',10,1,1]);
 assert.deepEqual(json(h,'S.mentoratSuivi.courbes'),[]);r('mentor.validate(JSON.parse(JSON.stringify(S)))');
});
const semaine=(h,n)=>h.r('S.round='+n+';developmentTraining(p,"normal",0)');
test('changer de qualité ou de jeune termine un duo qui a travaillé ; refaire le même duo ne termine rien',()=>{
 const h=setup(),r=h.r;demarrer(h);semaine(h,1);h.command('staff_mentor_assign',{staffId:'mentor:test',playerId:r('p.id'),focus:'scrum'});
 assert.equal(json(h,'S.mentoratSuivi.termines').length,0);
 h.command('staff_mentor_assign',{staffId:'mentor:test',playerId:r('p.id'),focus:'tackle'});
 assert.deepEqual(json(h,'S.mentoratSuivi.termines.map(t=>[t.motif,t.focus,t.seances])'),[['qualite','scrum',1]]);
 // Essais de qualité la même semaine : aucune ligne « 0 séance ».
 h.command('staff_mentor_assign',{staffId:'mentor:test',playerId:r('p.id'),focus:'scrum'});
 h.command('staff_mentor_assign',{staffId:'mentor:test',playerId:r('p.id'),focus:'tackle'});
 assert.equal(json(h,'S.mentoratSuivi.termines').length,1);
 semaine(h,2);
 r('var q=S.development.academy.find(x=>x!==p);q.age=18;var qf=developmentFocusOptions(q)[1]');
 h.command('staff_mentor_assign',{staffId:'mentor:test',playerId:r('q.id'),focus:r('qf')});
 assert.equal(json(h,'S.mentoratSuivi.termines.at(-1).motif'),'remplace');
});
test('changer la qualité garde la ligne du duo à sa place',()=>{
 const h=setup(),r=h.r;demarrer(h);
 r('S.staffCareer.people[0].push({id:"mentor:deux",name:"Second témoin",role:"coach",clubId:0,contractEnd:3,level:55});var q=S.development.academy.find(x=>x!==p);q.age=18;var qf=developmentFocusOptions(q)[1]');
 h.command('staff_mentor_assign',{staffId:'mentor:deux',playerId:r('q.id'),focus:r('qf')});
 h.command('staff_mentor_assign',{staffId:'mentor:test',playerId:r('p.id'),focus:'tackle'});
 assert.deepEqual(json(h,'mentor.project().assignments.map(a=>a.staffId)'),['mentor:test','mentor:deux']);
});
test('un jeune parti clôt le duo à l’entraînement suivant, sur la valeur suivie pendant le duo, avec son nom',()=>{
 const h=setup(),r=h.r;demarrer(h);r('for(let i=1;i<4;i++){S.round=i;if(i===2)p.dev.specialization.xp=.49;developmentTraining(p,"normal",0)}');
 const nom=r('p.name');
 r('S.development.academy=S.development.academy.filter(x=>x!==p);p.skills.scrum-=20;S.round=4;S.trained=false;trainWeek()');
 assert.deepEqual(json(h,'S.staffMentoring.assignments'),[]);
 assert.deepEqual(json(h,'S.mentoratSuivi.termines.map(t=>[t.motif,t.seances,t.evolution,t.saison,t.semaine,t.playerName])'),[['jeune',3,1,1,4,nom]]);
 assert.equal(json(h,'mentor.project().termines[0].playerName'),nom,'jamais un identifiant');
 r('mentor.validate(JSON.parse(JSON.stringify(S)))');
});
test('un jeune prêté ne clôt pas son duo',()=>{
 const h=setup(),r=h.r;demarrer(h);semaine(h,1);
 r('S.development.academy=S.development.academy.filter(x=>x!==p);S.v78to81={loans:[{id:p.id,from:0,to:1,season:S.season}]};S.round=2;S.trained=false;trainWeek()');
 assert.equal(json(h,'S.staffMentoring.assignments').length,1);assert.equal(json(h,'S.mentoratSuivi.termines').length,0);
});
test('les 25 ans au passage de saison closent le duo, daté de la saison finie',()=>{
 const h=setup(),r=h.r;demarrer(h);semaine(h,7);r('S.season++;S.round=0;p.age=25;mentor.constater(S,[1,7])');
 assert.deepEqual(json(h,'S.mentoratSuivi.termines.map(t=>[t.motif,t.seances,t.saison,t.semaine])'),[['age',1,1,7]]);
 assert.deepEqual(json(h,'S.staffMentoring.assignments'),[]);
});
test('sans la marque, un départ ne clôt rien',()=>{
 const h=setup(),r=h.r;demarrer(h);semaine(h,1);
 r('var nativeAncienMentoratSuivi=true;S.staffCareer.people[0][0].clubId=null;S.round=2;S.trained=false;trainWeek()');
 assert.equal(json(h,'S.staffMentoring.assignments').length,1);assert.equal(json(h,'S.mentoratSuivi.termines').length,0);
});
test('ligne de journal sans la marque mentoratSuivi : rien n’est écrit, progression identique',()=>{
 const a=setup(),b=setup();b.r('var nativeAncienMentoratSuivi=true');
 for(const h of [a,b]){demarrer(h);h.r('for(let i=0;i<3;i++){S.round=i;developmentTraining(p,"normal",0)}');h.command('staff_mentor_remove',{staffId:'mentor:test'});}
 assert.equal(b.r('S.mentoratSuivi'),undefined);assert.ok(a.r('S.mentoratSuivi.termines.length')===1);
 assert.equal(a.r('delete S.mentoratSuivi;JSON.stringify(S)'),b.r('JSON.stringify(S)'),'hors suivi, même état');
});
test('la projection donne à l’écran âge, blessure, plan prioritaire et acquis en cours',()=>{
 const h=setup(),r=h.r;demarrer(h);r('p.injury=2;p.dev.specialization.xp=.2;CDYouthDevelopment.enable(S);CDYouthDevelopment.setPlan(S,p.id,"specialist","scrum")');
 const v=json(h,'mentor.project()'),j=v.players.find(x=>x.id===r('p.id'));
 assert.deepEqual([j.age,j.blesse,j.planPrioritaire,j.focus],[19,true,true,'scrum']);assert.equal(v.assignments[0].blesse,true);assert.equal(v.assignments[0].reason,'Plan individuel prioritaire');
});
test('les départs sont cherchés une fois par semaine d’entraînement, jamais à chaque joueur',()=>{
 // Chaque passe lit la marque de rejeu : une semaine complète de la ligue doit en lire une poignée, pas des milliers.
 const h=setup(),r=h.r;demarrer(h);r('var lectures=0;Object.defineProperty(globalThis,"nativeAncienMentoratSuivi",{configurable:true,get(){lectures++;return false;}})');
 const joueurs=r('S.clubs.reduce((n,c)=>n+c.players.length,0)');assert.ok(joueurs>200);
 r('S.trained=false;trainWeek();trainWeek()');
 assert.ok(r('lectures')>0&&r('lectures')<=12,'lectures : '+r('lectures')+' pour '+joueurs+' joueurs');
});
test('un duo sans aucune séance reste inscrit quand le mentor ou le jeune part',()=>{
 for(const [depart,motif] of [['S.staffCareer.people[0][0].clubId=null','mentor'],['S.development.academy=S.development.academy.filter(x=>x!==p)','jeune']]){
  const h=setup(),r=h.r;demarrer(h);r(depart+';S.trained=false;trainWeek()');
  assert.deepEqual(json(h,'S.mentoratSuivi.termines.map(t=>[t.motif,t.seances,t.evolution])'),[[motif,0,null]]);
 }
 const h=setup();demarrer(h);h.command('staff_mentor_remove',{staffId:'mentor:test'});
 assert.equal(json(h,'S.mentoratSuivi.termines').length,0,'libéré par le manager sans séance : rien');
});
