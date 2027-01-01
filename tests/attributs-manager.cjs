'use strict';
// Attributs du manager (native/engine/attributs-manager.cjs, marque de création attributsManager) : même total pour tous les passés,
// dix = le jeu d'avant, chaque attribut a un effet borné dans les deux sens, hausses par les actes et les diplômes, jamais de baisse.
const {test,after}=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const {context}=require('./monde-harness.cjs');
const D="nativeSystems.domain('attributsManager')",R=require('../native/engine/attributs-manager.json'),I=require('../native/engine/identite-manager.cjs');
const G=require('../native/engine/attributs-staff.json').attributs,GRILLE=G.map(a=>a[0]),LISTE=GRILLE.filter(k=>!R.sansEffet.includes(k));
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
const somme=o=>Object.entries(o).reduce((a,[k,b])=>R.sansEffet.includes(k)?a:a+b,0);

test('réglages : la grille commune, dix-sept attributs avec un effet et une raison, deux sans ; copie de l’écran identique',()=>{
 assert.equal(LISTE.length,17);for(const k of GRILLE)assert.ok(R.effets[k],k);for(const k of LISTE)assert.ok(R.raisons[k]&&(R.pas[k]||R.mots[k]),k);
 assert.equal(fs.readFileSync(path.join(__dirname,'../native/godot/ui/immersive08/attributs_manager.json'),'utf8'),fs.readFileSync(path.join(__dirname,'../native/engine/attributs-manager.json'),'utf8'));
 for(const t of ['passe','poste','rugby','caractere'])for(const [k,o] of Object.entries(R[t]))assert.equal(somme(o),0,t+' '+k);
});
test('départ : même total pour tous les passés, postes, rugbys et caractères ; seul le diplôme le change ; rien du genre',()=>{
 const total=new Set(),profils=new Set();
 for(const passe of I.PASSES)for(const poste of I.PASSES_JOUEUR.includes(passe)?[1,2,3,4,5,6,7,8,9]:[null])for(const rugby of I.RUGBY)for(const caractere of I.CARACTERES){
  const p=lire(`${D}.profil(${JSON.stringify({passe,poste,rugby,caractere,diplome:'confirme'})})`);total.add(somme(p));profils.add(JSON.stringify(p));
  assert.ok(Math.max(...Object.values(p))<=16&&Math.min(...Object.values(p))>=3);assert.equal(Object.keys(p).length,19);
 }
 assert.deepEqual([...total],[160]);assert.ok(profils.size>300,'profils contrastés');
 const t=I.DIPLOMES.map(diplome=>somme(lire(`${D}.profil(${JSON.stringify({...fiche,diplome})})`)));assert.deepEqual(t,[153,160,167,174]);
 assert.deepEqual(lire(`${D}.profil(${JSON.stringify({...fiche,genre:'f',nation:'NZL'})})`),lire(`${D}.profil(${JSON.stringify(fiche)})`));
});
// Chaque effet lu sur le vrai système : [attribut, mesure, sens (+1 : monte avec la note), écart le plus grand permis].
const jeune="Object.assign({},S.clubs[S.club].players[3],{age:20})",moyenne=f=>`(()=>{let n=0;for(let k=0;k<400;k++)n+=${f};return n/400})()`;
const semaine=(kind,label)=>`(()=>{globalThis.nativeProgrammeEffets={season:S.season,round:S.round,seances:[{kind:'${kind}',label:'${label}'}]};const r=nativeSystems.domain('attributsStaff').progression(S,S.club);return r.avants+r.arrieres})()`;
const nouveau="confianceManager('jamais-entendu')";
const CAS=[['attaque',semaine('skills','Lancements'),1,3],['defense',semaine('skills','Plaquage'),1,3],['conquete',semaine('team','Mêlée'),1,3],['pied',semaine('kicking','Jeu au pied'),1,3],['technique',semaine('skills','Passes'),1,3],['physique',semaine('strength','Force'),1,3],
 ['tactique',D+'.lecture(S)',-1,.201],['jeunes',D+`.jeunes(S,${jeune})`,1,2],['discipline',D+".causerie(S,'demanding').usure",-1,.151],['adaptation',nouveau,1,3],['motivation',D+".causerie(S,'calm').ecart",1,.251],
 ['gestion',D+'.patience(S)',-1,1],['niveau',moyenne(D+".rapport(S,'j'+k)"),1,.4],['jugeStaff',D+'.avisStaff(S,4)',-1,1],['nego',D+'.agent(S)',-1,.11]];
