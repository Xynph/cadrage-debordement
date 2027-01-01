'use strict';
// Attributs communs du staff (native/engine/attributs-staff.cjs, marque de création attributsStaff) : une grille de 19 pour tous, moyenne
// du métier égale au niveau, profils distincts, effets bornés et neutres en moyenne, fourchettes des candidats seulement dans une
// carrière « En fourchette », rien sans la règle.
const {test,after}=require('node:test'),assert=require('node:assert/strict');
const {context}=require('./monde-harness.cjs');
const T=require('../native/engine/attributs-staff.json'),D="nativeSystems.domain('attributsStaff')";
const c=context(4242,{club:29,career:{detailedLeagues:[]},bridge:{dailyCalendar:true,mandatoryPress:false,attributsStaff:true}});
after(()=>c.close());
const lire=code=>JSON.parse(c.run('JSON.stringify(('+code+')??null)'));
const depart=c.checkpoint(),CLES=T.attributs.map(a=>a[0]),moy=l=>l.reduce((a,b)=>a+b,0)/l.length;
const gens=lire(`S.staffCareer.people.flat().map(p=>{const r=${D}.profil(p);return {id:p.id,club:p.clubId,level:p.level,age:p.age,role:p.role,f:r.f,v:r.v,attendu:r.attendu,effectif:Object.fromEntries(['soins','analyse','nego','tactique','niveau','jeunes','discipline','gestion','motivation','jugeStaff','potentiel'].map(k=>[k,${D}.niveau(p,k)]))}})`);

