'use strict';
// Jugement du conseil après la dernière journée (décision de Léo, 29/12/2026, sévérité « équilibrée » de
// docs/renvois-manager-severite-20261229.md) : quatre places ou plus sous l'objectif ET confiance sous 40, le manager est renvoyé.
// Objectif tenu (champion compris), trois places de retard ou confiance de 40 : il reste. Une carrière créée sans la règle : rien.
// Ici, le seul jugement, sur un classement posé ; la vraie fin de saison et la suite de la carrière : tests/jugement-saison-suite.cjs.
const {test,after}=require('node:test'),assert=require('node:assert/strict');
const {context}=require('./monde-harness.cjs');
const D="nativeSystems.domain('renvoiManager')";
const c=context(4242,{club:29,selections:true,career:{detailedLeagues:[]},bridge:{dailyCalendar:true,mandatoryPress:false,renvoiManager:true,jugementSaison:true}});
after(()=>c.close());
const lire=code=>JSON.parse(c.run('JSON.stringify(('+code+')??null)'));
c.run("S.clubMail?.last||nativeSystems.domain('clubMail').recevoir(S,CDWorldCareer.calendarToday(S))");
const depart=c.checkpoint();
const LIGUES=lire('Object.keys(S.worldMode.leagues)');
// Saison finie pour l'avant-dernier de `ligue`, à `retard` places de l'objectif jugé par le conseil.
function finir(ligue,retard,trust,{statut=retard>0?'missed':'met',avant=''}={}){
 c.restore(depart);
 return lire(`(()=>{const t=CDWorldCareer.rows(S,'${ligue}'),place=t.length-1,id=t[place-1].clubId,fin=CDWorldCareer.sizing(S).maxRound;
  S.club=id;S.renvoi.club=id;S.trust=${trust};
  S.nativeBoardCalendar.objectives=[{id:'pres:'+S.season+':'+id+':rank',type:'rank',target:place-(${retard}),deadline:fin,weight:2,status:'${statut}'}];
  S.worldMode.week=S.round=fin;S.worldMode.day=0;S.phase='ended';${avant}
  ${D}.observe();return {id,place,taille:t.length,objectif:place-(${retard})};})()`);
}
const renvoye=()=>lire('S.national.role.club')===false;
const lettres=()=>lire("S.clubMail.mails.filter(m=>m.type.startsWith('renvoi_')).map(m=>m.type)");
const reste=()=>{assert.equal(renvoye(),false);assert.deepEqual(lettres(),[]);assert.deepEqual(lire('S.renvoi.renvois'),[]);};

test('seuils de la sévérité équilibrée',()=>assert.deepEqual((({placesRetard,confiance})=>[placesRetard,confiance])(require('../native/engine/renvoi-manager.json').finSaison),[4,40]));
for(const ligue of LIGUES)test('saison ratée en « '+ligue+' » : quatre places de retard et 39 de confiance, renvoyé, une seule fois',()=>{
 const x=finir(ligue,4,39);
 assert.equal(renvoye(),true);assert.deepEqual(lettres(),['renvoi_saison']);
 assert.deepEqual(lire('S.renvoi.renvois'),[{saison:1,semaine:lire('S.worldMode.week'),club:x.id,motif:'saison'}]);
 assert.equal(lire('S.renvoi.finSaison'),true,'la règle suit la carrière');
 c.run(`${D}.observe()`);assert.deepEqual(lettres(),['renvoi_saison']);
 assert.doesNotThrow(()=>c.run(`${D}.validate(S)`));
});
test('trois places de retard, confiance de 40, objectif tenu : il reste',()=>{
 finir('elite',3,5);reste();
 finir('elite',4,40);reste();
 finir('elite',9,40);reste();
 finir('elite',0,5);reste();
 finir('elite',-3,5);reste();
});
test('champion sans la première place de la saison régulière : objectif tenu, il reste',()=>{finir('elite',5,5,{statut:'met'});reste();});
test('arrivé depuis moins de dix semaines, conseil en mode détente, objectif fixé par le manager lui-même : il reste',()=>{
 finir('elite',6,10,{avant:'S.renvoi.depuis.semaine=fin-9;'});reste();
 finir('elite',6,10,{avant:'S.renvoi.depuis.semaine=fin-10;'});assert.equal(renvoye(),true);
 finir('elite',6,10,{avant:'S.renvoi.detente=true;'});reste();
 c.run(`S.renvoi.detente=false;${D}.observe()`);reste();
 finir('elite',6,10,{avant:"S.nativeBoardCalendar.objectives[0].id='moi';"});reste();
});
test('club monté la saison d’avant : même règle, sans indulgence ni sévérité de plus',()=>{
 const montee="S.season=2;S.renvoi.saison=2;S.nativeBoardCalendar.season=2;S.nativeBoardCalendar.objectives[0].division='elite';";
 finir('elite',2,28,{avant:montee});reste();
 finir('elite',4,28,{avant:montee});assert.equal(renvoye(),true);
});
test('carrière créée sans la règle : rien après la dernière journée, même très loin',()=>{finir('elite',9,0,{avant:'delete S.renvoi.finSaison;'});reste();});
// Places de retard et confiance finales du club joué, saison par saison (docs/bilan-trois-saisons-20261227.md ; la dix-huitième
// saison, déjà close par un renvoi en cours de saison, n'est pas jugée ici).
test('dix-sept saisons du bilan du 27/12 : 3 ratées sur 4 renvoyées, aucune moyenne, aucune réussie',()=>{
 const saisons=[[1,58],[2,56],[1,79],[5,21],[0,86],[5,44],[4,38],[-1,71],[-7,100],[-8,100],[2,28],[-3,76],[4,31],[-1,64],[-3,81],[1,45],[-3,76]],bilan={ratees:[0,0],moyennes:[0,0],reussies:[0,0]};
 for(const [retard,trust] of saisons){
  finir('accession',retard,trust);
  const b=bilan[retard>=3?'ratees':retard>=1?'moyennes':'reussies'];b[1]++;if(renvoye())b[0]++;
 }
 assert.deepEqual(bilan,{ratees:[3,4],moyennes:[0,5],reussies:[0,8]});
});
test('la lettre dit la place, l’objectif, le retard, la confiance et la suite, dans les trois formulations ; elle arrête « Continuer »',()=>{
 finir('elite',4,31);
 const id=lire("S.clubMail.mails.findLast(m=>m.type==='renvoi_saison').id");
 for(let f=0;f<3;f++){
  c.run(`S.clubMail.mails.find(m=>m.id==='${id}').f=${f}`);
  const m=lire("nativeSystems.domain('clubMail').project().mails").find(x=>x.id===id);
  assert.match(m.corps,/13e sur 14/);assert.match(m.corps,/la 9e place/);assert.match(m.corps,/4 places/);assert.match(m.corps,/31 sur 100/);assert.match(m.corps,/postuler|postes/);
  assert.doesNotMatch(m.sujet+m.corps,/[{}]|undefined|null/);assert.deepEqual(m.reponses,[]);
 }
 assert.ok(require('../native/engine/continuer-arrets.json').toujoursVus.types.includes('renvoi_saison'));
 assert.match(require('node:fs').readFileSync(require('node:path').join(__dirname,'../native/godot/ui/regle_courrier.gd'),'utf8'),/TOUJOURS_VUS := \[.*"renvoi_saison"/);
});
