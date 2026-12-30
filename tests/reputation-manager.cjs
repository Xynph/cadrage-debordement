'use strict';
// Réputation nourrie par le parcours (native/engine/reputation-manager.cjs, marque de création reputationParcours) : faits d'une
// saison finie, poids qui s'efface, renvoi, lettre d'un club après une belle saison, carrière créée sans la règle inchangée.
const {test,after}=require('node:test'),assert=require('node:assert/strict');
const {context}=require('./monde-harness.cjs');
const D="nativeSystems.domain('reputationManager')";
const c=context(4242,{club:29,selections:true,career:{detailedLeagues:[]},bridge:{dailyCalendar:true,mandatoryPress:false,renvoiManager:true,jugementSaison:true,reputationParcours:true}});
after(()=>c.close());
const lire=code=>JSON.parse(c.run('JSON.stringify(('+code+')??null)'));
c.run("S.clubMail?.last||nativeSystems.domain('clubMail').recevoir(S,CDWorldCareer.calendarToday(S))");
const depart=c.checkpoint();
// Saison finie pour le club classé `place` dans `ligue`, objectif à `but`.
function finir(ligue,place,but,avant='',saison=1){
 return lire(`(()=>{const t=CDWorldCareer.rows(S,'${ligue}'),id=t[${place}-1].clubId,fin=CDWorldCareer.sizing(S).maxRound;
  S.season=${saison};S.club=id;S.renvoi.club=id;S.renvoi.saison=${saison};S.renvoi.depuis={saison:1,semaine:0};S.trust=80;
  S.nativeBoardCalendar.season=${saison};S.nativeBoardCalendar.objectives=[{id:'pres:'+S.season+':'+id+':rank',type:'rank',target:${but},deadline:fin,weight:2,status:'${place<=but?'met':'missed'}'}];
  S.worldMode.week=S.round=fin;S.worldMode.day=0;S.phase='ended';${avant}
  ${D}.observe();${D}.observe();${D}.inviter();${D}.inviter();${D}.validate(S);return {id,taille:t.length,p:S.parcoursManager};})()`);
}
const faits=x=>x.p.saisons.at(-1).faits;
const lettres=()=>lire("S.clubMail.mails.filter(m=>m.type==='banc_ete')");

