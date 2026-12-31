'use strict';
// Attributs du manager (native/engine/attributs-manager.cjs, marque de création attributsManager) : même total pour tous les passés,
// dix = le jeu d'avant, chaque attribut a un effet borné dans les deux sens, hausses par les actes et les diplômes, jamais de baisse.
const {test,after}=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const {context}=require('./monde-harness.cjs');
const D="nativeSystems.domain('attributsManager')",R=require('../native/engine/attributs-manager.json'),I=require('../native/engine/identite-manager.cjs');
const LISTE=R.groupes.flatMap(([,l])=>l);
const fiche={genre:'h',prenom:'Bastien',nom:'Orvalle',naissance:'1981-03-14',nation:'FRA',visage:{type:'banque',id:'manager-h15'},passe:'pro',poste:5,diplome:'confirme',rugby:'equilibre',caractere:'calme',clubCoeur:null};
const c=context(4242,{club:29,selections:true,career:{detailedLeagues:[],manager:fiche},bridge:{dailyCalendar:true,mandatoryPress:false,renvoiManager:true,passeManager:true,diplomesManager:true,attributsManager:true}});
after(()=>c.close());
const lire=code=>JSON.parse(c.run('JSON.stringify(('+code+')??null)'));
c.run("S.clubMail?.last||nativeSystems.domain('clubMail').recevoir(S,CDWorldCareer.calendarToday(S))");
const depart=c.checkpoint();
// Carrière où tout vaut dix, sauf `v`.
function avec(v={}){c.restore(depart);c.run(`for(const k in S.attributsManager.valeurs)S.attributsManager.valeurs[k]=S.attributsManager.depart[k]=10;Object.assign(S.attributsManager.valeurs,${JSON.stringify(v)});Object.assign(S.attributsManager.depart,${JSON.stringify(v)})`);}
const sans=()=>{c.restore(depart);c.run('delete S.attributsManager');};
const lettres=type=>lire("nativeSystems.domain('clubMail').project().mails").filter(m=>m.type===type);
const somme=o=>Object.values(o).reduce((a,b)=>a+b,0);

test('réglages : dix-sept attributs nommés, un effet et une raison chacun ; copie de l’écran identique',()=>{
 assert.equal(LISTE.length,17);for(const k of LISTE)for(const t of ['noms','pas','effets','raisons'])assert.ok(R[t][k]!==undefined,t+' '+k);
 assert.equal(fs.readFileSync(path.join(__dirname,'../native/godot/ui/immersive08/attributs_manager.json'),'utf8'),fs.readFileSync(path.join(__dirname,'../native/engine/attributs-manager.json'),'utf8'));
 for(const t of ['passe','poste','rugby','caractere'])for(const [k,o] of Object.entries(R[t]))assert.equal(somme(o),0,t+' '+k);
});
test('départ : même total pour tous les passés, postes, rugbys et caractères ; seul le diplôme le change ; rien du genre',()=>{
 const total=new Set(),profils=new Set();
 for(const passe of I.PASSES)for(const poste of I.PASSES_JOUEUR.includes(passe)?[1,2,3,4,5,6,7,8,9]:[null])for(const rugby of I.RUGBY)for(const caractere of I.CARACTERES){
  const p=lire(`${D}.profil(${JSON.stringify({passe,poste,rugby,caractere,diplome:'confirme'})})`);total.add(somme(p));profils.add(JSON.stringify(p));
  assert.ok(Math.max(...Object.values(p))<=16&&Math.min(...Object.values(p))>=1);
 }
 assert.deepEqual([...total],[170]);assert.ok(profils.size>300,'profils contrastés');
 const t=I.DIPLOMES.map(diplome=>somme(lire(`${D}.profil(${JSON.stringify({...fiche,diplome})})`)));assert.deepEqual(t,[158,170,182,194]);
 assert.deepEqual(lire(`${D}.profil(${JSON.stringify({...fiche,genre:'f',nation:'NZL'})})`),lire(`${D}.profil(${JSON.stringify(fiche)})`));
});
// Chaque effet lu sur le vrai système : [attribut, mesure, sens (+1 : monte avec la note), écart le plus grand permis].
const p0="S.clubs[S.club].players.find(p=>p.fam<=3&&p.age>22&&!p.injury)",p1="S.clubs[S.club].players.find(p=>p.fam>=7&&p.age>22&&!p.injury)",jeune="(S.clubs[S.club].players.find(p=>p.age<=21)||Object.assign(S.clubs[S.club].players[3],{age:21}))";
const prog=p=>`${D}.progression(S,${p},S.club)`,moyenne=f=>`(()=>{let n=0;for(let k=0;k<400;k++)n+=${f};return n/400})()`;
const CAS=[['attaque',prog(p1),1,.05],['defense',prog(p1),1,.05],['conquete',prog(p0),1,.05],['pied',prog(p1),1,.05],['technique',"(globalThis.nativeProgrammeEffets={season:S.season,round:S.round,seances:[{kind:'skills',label:'Passes'}]},"+prog(p1)+')',1,.05],['physique',prog(p0),1,.05],
 ['tactique',D+'.preparation(S,S.club,.8)',1,.1],['jeunes',prog(jeune),1,.07],['discipline',D+'.penalites(S,S.club)',-1,.09],['adaptation',D+'.causerie(S).ecart',1,.16],['motivation',D+'.causerie(S).usure',-1,.31],
 ['gestion',moyenne(D+".entretien(S,'k'+k)"),1,.9],['niveau',moyenne(D+".rapport(S,'j'+k)"),1,.6],['potentiel',D+'.potentiel(S,5)',-1,4],['staff',D+'.avisStaff(S,4)',-1,3],['negociation',D+'.agent(S)',-1,.16]];
