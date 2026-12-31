'use strict';
// Le passé du manager compte (native/engine/passe-manager.cjs, marque de création passeManager) : chaque appui et chaque poids
// annoncés à l'écran sont réels, petits, et absents d'une carrière créée sans la règle ; première lettre, retrouvailles, presse.
const {test,after}=require('node:test'),assert=require('node:assert/strict');
const {context}=require('./monde-harness.cjs');
const D="nativeSystems.domain('passeManager')",CLUB=29;
const fiche={genre:'h',prenom:'Bastien',nom:'Orvalle',naissance:'1981-03-14',nation:'FRA',visage:{type:'banque',id:'manager-h15'},passe:'pro',poste:5,diplome:'confirme',rugby:'equilibre',caractere:'calme',clubCoeur:null};
const c=context(4242,{club:CLUB,selections:true,career:{detailedLeagues:[],manager:fiche},bridge:{dailyCalendar:true,mandatoryPress:false,renvoiManager:true,reputationParcours:true,passeManager:true}});
after(()=>c.close());
const lire=code=>JSON.parse(c.run('JSON.stringify(('+code+')??null)'));
c.run("S.clubMail?.last||nativeSystems.domain('clubMail').recevoir(S,CDWorldCareer.calendarToday(S))");
const depart=c.checkpoint();
const joueur=p=>['international','pro','amateur'].includes(p);
// Carrière de départ avec cette fiche ; `regle` faux : la même sans S.passeManager.
function avec(choix={},regle=true){
 c.restore(depart);const f={...fiche,...choix};f.poste=joueur(f.passe)?choix.poste??5:null;
 c.run('Object.assign(S.identiteManager,'+JSON.stringify(f)+');'+(regle?'':'delete S.passeManager;'));
}
const lettres=type=>lire("nativeSystems.domain('clubMail').project().mails").filter(m=>m.type===type);
// Réaction attendue moyenne de l'effectif pour un ton, sans imprévu.
const reaction=(ton,cond='true')=>lire(`(()=>{const l=S.clubs[S.club].players.filter(p=>${cond});return l.reduce((n,p)=>n+reactionAttendue(p,'${ton}','pre',{}),0)/l.length})()`);
const pres=(a,b,m)=>assert.ok(Math.abs(a-b)<1e-9,m+' : '+a+' au lieu de '+b);

