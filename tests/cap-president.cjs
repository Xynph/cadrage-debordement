'use strict';
// Cap du président sur trois saisons (native/engine/cap-president.cjs) et « Ce qui t'attend » (ce-qui-attend.cjs) : états
// fabriqués, sans moteur. Cohérence avec l'objectif annuel, révision après montée et descente, lecture seule, variété.
const {test}=require('node:test'),assert=require('node:assert/strict');
const {factory}=require('../native/engine/cap-president.cjs');
const reglages=require('../native/engine/cap-president.json'),zones=require('../native/engine/world-standings-zones.json');
const Attend=require('../native/engine/ce-qui-attend.cjs');
globalThis.nativeCapReglages=reglages;globalThis.CDWorldStandingsZones=zones;
const LIGUES=[['elite','Élite française',14],['accession','Deuxième division française',16],['champ','Division d’accession anglaise',14]];
globalThis.CDWorldCareer={active:()=>true,leagueId:s=>s.lid,edition:()=>({registry:{leagues:LIGUES.map(([id,name])=>({id,name}))}}),rows:s=>s.table};
const CLUB=5,taille=lid=>LIGUES.find(l=>l[0]===lid)[2];
const classement=(lid,rang)=>{const t=Array.from({length:taille(lid)},(_,i)=>100+i);t[rang-1]=CLUB;return t;};
const but=(t)=>[{id:'pres:x',type:'rank',target:t}];
// saisons : [championnat, objectif, place finale, champion ?] ; la dernière est en cours (place = null).
function carriere(saisons,{club=CLUB}={}){
 const n=saisons.length,[lid,cible]=saisons[n-1];
 return {season:n,club,lid,phase:'league',table:classement(lid,8).map(id=>({clubId:id===CLUB?club:id,played:0})),clubDirections:{clubs:{[club]:{president:{name:'Jean Test'}}}},
  nativeBoardCalendar:{season:n,objectives:but(cible)},nativeBoardReports:saisons.slice(0,-1).map(([,t],i)=>({season:i+1,clubId:club,objectives:but(t)})).slice(-15),
  worldMode:{startYear:2026,leagues:{[lid]:{members:classement(lid,8)}},yearbook:saisons.slice(0,-1).map(([l,,r,ch],i)=>({season:i+1,standings:{[l]:classement(l,r).map(id=>id===CLUB?club:id)},champions:{[l]:ch?club:100}}))}};
}
const cap=(saisons,o)=>{globalThis.S=carriere(saisons,o);const avant=JSON.stringify(S),v=factory().project();assert.equal(JSON.stringify(S),avant,'lecture seule');return v;};
const vu=c=>[c.niveau,c.rang,c.annee,c.raison];