test('au départ : même réputation avec et sans la règle',()=>{
 c.restore(depart);const avec=lire('managerMobilityProfile()');c.run('delete S.parcoursManager');assert.equal(lire('managerMobilityProfile()'),avec);
});
test('faits d’une saison : titre, dépassé, maintien, rien pour une saison moyenne ; notée une seule fois',()=>{
 c.restore(depart);let x=finir('elite',2,1,"S.worldMode.leagues.elite.champion=id;");assert.deepEqual(faits(x),['titre']);assert.equal(x.p.saisons.length,1);
 c.restore(depart);assert.deepEqual(faits(finir('elite',4,7)),['depasse']);
 c.restore(depart);assert.deepEqual(faits(finir('elite',9,5)),[],'objectif manqué : déjà payé par la confiance et le classement');
 c.restore(depart);assert.deepEqual(faits(finir('elite',11,11)),['maintien']);
 c.restore(depart);assert.deepEqual(faits(finir('elite',8,8)),[]);
 c.restore(depart);assert.deepEqual(faits(finir('accession',1,4,"S.worldMode.leagues.accession.champion=id;S.worldMode.movement={elite:[id],accession:[]};")),['titre_d2','montee','depasse']);
});
test('arrivé depuis moins de dix semaines : la saison n’est ni sa gloire ni sa faute',()=>{
 c.restore(depart);assert.deepEqual(finir('elite',9,5,'S.renvoi.depuis.semaine=fin-3;').p.saisons,[]);
});
test('le titre compte tout de suite, puis s’efface un peu chaque saison ; bornes tenues',()=>{
 c.restore(depart);finir('elite',6,1,"S.worldMode.leagues.elite.champion=id;");
 const suite=[0,1,2,5,10].map(n=>{c.run('S.season='+(1+n));return lire(D+'.parcours(S)');});
 assert.deepEqual(suite,[5,4,4,2,1]);
 c.run("S.season=12;S.parcoursManager.saisons=Array.from({length:12},(_,i)=>({saison:i+1,club:0,faits:['titre','europe'],points:[5,5]}))");assert.equal(lire(D+'.parcours(S)'),12);
 c.run("S.parcoursManager.saisons=[];S.renvoi.renvois=[1,2,3,4,5,6,6,6,6].map(n=>({saison:6+n,semaine:20,club:0,motif:'confiance'}))");assert.equal(lire(D+'.parcours(S)'),-12);
});
test('renvoi : la réputation gardée sans club baisse, une seule fois ; le palmarès reste',()=>{
 c.restore(depart);c.run("S.season=2;S.renvoi.saison=2;S.parcoursManager.saisons=[{saison:1,club:S.club,faits:['titre'],points:[5]}]");
 const avant=lire('managerMobilityProfile()');c.run("nativeSystems.domain('renvoiManager').renvoyer('confiance')");
 assert.equal(lire('managerMobilityProfile()'),avant-3);assert.equal(lire('S.national.reputationGardee'),avant-3);
 assert.equal(lire(D+'.parcours(S)'),1,'4,25 pour le titre, 3 pour le renvoi');
});
test('belle saison : une lettre au plus, d’un club plus coté qui accepte vraiment ; candidature ouverte',()=>{
 let ecrites=0;
 for(let saison=1;saison<=10;saison++){
  c.restore(depart);const x=finir('accession',2,6,'',saison),l=lettres();assert.ok(l.length<=1);assert.equal(x.p.ete,saison);if(!l.length)continue;
  ecrites++;assert.equal(l[0].status,'info');assert.deepEqual(x.p.lettres,[{saison,club:l[0].club}]);
  assert.ok(lire(`worldClub(${l[0].club}).reputation-worldClub(S.club).reputation`)>=3);
  assert.equal(lire(`managerMobilityDecision(${l[0].club}).accepted`),true);
  assert.notEqual(lire(`S.worldMode.leagues[CDWorldCareer.leagueId(S,${l[0].club})].champion`),l[0].club,'un champion ne cherche pas de manager');
  assert.equal(c.run(`managerMobilityApply(${l[0].club})`),true);
  const vue=lire("nativeSystems.domain('clubMail').project().mails").find(m=>m.type==='banc_ete');
  assert.doesNotMatch(vue.sujet+vue.corps,/[{}]|undefined|null/);
 }
 console.log('LETTRES',ecrites,'étés sur 10');assert.ok(ecrites>=3&&ecrites<=9);
 c.restore(depart);finir('elite',8,8);assert.deepEqual(lettres(),[],'saison moyenne : personne n’écrit');
});
test('lettres : tournures à la suite, aucune reprise avant les cinq autres, jamais deux étés le même club',()=>{
 c.restore(depart);c.run('nativeReputationReglages.lettre.chance=100');
 for(let saison=1;saison<=14;saison++)finir('accession',2,6,'',saison);
 const l=lettres(),f=l.map(m=>m.f),clubs=l.map(m=>m.club);c.run('nativeReputationReglages.lettre.chance=60');
 const ecart=v=>v.reduce((m,x,i)=>{const j=i?v.lastIndexOf(x,i-1):-1;return j<0?m:Math.min(m,i-j);},99);
 const textes=new Set(lire("nativeSystems.domain('clubMail').project().mails").filter(m=>m.type==='banc_ete').map(m=>m.sujet+m.corps));
 if(process.env.CD_VOIR_LETTRES)console.log([...textes].join('\n----\n'));
 console.log('LETTRES_VARIETE',JSON.stringify({total:l.length,tournures:new Set(f).size,textes:textes.size,ecartTournure:ecart(f),ecartClub:ecart(clubs)}));
 assert.ok(l.length>=8);assert.equal(ecart(f),6);assert.ok(ecart(clubs)>=5);assert.equal(textes.size,l.length);
});
test('carrière créée sans la règle : rien n’est noté, aucune lettre, réputation d’avant',()=>{
 c.restore(depart);c.run('delete S.parcoursManager');
 lire(`(()=>{S.phase='ended';${D}.observe();${D}.inviter();return [S.parcoursManager]})()`);
 assert.equal(c.run('S.parcoursManager===undefined'),true);assert.deepEqual(lettres(),[]);assert.equal(lire(D+'.project()').parcours,null);
});
test('mots de l’échelle : du plus bas au plus haut, accordés',()=>{
 assert.deepEqual([0,42,58,72,84,94].map(v=>c.run(`${D}.mot(${v},{})`)),['Méconnu','Apprécié','Reconnu','Réputé','Renommé','Élite']);
 assert.equal(c.run(`${D}.mot(75,{identiteManager:{genre:'f'}})`),'Réputée');
});