test('chaque attribut agit dans les deux sens, borné ; à dix, exactement comme sans la règle',()=>{
 for(const [k,mesure,sens,max] of CAS){
  sans();const n=lire(mesure);avec();assert.equal(lire(mesure),n,k+' : dix est neutre');
  avec({[k]:20});const h=lire(mesure);avec({[k]:1});const b=lire(mesure);
  assert.ok((h-n)*sens>0,k+' : 20 aide ('+n+' → '+h+')');assert.ok((b-n)*sens<0,k+' : 1 gêne ('+n+' → '+b+')');assert.ok(Math.abs(h-n)<=max&&Math.abs(b-n)<=max,k+' : borné');
  c.run('delete globalThis.nativeProgrammeEffets');
 }
 // Détermination : moral après une défaite.
 const moral=v=>{avec({determination:v});c.run("S.morale=60;S.history=[{season:1,week:1,fixtureId:'f1',pair:[S.club,4],score:[10,20]}];"+D+'.observe()');return lire('S.morale');};
 assert.deepEqual([moral(20),moral(10),moral(1)],[62,60,59]);
 assert.equal(CAS.length+1,17);
});
test('à dix partout : agents, avis, fourchettes, réactions identiques à une carrière sans attributs',()=>{
 const tout=()=>c.run(`JSON.stringify([S.clubs[S.club].players.map(p=>['calm','demanding','furious'].map(t=>reactionAttendue(p,t,'pre',{}))),nativeKnowledge.visibility(S),nativeSystems.domain('staffNegociation').project()])`);
 sans();const a=tout();avec();assert.equal(tout(),a);
});
test('progression : des actes vrais, une raison, quatre hausses par saison, plafond du diplôme, jamais de baisse',()=>{
 avec();c.run(`S.lineup=[];S.reserves=[]`);
 const st=(w,p)=>({possession:p,territory:p,scrums:8,scrumsWon:w,lineouts:10,lineoutsWon:w,penalties:12-w,yellows:0,conversions:2,conversionAttempts:2,goalAttempts:3,goals:3});
 for(let k=1;k<=12;k++)c.run(`S.history.push({season:1,week:${k},fixtureId:'m${k}',pair:[S.club,${k<4?k:k+30}],score:[30,10],tries:[4,1],stats:[${JSON.stringify(st(8,50))},${JSON.stringify(st(4,40))}]});${D}.observe();${D}.observe()`);
 const h=lire('S.attributsManager.hausses');assert.equal(h.length,4,'quatre au plus');assert.equal(new Set(h.map(x=>x.attribut)).size,4);
 const l=lettres('attribut_hausse');assert.ok(l.length>=1);for(const x of l)assert.doesNotMatch(x.sujet+x.corps,/[{}]|undefined/);
 const v=lire('S.attributsManager.valeurs');for(const k of LISTE)assert.ok(v[k]>=10);assert.equal(somme(v),174);c.run(D+'.validate(S)');
 avec({conquete:16});c.run('S.attributsManager.actes.conquete=60;'+D+'.observe()');assert.equal(lire('S.attributsManager.valeurs.conquete'),16,'plafond du diplôme national');
});
test('diplôme obtenu : un point dans douze domaines, une lettre, plafond relevé ; le bonus d’entraînement ne compte pas deux fois',()=>{
 avec();c.run("Object.assign(S.diplomesManager,{niveau:'avance',obtenus:[{niveau:'avance',date:'2027-01-05',saison:1,club:29}]});"+D+'.observe();'+D+'.observe()');
 assert.equal(somme(lire('S.attributsManager.valeurs')),182);assert.equal(lire(D+'.project()').plafond,18);assert.equal(lettres('attribut_diplome').length,1);assert.doesNotMatch(JSON.stringify(lettres('attribut_diplome')[0].corps),/\{\w/);
 assert.equal(lire("nativeSystems.domain('diplomesManager').progression(S,'2026-10-19')"),0);
});
test('fiche : l’effet écrit suit la valeur ; sans la règle, rien',()=>{
 avec({motivation:20,negociation:4,potentiel:18});const e=lire(D+'.project()').effets;assert.match(e.motivation,/−30 %/);assert.match(e.negociation,/\+9 %/);assert.match(e.potentiel,/−2 points/);assert.match(e.attaque,/: 0 %/);
 sans();assert.equal(lire(D+'.project()'),null);assert.equal(c.run(D+'.observe()'),0);
});