test('à l’arrivée : un échelon au-dessus de l’objectif annuel, dans trois ans',()=>{
 for(const [t,niveau,rang] of [[12,'moitie',7],[8,'haut',6],[6,'podium',3],[4,'podium',3],[3,'titre',1],[1,'titre',1]])assert.deepEqual(vu(cap([['elite',t]])),[niveau,rang,2029,'arrivee'],'objectif '+t);
 assert.deepEqual(vu(cap([['accession',4]])),['montee',1,2029,'arrivee']);
 assert.equal(cap([['champ',4]]).niveau,'podium','pas de montée promise là où elle n’existe pas');
});
test('jamais moins exigeant que l’objectif annuel, sur tous les objectifs et championnats',()=>{for(const [lid,,n] of LIGUES)for(let t=1;t<n;t++)assert.ok(cap([[lid,t]]).rang<=t,lid+' '+t);});
test('il tient trois saisons, puis repart ; tenu avant l’heure, il monte d’un cran ; objectif plus dur, il est revu',()=>{
 const base=[['elite',12,11],['elite',12,10]];
 assert.deepEqual([cap([['elite',12,11],['elite',12]]).annee,cap([...base,['elite',11]]).annee],[2029,2029]);
 assert.deepEqual(vu(cap([...base,['elite',12,11],['elite',11]])),['moitie',7,2032,'echeance']);
 assert.deepEqual(vu(cap([['elite',12,6],['elite',8]])),['haut',6,2030,'tenu']);
 assert.deepEqual(vu(cap([['elite',12,9],['elite',6]])),['podium',3,2030,'revu']);
});
test('montée et descente : cap refait aussitôt',()=>{
 assert.deepEqual(vu(cap([['accession',3,1,true],['elite',12]])),['maintien',12,2030,'montee']);
 const d=cap([['elite',10,14],['accession',9]]);assert.deepEqual(vu(d),['remontee',1,2030,'descente']);assert.equal(d.division,'elite');
});
test('objectifs oubliés après quinze saisons : le cap ne saute pas d’une année à l’autre',()=>{
 let precedent=null;
 for(let n=1;n<=40;n++){
  const c=cap(Array.from({length:n},()=>['elite',12,11]));
  if(precedent&&c.annee!==precedent.annee)assert.equal(c.nouveau,true,'saison '+n);
  assert.ok(c.restantes>=1&&c.restantes<=3);precedent=c;
 }
});
test('phrases : complètes, bien élidées, jamais la même deux saisons de suite, sur 30 saisons et 12 clubs',()=>{
 let total=0,plusProche=99;const tous=new Set();
 for(let club=1;club<=12;club++){
  const vues=[],l=[];
  for(let i=0;i<30;i++){
   l.push(['elite',[12,11,9,12,10][i%5],[11,9,12,8,10,13][i%6]]);
   const c=cap(l,{club}),t=c.phrase;
   assert.doesNotMatch(t+c.court,/[{}]|undefined|null|\bde (aller|être|installer)|  /);assert.ok(t.length<=110,t);
   const d=vues.lastIndexOf(t);if(d>=0)plusProche=Math.min(plusProche,i-d);
   vues.push(t);total++;tous.add(t);
  }
 }
 console.log('CAP_VARIETE',JSON.stringify({total,differents:tous.size,plusProche}));
 assert.ok(plusProche>=3,'écart '+plusProche);
});
test('« Ce qui t’attend » : faits vrais, sujets et tournures qui tournent',()=>{
 const recap=n=>({season:n,club:{id:3},soiree:{departs:[{id:'p9'}],revelation:{id:'j1'},aVenir:{jeunes:[{id:'j1',name:'Un',age:19,gain:5,matchs:9},{id:'j2',name:'Deux',age:20,gain:1+n%4+1,matchs:12}],
  succes:[{titre:'Cinquante victoires',fait:'41 / 50 victoires'},{titre:'Mille points marqués',fait:'720 / 1000 points marqués'},{titre:'Cent essais',fait:'60 / 100 essais'}]}}});
 const records={records:[{id:'essais',arrivee:{valeur:60},aujourdhui:{nom:'Ancien',valeur:60},approche:{id:'p1',nom:'Buteur',valeur:52,ecart:8,aPortee:true}}]};
 const premier=new Set(),textes=[];
 for(let n=1;n<=30;n++){const l=Attend.build(recap(n),records);assert.equal(l.length,3);premier.add(l[0].genre);for(const x of l){assert.doesNotMatch(x.texte,/[{}]|undefined/);textes.push(n+'|'+x.texte);}}
 assert.equal(premier.size,3,'le sujet en tête change');
 const parTexte=new Map();let ecart=99;for(const t of textes){const [n,x]=t.split('|');if(parTexte.has(x))ecart=Math.min(ecart,n-parTexte.get(x));parTexte.set(x,+n);}
 console.log('ATTEND_VARIETE',JSON.stringify({total:textes.length,differents:parTexte.size,plusProche:ecart}));assert.ok(ecart>=5);
 records.records[0].approche.id='p9';assert.equal(Attend.build(recap(1),records).some(x=>x.genre==='record'),false,'il part : pas de record promis');
 records.records[0].approche.id='p1';records.records[0].arrivee=null;records.records[0].aujourdhui.valeur=20;assert.equal(Attend.build(recap(1),records).some(x=>x.genre==='record'),false,'record encore tout neuf');
 assert.deepEqual(Attend.build({season:1,soiree:{departs:[],aVenir:{jeunes:[],succes:[]}}},null),[],'rien à dire : rien');
});