test('grille : 19 attributs, une importance par fonction, quatre groupes',()=>{
 assert.equal(CLES.length,19);assert.deepEqual([...new Set(T.attributs.map(a=>a[2]))],['terrain','mental','jugement','specialite']);
 for(const k of CLES)assert.equal(T.importance[k].length,T.fonctions.length,k);
 for(let i=0;i<T.fonctions.length;i++)assert.ok(CLES.filter(k=>T.importance[k][i]>=3).length>=2,T.fonctions[i]);
});
test('écran et moteur : même grille, même ordre, même importance',()=>{
 const gd=require('node:fs').readFileSync(require('node:path').join(__dirname,'../native/godot/ui/immersive08/attributs_communs.gd'),'utf8');
 const listes=[...gd.matchAll(/^\t\["(\w+)", "([^"]+)", "([^"]+)", "(\w+)", \[([\d, ]+)\]\]/gm)];
 assert.deepEqual(listes.map(m=>[m[1],m[2],m[4],m[5].split(',').map(Number)]),T.attributs.map(([k,n,g])=>[k,n,g,T.importance[k]]));
 assert.deepEqual([...gd.matchAll(/^\t\["(\w+)", "[^"]+"\],/gm)].map(m=>m[1]),T.fonctions);
});
test('valeurs : de 1 à 20, moyenne pondérée du métier = niveau / 5, deux collègues jamais identiques',()=>{
 const vus=new Set();let ecarts=[];
 for(const p of gens){
  assert.equal(p.v.length,19);assert.ok(p.v.every(x=>Number.isInteger(x)&&x>=1&&x<=20));
  const w=CLES.map(k=>{const n=T.importance[k][T.fonctions.indexOf(p.f)];return n>=3?n:0;}),t=w.reduce((a,b)=>a+b,0);
  ecarts.push(p.v.reduce((n,x,i)=>n+x*w[i],0)/t-p.level/5);
  const cle=p.f+'|'+p.level+'|'+p.v.join();assert.ok(!vus.has(cle),'profil en double : '+p.id);vus.add(cle);
 }
 assert.ok(Math.abs(moy(ecarts))<.03,'moyenne '+moy(ecarts));assert.ok(Math.max(...ecarts.map(Math.abs))<.8);
});
test('effets existants : un staff moyen rend son niveau, écart borné à 4',()=>{
 for(const k of Object.keys(gens[0].effectif)){
  const d=gens.map(p=>p.effectif[k]-p.level);assert.ok(Math.max(...d.map(Math.abs))<=4+1e-9,k);assert.ok(Math.abs(moy(d))<1,k+' '+moy(d));
 }
});
test("l'âge change le profil, jamais la moyenne du métier",()=>{
 const [a,b]=lire(`(()=>{const p={...S.staffCareer.people.flat().find(p=>p.role==='coach')};return [30,60].map(age=>${D}.profil({...p,age}))})()`);
 const i=CLES.indexOf('gestion'),j=CLES.indexOf('adaptation');assert.ok(b.v[i]>=a.v[i]);assert.ok(b.v[j]<=a.v[j]);assert.notDeepEqual(a.v,b.v);
 const w=CLES.map(k=>{const n=T.importance[k][T.fonctions.indexOf(a.f)];return n>=3?n:0;}),m=v=>v.reduce((n,x,k)=>n+x*w[k],0)/w.reduce((x,y)=>x+y,0);
 const N=lire("S.staffCareer.people.flat().find(p=>p.role==='coach').level")/5;for(const x of [a,b])assert.ok(Math.abs(m(x.v)-N)<.8);
});
test('entraîneurs en place : ±3 % au plus, neutre en moyenne dans le Monde, sans avantage de grandeur',()=>{
 const l=lire(`S.clubs.map((x,i)=>({base:x.base,...${D}.progression(S,i)}))`),v=l.flatMap(x=>[x.avants,x.arrieres]);
 assert.ok(v.every(x=>Math.abs(x)<=3));assert.ok(Math.abs(moy(v))<.25,'moyenne '+moy(v));assert.ok(Math.max(...v)>1&&Math.min(...v)<-1);
 const tri=l.sort((a,b)=>b.base-a.base),n=Math.floor(l.length/3),part=x=>moy(x.flatMap(y=>[y.avants,y.arrieres]));
 assert.ok(Math.abs(part(tri.slice(0,n))-part(tri.slice(-n)))<.5,'grands et petits clubs');
});
test('un meilleur entraîneur des avants fait mieux travailler les avants, pas les arrières autant',()=>{
 c.restore(depart);
 const f=lv=>lire(`(()=>{const p=S.staffCareer.people.flat().filter(p=>p.clubId===S.club&&['coach','assistant'].includes(p.role));p.forEach(x=>x.level=${lv});return ${D}.progression(S,S.club)})()`);
 const bas=f(40),haut=f(85);assert.ok(haut.avants>bas.avants+2);assert.ok(haut.avants<=3&&bas.avants>=-3);c.restore(depart);
});
test('séance : la progression suit le facteur, club par club',()=>{
 const r=lire(`(()=>{const p=S.clubs[S.club].players.find(p=>!p.injury&&p.fam<=3&&p.age<=22),f=${D}.facteur(S,p,S.club);let vu=[];const g=growPlayer;growPlayer=(q,xp)=>{vu.push(xp)};try{developmentTraining(p,'normal',S.club);const e=S.attributsStaff;delete S.attributsStaff;developmentTraining(p,'normal',S.club);S.attributsStaff=e;}finally{growPlayer=g;}return {f,vu}})()`);
 assert.equal(r.vu.length,2);assert.ok(Math.abs(r.vu[0]/r.vu[1]-r.f)<1e-9);assert.notEqual(r.f,1);
});
test('nouveau venu : son écart compte à moitié, de 2 à 8 semaines',()=>{
 const r=lire(`(()=>{const p=S.staffCareer.people.flat().find(p=>p.clubId===S.club&&p.role==='medical'),k='soins',t=${D}._tests,avant=t.ecart(S,p,k),se=S.staffEmployment,h=S.staffCareer.history,w=S.worldMode.week,n=t.semainesAdaptation(p);
  S.staffEmployment={contracts:[{staffId:p.id,clubId:S.club,startSeason:S.season,startWeek:w}]};S.staffCareer.history=[{season:S.season,kind:'hire',id:p.id,clubId:S.club}];const neuf=t.ecart(S,p,k);S.worldMode.week=w+n;const apres=t.ecart(S,p,k);
  S.worldMode.week=w;S.staffCareer.history.push({season:S.season,kind:'renew',id:p.id,clubId:S.club});const prolonge=t.ecart(S,p,k);
  if(se)S.staffEmployment=se;else delete S.staffEmployment;S.staffCareer.history=h;return {avant,neuf,apres,prolonge,n}})()`);
 assert.ok(Math.abs(r.neuf-r.avant/2)<1e-9);assert.equal(r.apres,r.avant);assert.equal(r.prolonge,r.avant);assert.ok(r.n>=2&&r.n<=8);
});
test('écran : tout le monde en valeurs exactes ; hors du club en fourchette seulement avec le réglage des joueurs',()=>{
 const vue=()=>{const v=lire("nativeSystems.domain('staffCareer').project()"),m=new Map();for(const p of [...v.teams.flatMap(t=>t.members),...v.candidates])m.set(p.id,p);return m;},val=x=>[...x].map(c=>c.charCodeAt(0)-64);
 const exact=vue();for(const p of gens){assert.deepEqual(val(exact.get(p.id).attributs),p.v);assert.equal(exact.get(p.id).metier,p.f);assert.equal(exact.get(p.id).attributsHaut,undefined);}
 c.run("S.qualitesJoueurs={version:1,mode:'fourchette',debut:{season:1,week:0}}");
 const flou=vue();c.run('delete S.qualitesJoueurs');
 for(const p of gens){
  const x=flou.get(p.id);if(p.club===29){assert.deepEqual(val(x.attributs),p.v);assert.equal(x.attributsHaut,undefined);continue;}
  const bas=val(x.attributs),haut=val(x.attributsHaut);p.v.forEach((v,i)=>assert.ok(bas[i]<=v&&v<=haut[i]&&haut[i]-bas[i]>=2&&haut[i]-bas[i]<=6&&bas[i]>=1&&haut[i]<=20));
 }
});
test('sans la règle : niveau et facteurs d’avant, rien à l’écran',()=>{
 c.run('delete S.attributsStaff');
 const r=lire(`(()=>{const l=S.staffCareer.people.flat();return {niveau:l.every(p=>${D}.niveau(p,'soins')===p.level&&${D}.poste(p,'physique')===1&&${D}.formation(p,2)===2&&${D}.mentorat(p)===1&&${D}.entretien(p,-1)===-1),f:${D}.facteur(S,S.clubs[S.club].players[0],S.club),vue:${D}.project(),champ:nativeSystems.domain('staffCareer').project().candidates.some(p=>'attributs' in p)}})()`);
 assert.deepEqual(r,{niveau:true,f:1,vue:null,champ:false});c.restore(depart);
});
test('centre : le responsable de la formation compte par « Travail avec les jeunes », dans la borne d’avant',()=>{
 c.restore(depart);
 const r=lire(`(()=>{const f=()=>S.clubs.map(x=>academyFormationStaffBonus(x)),a=f(),e=S.attributsStaff;delete S.attributsStaff;const b=f();S.attributsStaff=e;return {a,b}})()`);
 assert.ok(r.a.every(x=>Math.abs(x)<=1.5));assert.notDeepEqual(r.a,r.b);assert.ok(Math.abs(moy(r.a)-moy(r.b))<.15,moy(r.a)+' / '+moy(r.b));
});
