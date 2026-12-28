'use strict';
// Avertissement du conseil à la mi-saison (décision de Léo, 25/12/2026, option B de docs/bilan-equilibre-20261224.md) : trois places
// de retard ou plus sur l'objectif à la moitié du championnat du club, une lettre, même si la confiance tient. Jamais un ultimatum
// ni un renvoi de plus, une fois par saison, pas de doublon avec un avertissement en cours ; journal d'avant : rien.
const {test,after}=require('node:test'),assert=require('node:assert/strict');
const {context}=require('./monde-harness.cjs');
const D="nativeSystems.domain('renvoiManager')";
const c=context(4242,{club:29,selections:true,career:{detailedLeagues:[]},bridge:{dailyCalendar:true,mandatoryPress:false,renvoiManager:true}});
after(()=>c.close());
const lire=code=>JSON.parse(c.run('JSON.stringify(('+code+')??null)'));
c.run("S.clubMail?.last||nativeSystems.domain('clubMail').recevoir(S,CDWorldCareer.calendarToday(S))");
const depart=c.checkpoint();
const LIGUES=lire('Object.keys(S.worldMode.leagues)');
// Club du championnat placé `retard` places derrière l'objectif du président (aucun match joué : classement de départ).
function poser(ligue,retard,trust=60,rang=null){
 c.restore(depart);
 return lire(`(()=>{const lid='${ligue}',t=CDWorldCareer.rows(S,lid),place=${rang}??t.length-1,id=t[place-1].clubId;
  S.club=id;S.renvoi.club=id;S.trust=${trust};
  S.nativeBoardCalendar.objectives=[{id:'pres:'+S.season+':'+id+':rank',type:'rank',target:place-(${retard}),deadline:46,weight:2,status:'pending'}];
  S.careerManagement.boardHistory=[{season:S.season,round:9,previous:${trust},after:${trust},results:50,finances:50,youth:50,score:50}];
  const w=S.worldMode.fixtures.filter(f=>f.phase==='league'&&(f.homeId===id||f.awayId===id)).map(f=>f.week).sort((a,b)=>a-b);
  return {id,place,taille:t.length,objectif:place-(${retard}),total:w.length,semaines:w};})()`);
}
// Tous les lundis de la saison, dans l'ordre ; rend les semaines où une lettre du conseil est arrivée.
function saison(avant=()=>{}){
 const vues=[];let n=lire("S.clubMail.mails.length");
 for(let w=1;w<46;w++){
  avant(w);c.run(`S.worldMode.week=${w};S.worldMode.day=0;${D}.observe()`);
  const m=lire(`S.clubMail.mails.slice(${n})`);n+=m.length;
  for(const x of m)if(x.type.startsWith('renvoi_'))vues.push([w,x.type,x.vars]);
 }
 return vues;
}
const etat=()=>lire('S.renvoi'),types=v=>v.map(x=>x[1]);

for(const ligue of LIGUES)test('mi-saison de « '+ligue+' » : trois places de retard, une seule lettre, à la moitié des matchs du club',()=>{
 const x=poser(ligue,3),avant=etat(),v=saison();
 assert.deepEqual(types(v),['renvoi_mi_saison']);
 const [w,,vars]=v[0],joues=x.semaines.filter(s=>s<w).length,veille=x.semaines.filter(s=>s<w-1).length;
 assert.ok(joues*2>=x.total&&veille*2<x.total,`semaine ${w} : ${joues} matchs joués sur ${x.total}`);
 assert.equal(vars.classement,x.place+'e sur '+x.taille);
 assert.equal(vars.objectif,x.objectif===1?'la première place':'la '+x.objectif+'e place');
 assert.equal(vars.retard,'3 places');
 const {semaine,...reste}=etat(),{semaine:s,...debut}=avant;
 assert.deepEqual(reste,debut,'étape, dernière lettre et ultimatum inchangés');
 assert.equal(lire('S.trust'),60);
 assert.doesNotThrow(()=>c.run(`${D}.validate(S)`));
});