test('chaque attribut agit dans les deux sens, borné ; à dix, exactement comme sans la règle',()=>{
 for(const [k,mesure,sens,max] of CAS){
  sans();const n=lire(mesure);avec();assert.equal(lire(mesure),n,k+' : dix est neutre');
  avec({[k]:20});const h=lire(mesure);avec({[k]:1});const b=lire(mesure);
  assert.ok((h-n)*sens>0,k+' : 20 aide ('+n+' → '+h+')');assert.ok((b-n)*sens<0,k+' : 1 gêne ('+n+' → '+b+')');assert.ok(Math.abs(h-n)<=max&&Math.abs(b-n)<=max,k+' : borné');
  c.run('delete globalThis.nativeProgrammeEffets');
 }
 // Détermination : moral après une défaite.
 const moral=v=>{avec({determination:v});c.run("S.morale=60;S.history=[{season:1,week:1,fixtureId:'f1',pair:[S.club,4],score:[10,20]}];"+D+'.observe()');return lire('S.morale');};
 assert.equal(moral(10),60);assert.ok([60,61].includes(moral(20))&&[59,60].includes(moral(1)));
 // Potentiel : fourchette d'un des nôtres, un point plus serrée ou plus large.
 const large=v=>{avec({potentiel:v});return lire("(()=>{const r=nativeKnowledge.visibility(S)[S.clubs[S.club].players[0].id].potentialRange;return r.max-r.min})()");};
 assert.deepEqual([large(20),large(10),large(1)],[3,4,5]);
 assert.equal(CAS.length+2,17);
});
test('à dix partout : agents, avis, fourchettes, réactions identiques à une carrière sans attributs',()=>{
 const tout=()=>c.run(`JSON.stringify([S.clubs[S.club].players.map(p=>['calm','demanding','furious'].map(t=>reactionAttendue(p,t,'pre',{}))),nativeKnowledge.visibility(S),nativeSystems.domain('staffNegociation').project()])`);
 sans();const a=tout();avec();assert.equal(tout(),a);
});
test('progression : des actes vrais, une raison, trois hausses par saison, plafond du diplôme, jamais de baisse',()=>{
 avec();c.run(`S.lineup=[];S.reserves=[]`);
 const st=(w,p)=>({possession:p,territory:p,scrums:8,scrumsWon:w,lineouts:10,lineoutsWon:w,penalties:12-w,yellows:0,conversions:2,conversionAttempts:2,goalAttempts:3,goals:3});
 for(let k=1;k<=12;k++)c.run(`S.history.push({season:1,week:${k},fixtureId:'m${k}',pair:[S.club,${k<4?k:k+30}],score:[30,10],tries:[4,1],stats:[${JSON.stringify(st(8,50))},${JSON.stringify(st(4,40))}]});${D}.observe();${D}.observe()`);
 const h=lire('S.attributsManager.hausses');assert.equal(h.length,3,'trois au plus');assert.equal(new Set(h.map(x=>x.attribut)).size,3);
 const l=lettres('attribut_hausse');assert.ok(l.length>=1);for(const x of l)assert.doesNotMatch(x.sujet+x.corps,/[{}]|undefined/);
 const v=lire('S.attributsManager.valeurs');for(const k of LISTE)assert.ok(v[k]>=10);assert.equal(somme(v),173);c.run(D+'.validate(S)');
 avec({conquete:16});c.run('S.attributsManager.actes.conquete=60;'+D+'.observe()');assert.equal(lire('S.attributsManager.valeurs.conquete'),16,'plafond du diplôme national');
});
test('diplôme obtenu : sept points, une lettre, plafond relevé ; le bonus d’entraînement ne compte pas deux fois',()=>{
 avec();c.run("Object.assign(S.diplomesManager,{niveau:'avance',obtenus:[{niveau:'avance',date:'2027-01-05',saison:1,club:29}]});"+D+'.observe();'+D+'.observe()');
 assert.equal(somme(lire('S.attributsManager.valeurs')),177);assert.equal(lire(D+'.project()').plafond,18);assert.equal(lettres('attribut_diplome').length,1);assert.doesNotMatch(JSON.stringify(lettres('attribut_diplome')[0].corps),/\{\w/);
 assert.equal(lire("nativeSystems.domain('diplomesManager').progression(S,'2026-10-19')"),0);
});
test('fiche : l’effet écrit suit la valeur, 19 valeurs montrées ; sans la règle, rien',()=>{
 avec({motivation:20,nego:4,potentiel:18,gestion:4});const p=lire(D+'.project()'),e=p.effets;assert.match(e.motivation,/\+8 %/);assert.match(e.nego,/\+6 %/);assert.match(e.potentiel,/plus serré/);assert.match(e.gestion,/un match plus tôt/);assert.match(e.attaque,/: 0 %/);assert.match(e.soins,/Sans effet/);
 assert.deepEqual(Object.keys(p.valeurs).sort(),[...GRILLE].sort());
 sans();assert.equal(lire(D+'.project()'),null);assert.equal(c.run(D+'.observe()'),0);
});