test('sans la règle : rien n’est posé et aucun effet, quel que soit le passé',()=>{
 for(const passe of ['international','analyste','preparateur']){
  avec({passe,caractere:'passionne',rugby:'large',clubCoeur:30},false);
  assert.equal(c.run(D+'.observe()'),0);assert.equal(lire('S.passeManager'),null);assert.equal(lire(D+'.project()'),null);
  assert.deepEqual(lire(D+'.causerie(S.clubs[S.club].players[0],"calm",0,40)'),{ecart:0,usure:1});
  assert.equal(lire(D+'.banc(60,21)'),60);assert.equal(lire(D+'.lecture(S,21)'),1);assert.equal(lire(D+'.banDete(S,30)'),0);
  assert.equal(lire(D+'.question(S,{apres:true,serie:-3,rival:30})'),null);assert.equal(lire(D+'.supporters(S,50,40)'),40);
 }
});
test('causeries : le ton du caractère porte, le ton contraire moins ; il s’use moins vite',()=>{
 const tons={calme:['protective','furious'],passionne:['furious','calm'],methodique:['demanding','warm']};
 for(const [caractere,[bon,contre]] of Object.entries(tons)){
  avec({caractere},false);const a=reaction(bon),b=reaction(contre);
  avec({caractere});pres(reaction(bon),a+.25,caractere+' appui');pres(reaction(contre),b-.25,caractere+' poids');
  const use="S.pilotage={version:1,confiance:{},tons:['"+bon+"','"+bon+"']};";
  avec({caractere},false);c.run(use);const n=reaction(bon);avec({caractere});c.run(use);assert.ok(reaction(bon)>n+.25+.3,'usure plus lente');
 }
 avec({caractere:'franc'},false);const f=reaction('demanding');avec({caractere:'franc'});pres(reaction('demanding'),f,'franc : rien en causerie');
});
test('international : écouté au premier match seulement ; analyste : vestiaire réservé jusqu’à la confiance',()=>{
 const franc={caractere:'franc'};
 avec(franc,false);const n=reaction('calm');
 avec({...franc,passe:'international'});pres(reaction('calm'),n+.3,'première causerie');
 c.run("S.pilotage={version:1,confiance:{},tons:['warm','warm','warm']}");pres(reaction('calm'),n,'après le premier match');
 avec({...franc,passe:'analyste'});c.run("S.pilotage={version:1,confiance:Object.fromEntries(S.clubs[S.club].players.map(p=>[p.id,50])),tons:[]}");const bas=reaction('calm');
 c.run('delete S.passeManager');pres(bas,reaction('calm')-.2,'réserve');
 avec({...franc,passe:'analyste'});c.run("S.pilotage={version:1,confiance:Object.fromEntries(S.clubs[S.club].players.map(p=>[p.id,60])),tons:[]}");const haut=reaction('calm');
 c.run('delete S.passeManager');pres(haut,reaction('calm'),'confiance gagnée');
});
test('rugby défendu : les lignes concernées suivent jusqu’à la trêve, l’équilibre ne donne rien',()=>{
 const f={passe:'preparateur',caractere:'franc'};
 avec(f,false);const a=reaction('calm','p.fam>=7'),b=reaction('calm','p.fam<=4');
 avec({...f,rugby:'large'});pres(reaction('calm','p.fam>=7'),a+.2,'trois-quarts');pres(reaction('calm','p.fam<=4'),b,'avants');
 c.run('S.season=2');pres(reaction('calm','p.fam>=7'),a,'après la première saison');
 avec({...f,rugby:'equilibre'});pres(reaction('calm','p.fam>=7'),a,'équilibre');
});
test('pro : un entraîneur du championnat écrit, son plan est lu à coup sûr, son banc lit plus vite ; plus rien s’il part',()=>{
 avec({passe:'pro'});c.run(D+'.observe()');
 const p=lire(D+'.project()').contact,l=lettres('passe_lettre');
 assert.equal(l.length,1);assert.equal(p.sorte,'entraineur');assert.ok(l[0].expediteur.startsWith(p.nom));
 assert.equal(lire(`S.clubDirections.clubs[${p.club}].coach.name`),p.nom);assert.equal(lire(`CDWorldCareer.leagueId(S,${p.club})===CDWorldCareer.leagueId(S)`),true);
 assert.equal(lire(D+`.lecture(S,${p.club})`),0);assert.equal(lire(D+`.lecture(S,${p.club===1?2:1})`),1);
 assert.equal(lire(D+`.banc(60,${p.club})`),68);assert.equal(lire(D+`.banc(90,${p.club})`),90,'jamais moins bon');assert.equal(lire(D+`.banc(80,${p.club})`),85,'borné');
 c.run(D+'.observe()');assert.equal(lettres('passe_lettre').length,1,'une seule première lettre');
 c.run(`S.clubDirections.clubs[${p.club}].coach={id:null,name:'x',since:'1:3',traits:{panic:50,youth:50}}`);
 assert.equal(lire(D+'.project()').contact.club,null);assert.equal(lire(D+`.lecture(S,${p.club})`),1);assert.equal(lire(D+`.banc(60,${p.club})`),60);
});
test('première lettre : chaque passé, quelqu’un qui existe, quatre tournures au moins, aucune variable oubliée',()=>{
 const F=require('../native/engine/club-mail.json').types.passe_lettre.formulations;
 for(const passe of ['international','pro','amateur','formateur','preparateur','analyste']){
  assert.ok(F.filter(x=>x.passe===passe).length>=4,passe);const vus=new Set();
  for(let k=0;k<4;k++){
   avec({passe});if(k)c.run(`S.passeManager.tours={['passe_lettre_${passe}']:${k}}`);
   c.run(D+'.observe()');const [l]=lettres('passe_lettre');assert.ok(l,passe+' : lettre');
   assert.doesNotMatch(l.sujet+l.corps+l.expediteur,/[{}]|undefined|null/);vus.add(l.sujet);
   const nom=lire(D+'.project()').contact.nom;
   assert.ok(lire(`S.clubs.some(x=>x.players.some(p=>p.name===${JSON.stringify(nom)}))||S.staffCareer.people.flat().some(p=>p.name===${JSON.stringify(nom)})`),nom);
  }
  assert.equal(vus.size,4,passe+' : les quatre tournures servent');
  c.run(D+'.validate(S)');
 }
});
test('entretiens : amateur testé par les cadres une fois, formateur écouté des jeunes, franc jugé sur sa parole',()=>{
 const e=x=>lire(D+'.entretien(S,'+JSON.stringify(x)+')');
 avec({passe:'amateur'});assert.equal(e({nature:'ecoute',rang:'cadre',connu:false,joueur:{age:30}}),-1);assert.equal(e({nature:'ecoute',rang:'cadre',connu:true,joueur:{age:30}}),0);assert.equal(e({nature:'ecoute',rang:'groupe',connu:false,joueur:{age:25}}),0);
 avec({passe:'formateur'});assert.equal(e({nature:'ecoute',rang:'jeune',connu:false,joueur:{age:20}}),1);assert.equal(e({nature:'ecoute',rang:'jeune',connu:false,joueur:{age:24}}),0);
 avec({caractere:'franc'});assert.equal(e({nature:'franchise',rang:'groupe',connu:true,joueur:{age:25}}),1);assert.equal(lire(D+'.paroleRompue(S)'),1);
 // Jusque dans la vraie réaction du joueur.
 const r=()=>lire("(()=>{const p=S.clubs[S.club].players.find(x=>x.age<=20)||S.clubs[S.club].players[0];p.age=20;return nativeSystems.domain('conversations').reaction({trait:'Loyal',sujet:'normal',rang:'groupe',tours:[],playerId:p.id},'ecoute',p,S,'cle')})()");
 avec({passe:'formateur'},false);const n=r();avec({passe:'formateur'});assert.equal(r(),Math.min(5,n+1));
});
test('préparateur : fatigue signalée plus tôt, préparateur en place susceptible ; formateur et poste : un match de patience en moins',()=>{
 avec({passe:'preparateur'});assert.deepEqual(lire(D+'.charge(S)'),{fatigue:4,condition:4});assert.equal(lire(D+".entretienStaff(S,'fitness','exigence')"),-1);assert.equal(lire(D+".entretienStaff(S,'medical','exigence')"),0);assert.equal(lire(D+".entretienStaff(S,'fitness','ecoute')"),0);
 avec({passe:'formateur'});assert.equal(lire(D+'.patience(S,{age:29,fam:3})'),1);assert.equal(lire(D+'.patience(S,{age:25,fam:3})'),0);
 avec({passe:'pro',poste:5});assert.equal(lire(D+'.patience(S,{age:25,fam:5})'),1);assert.equal(lire(D+'.patience(S,{age:35,fam:4})'),0);
});
test('poste : le premier rapport sur un joueur du poste suffit',()=>{
 const etage=fam=>lire(`(()=>{const p=S.clubs.find(x=>x.id!==S.club).players.find(x=>x.fam===${fam});nativeKnowledge.observe(S,nativeKnowledge.before(S),'x',{});
  const avant=nativeKnowledge.before(S);(S.manager??={}).reports=[{mission:'m1',playerId:p.id,note:p.rating,potential:p.rating,season:1,week:0},...(S.manager.reports||[])];
  nativeKnowledge.observe(S,avant,'x',{});return S.playerKnowledge.records.flat().find(r=>r[0]===p.id)?.[1]})()`);
 avec({poste:5});assert.equal(etage(5),'deep');avec({poste:5});assert.equal(etage(7),'observed');avec({poste:5},false);assert.equal(etage(5),'observed');
});
test('presse : l’international questionné dès deux défaites, le club de cœur, le rugby annoncé ; trois scènes au plus',()=>{
 const q=o=>lire(D+'.question(S,'+JSON.stringify(o)+')');
 avec({passe:'international'});assert.equal(lire(D+'.convoque(S,-2,4)'),true);assert.equal(lire(D+'.convoque(S,-1,4)'),false);
 const a=q({apres:true,serie:-2,rival:4});assert.equal(a.cle,'etiquette');assert.equal(a.reponses.length,5);assert.doesNotMatch(JSON.stringify(a),/\{\w+\}|undefined/);
 c.run(D+".questionPosee(S,'etiquette')");assert.equal(q({apres:true,serie:-2,rival:4}),null,'une fois par saison');
 c.run('S.season=2');const b=q({apres:true,serie:-3,rival:4});assert.notEqual(b.question,a.question,'autre tournure');
 avec({clubCoeur:4});assert.equal(lire(D+'.convoque(S,1,4)'),true);assert.equal(q({apres:true,serie:1,rival:4}).cle,'coeur');assert.equal(q({apres:true,serie:1,rival:5}),null);
 avec({rugby:'large'});c.run("S.passeManager.jeu.n={occupation:5,large:1}");const r=q({serie:0});assert.equal(r.cle,'rugby');assert.match(r.question,/large/);
 c.run("S.passeManager.jeu.n={occupation:3,large:4}");assert.equal(q({serie:0}),null,'rien si c’est faux');
 c.run("S.passeManager.jeu.n={occupation:6};S.passeManager.scenes=[1,2,3].map(n=>({saison:1,cle:'x'+n}))");assert.equal(q({serie:0}),null,'trois scènes au plus');
 avec({passe:'amateur'});assert.equal(lire(D+'.supporters(S,50,44)'),47);assert.equal(lire(D+'.supporters(S,50,53)'),53);
 // Quelques points par saison au plus, puis comme tout le monde ; la saison d'après repart de zéro.
 c.run('for(let i=0;i<20;i++)'+D+'.supporters(S,50,44)');assert.equal(lire("S.passeManager.tours['supporters-'+S.season]"),8);assert.equal(lire(D+'.supporters(S,50,44)'),44);
 avec({clubCoeur:CLUB});c.run('S.passeManager.tours={}');assert.equal(lire(D+'.supporters(S,50,53)'),54);assert.equal(lire(D+'.supporters(S,50,44)'),44);
});
test('matchs : style joué compté une fois, défaite contre le club de cœur ressentie, club de cœur en tête l’été',()=>{
 avec({clubCoeur:4});
 c.run("S.tactic='large';S.pressRelations=S.pressRelations||{fanTrust:50};S.pressRelations.fanTrust=50;S.history=[{season:1,week:1,fixtureId:'f1',pair:[S.club,4],score:[10,20]}]");
 c.run(D+'.observe();'+D+'.observe()');assert.equal(lire('S.pressRelations.fanTrust'),47);assert.deepEqual(lire('S.passeManager.jeu.n'),{large:1});
 c.run("S.history.push({season:1,week:2,fixtureId:'f2',pair:[5,S.club],score:[30,3]});"+D+'.observe()');assert.equal(lire('S.pressRelations.fanTrust'),47);assert.deepEqual(lire('S.passeManager.jeu.n'),{large:2});
 assert.equal(lire(D+'.banDete(S,4)'),30);assert.equal(lire(D+'.banDete(S,5)'),0);
});
test('veille de match : retrouvailles et club de cœur, une lettre chacun par saison',()=>{
 const veille=rival=>c.run(`(()=>{const f=CDWorldCareer.fixtures(S)[0]||(S.round=S.worldMode.week=1,CDWorldCareer.fixtures(S)[0]),d=new Date(CDWorldCareer.calendarToday(S)+'T12:00:00Z');d.setUTCDate(d.getUTCDate()+1);f.date=d.toISOString().slice(0,10);f.homeId=S.club;f.awayId=${rival};})();${D}.observe()`);
 avec({passe:'pro'});c.run(D+'.observe()');const club=lire(D+'.project()').contact.club;veille(club);veille(club);
 assert.equal(lettres('passe_retrouvailles').length,1);assert.doesNotMatch(JSON.stringify(lettres('passe_retrouvailles')),/\{contact|\{club/);
 avec({passe:'preparateur',clubCoeur:4});c.run(D+'.observe()');veille(4);assert.equal(lettres('coeur_veille').length,1);assert.ok(lettres('coeur_veille')[0].expediteur.startsWith('Gabi'));
 assert.equal(lire('S.passeManager.scenes').length,2);c.run(D+'.validate(S)');
});
test('genre et nationalité ne changent aucun effet',()=>{
 const effets=()=>lire(`[${['calm','demanding','warm','furious','protective','assertive'].map(t=>D+".causerie(S.clubs[S.club].players[0],'"+t+"',0,40)").join()},${D}.charge(S),${D}.lecture(S,4),${D}.patience(S,{age:30,fam:5})]`);
 for(const passe of ['international','analyste','amateur']){avec({passe});const a=effets();avec({passe,genre:'f',nation:'NZL'});assert.deepEqual(effets(),a);}
});