test('deux places de retard hors zone, objectif tenu ou conseil en mode détente : rien',()=>{
 poser('elite',2,60,12);assert.deepEqual(saison(),[]);
 poser('elite',0);assert.deepEqual(saison(),[]);
 poser('elite',5);c.run('S.renvoi.detente=true');assert.deepEqual(saison(),[]);
});
// Zone de relégation (décision de Léo, 27/12/2026, point 3 option B de docs/bilan-trois-saisons-20261227.md).
for(const [ligue,retard] of [['elite',1],['elite',2],['accession',1],['jlo-d1',2]])test('zone de relégation de « '+ligue+' » : '+retard+' place(s) de retard suffisent, une seule lettre, à la mi-saison',()=>{
 const x=poser(ligue,retard),avant=etat(),v=saison();
 assert.deepEqual(types(v),['renvoi_zone']);
 const [w,,vars]=v[0],joues=x.semaines.filter(s=>s<w).length,veille=x.semaines.filter(s=>s<w-1).length;
 assert.ok(joues*2>=x.total&&veille*2<x.total,`semaine ${w} : ${joues} matchs joués sur ${x.total}`);
 assert.equal(vars.classement,x.place+'e sur '+x.taille);
 assert.equal(vars.objectif,'la '+x.objectif+'e place');
 assert.equal(vars.retard,retard+(retard>1?' places':' place'));
 const {semaine,...reste}=etat(),{semaine:s,...debut}=avant;
 assert.deepEqual(reste,debut,'étape, dernière lettre et ultimatum inchangés');
 assert.equal(lire('S.trust'),60);
 assert.doesNotThrow(()=>c.run(`${D}.validate(S)`));
});
test('dernier du classement, une place de retard : la lettre part aussi',()=>{
 const n=poser('elite',1).taille;poser('elite',1,60,n);assert.deepEqual(types(saison()),['renvoi_zone']);
});
test('objectif tenu dans la zone, ligue sans relégation ou conseil en mode détente : rien',()=>{
 poser('elite',0);assert.deepEqual(saison(),[]);
 poser('prem',2);assert.deepEqual(saison(),[]);
 poser('elite',1);c.run('S.renvoi.detente=true');assert.deepEqual(saison(),[]);
});
test('zone de relégation : journal d’avant sans la lettre nouvelle, celle des trois places reste',()=>{
 c.run('globalThis.nativeAncienAvisZoneRelegation=true');
 try{poser('elite',2);assert.deepEqual(saison(),[]);poser('elite',3);assert.deepEqual(types(saison()),['renvoi_mi_saison']);}
 finally{c.run('delete globalThis.nativeAncienAvisZoneRelegation');}
});
test('zone de relégation : confiance qui tombe ensuite, mêmes étapes aux mêmes semaines que sans la lettre',()=>{
 const chute=ancien=>{poser('elite',2);c.run(`globalThis.nativeAncienAvisZoneRelegation=${ancien}`);
  const v=saison(w=>{const t=w<20?60:w<24?35:20;c.run(`S.trust=${t};S.careerManagement.boardHistory.unshift({season:S.season,round:${w-1},previous:${t},after:${t},results:20,finances:50,youth:50,score:${t}})`);});
  c.run('delete globalThis.nativeAncienAvisZoneRelegation');return v;};
 const avec=chute(false),sans=chute(true);
 assert.deepEqual(types(avec),['renvoi_zone',...types(sans)]);
 assert.ok(types(sans).includes('renvoi_conseil'));
 assert.deepEqual(avec.slice(1).map(x=>x.slice(0,2)),sans.map(x=>x.slice(0,2)));
});
test('lettre de la zone : place, objectif, relégation et attente du conseil, arrêt dans tous les rythmes',()=>{
 poser('elite',1);saison();
 const n=lire("S.clubMail.mails.findLast(m=>m.type==='renvoi_zone').id");
 for(let f=0;f<3;f++){
  c.run(`S.clubMail.mails.find(m=>m.id==='${n}').f=${f}`);
  const m=c.command('snapshot').clubLife.clubMail.mails.find(x=>x.id===n);
  assert.match(m.corps,/13e sur 14/);assert.match(m.corps,/la 12e place/);assert.match(m.corps,/relégation/);assert.match(m.corps,/conseil (attend|veut)/);
  assert.doesNotMatch(m.sujet+m.corps,/[{}]|undefined|null/);assert.deepEqual(m.reponses,[]);
 }
 assert.ok(require('../native/engine/continuer-arrets.json').toujoursVus.types.includes('renvoi_zone'));
 assert.match(require('node:fs').readFileSync(require('node:path').join(__dirname,'../native/godot/ui/regle_courrier.gd'),'utf8'),/TOUJOURS_VUS := \[.*"renvoi_zone"/);
});
test('avertissement déjà en cours : pas de seconde lettre ; averti il y a peu, puis confiance revenue : non plus',()=>{
 poser('elite',4,39);assert.deepEqual(types(saison()),['renvoi_avertissement']);
 poser('elite',4);assert.deepEqual(types(saison(w=>c.run(`S.trust=S.careerManagement.boardHistory[0].after=${w>=15&&w<17?39:60}`))),['renvoi_avertissement'],'mi-saison en semaine 19');
});
test('confiance qui tombe après la lettre : avertissement, ultimatum et renvoi aux mêmes semaines que sans elle',()=>{
 const chute=ancien=>{poser('elite',4);c.run(`globalThis.nativeAncienAvisMiSaison=${ancien}`);
  const v=saison(w=>{const t=w<20?60:w<24?35:20;c.run(`S.trust=${t};S.careerManagement.boardHistory.unshift({season:S.season,round:${w-1},previous:${t},after:${t},results:20,finances:50,youth:50,score:${t}})`);});
  c.run('delete globalThis.nativeAncienAvisMiSaison');return v;};
 const avec=chute(false),sans=chute(true);
 assert.deepEqual(types(avec),['renvoi_mi_saison',...types(sans)]);
 assert.ok(types(sans).includes('renvoi_conseil'));
 assert.deepEqual(avec.slice(1).map(x=>x.slice(0,2)),sans.map(x=>x.slice(0,2)));
});
test('manager arrivé depuis moins de dix semaines, ou sans club : rien',()=>{
 poser('elite',5);c.run('S.renvoi.depuis.semaine=12');assert.deepEqual(saison(),[]);
 poser('elite',5);c.run('S.national.role.club=false;nativeRenvoiReglages.postes.chance=0');
 try{assert.deepEqual(saison(),[]);}finally{c.run('nativeRenvoiReglages.postes.chance=60');}
});
test('journée d’un journal d’avant : aucune lettre',()=>{
 poser('elite',5);c.run('globalThis.nativeAncienAvisMiSaison=true');
 try{assert.deepEqual(saison(),[]);}finally{c.run('delete globalThis.nativeAncienAvisMiSaison');}
});
test('lettre lisible : place, objectif et attente du conseil dans les trois formulations, arrêt dans tous les rythmes',()=>{
 poser('elite',3);saison();
 const n=lire("S.clubMail.mails.findLast(m=>m.type==='renvoi_mi_saison').id");
 for(let f=0;f<3;f++){
  c.run(`S.clubMail.mails.find(m=>m.id==='${n}').f=${f}`);
  const m=c.command('snapshot').clubLife.clubMail.mails.find(x=>x.id===n);
  assert.match(m.corps,/13e sur 14/);assert.match(m.corps,/la 10e place/);assert.match(m.corps,/3 places/);assert.match(m.corps,/conseil (attend|veut)/);
  assert.doesNotMatch(m.sujet+m.corps,/[{}]|undefined|null/);assert.deepEqual(m.reponses,[]);
 }
 assert.ok(require('../native/engine/continuer-arrets.json').toujoursVus.types.includes('renvoi_mi_saison'));
 assert.match(require('node:fs').readFileSync(require('node:path').join(__dirname,'../native/godot/ui/regle_courrier.gd'),'utf8'),/TOUJOURS_VUS := \[.*"renvoi_mi_saison"/);
});
