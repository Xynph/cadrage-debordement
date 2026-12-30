'use strict';
// Lettre du président cinq journées avant la fin (décision de Léo, 30/12/2026) : à quatre places ou plus de l'objectif et sous
// 56 de confiance, il écrit que le conseil changera d'entraîneur si la saison finit là, avec la place à atteindre pour rester.
// Ici, les seuils et les cas, sur un classement posé ; la vraie fin de saison et la sauvegarde : tests/lettre-fin-saison-suite.cjs.
const {test,after}=require('node:test'),assert=require('node:assert/strict');
const {context}=require('./monde-harness.cjs');
const D="nativeSystems.domain('renvoiManager')";
const c=context(4242,{club:29,selections:true,career:{detailedLeagues:[]},bridge:{dailyCalendar:true,mandatoryPress:false,renvoiManager:true,jugementSaison:true}});
after(()=>c.close());
const lire=code=>JSON.parse(c.run('JSON.stringify(('+code+')??null)'));
c.run("S.clubMail?.last||nativeSystems.domain('clubMail').recevoir(S,CDWorldCareer.calendarToday(S))");
const depart=c.checkpoint();
const LIGUES=lire('Object.keys(S.worldMode.leagues)');
// Avant-dernier de `ligue`, à `retard` places de l'objectif du président, à `trust` de confiance, au dernier bilan.
function poser(ligue,retard,trust,{avant=''}={}){
 c.restore(depart);
 return lire(`(()=>{const t=CDWorldCareer.rows(S,'${ligue}'),place=t.length-1,id=t[place-1].clubId,fin=CDWorldCareer.sizing(S).maxRound;
  S.club=id;S.renvoi.club=id;S.trust=${trust};
  S.nativeBoardCalendar.objectives=[{id:'pres:'+S.season+':'+id+':rank',type:'rank',target:place-(${retard}),deadline:fin,weight:2,status:'pending'}];
  S.careerManagement.boardHistory=[{season:S.season,round:9,previous:${trust},after:${trust},results:50,finances:50,youth:50,score:50}];
  ${avant}
  const w=S.worldMode.fixtures.filter(f=>f.phase==='league'&&(f.homeId===id||f.awayId===id)).map(f=>f.week).sort((a,b)=>a-b);
  return {id,place,taille:t.length,objectif:place-(${retard}),semaines:w,fin};})()`);
}
// Tous les lundis à partir de `de`, dans l'ordre : les lettres du conseil arrivées, avec leur semaine.
function lundis(de=1,jusqua=45,avant=()=>{}){
 const vues=[];let n=lire("S.clubMail.mails.length");
 for(let w=de;w<=jusqua;w++){
  avant(w);c.run(`S.worldMode.week=${w};S.worldMode.day=0;${D}.observe()`);
  const m=lire(`S.clubMail.mails.slice(${n})`);n+=m.length;
  for(const x of m)if(x.type.startsWith('renvoi_'))vues.push([w,x.type,x.vars]);
 }
 return vues;
}
const fin=v=>v.filter(x=>x[1]==='renvoi_fin_saison');
const restants=(x,w)=>x.semaines.filter(s=>s>=w).length;

test('seuils : quatre places, cinq journées, 56 de confiance (seuil du jugement plus les 16 points de l’objectif raté)',()=>{
 const F=require('../native/engine/renvoi-manager.json').finSaison,O=require('../native/engine/jauge-conseil.json').objectifRate;
 assert.deepEqual(F.annonce,{journees:5,confiance:56});assert.equal(F.annonce.confiance,F.confiance-O.pointsNettement);
 assert.ok(F.placesRetard>=O.placesNettement,'à quatre places de retard, l’objectif raté retire toujours les points pleins');
});
for(const ligue of LIGUES)test('« '+ligue+' » : une seule lettre, à cinq journées de la fin, avec la place, la limite et les journées',()=>{
 const x=poser(ligue,4,55),v=fin(lundis());
 assert.equal(v.length,1);
 const [w,,vars]=v[0];
 assert.ok(restants(x,w)<=5&&restants(x,w-1)>5,`semaine ${w} : ${restants(x,w)} journées restantes`);
 assert.equal(vars.journees,'5 journées');
 assert.equal(vars.classement,x.place+'e sur '+x.taille);
 assert.equal(vars.placeMini,'la '+(x.objectif+3)+'e place');
 assert.equal(vars.objectif,x.objectif===1?'la première place':'la '+x.objectif+'e place');
 assert.equal(lire('S.trust'),55);assert.equal(lire('S.renvoi.etape'),'serein');
 assert.doesNotThrow(()=>c.run(`${D}.validate(S)`));
});
test('la place annoncée est exactement la règle du jugement : à cette place il reste, une place plus bas il part',()=>{
 for(const [place,renvoye] of [[0,false],[1,true]]){
  const x=poser('elite',6,55),[[,,vars]]=fin(lundis());
  const limite=Number(vars.placeMini.match(/\d+/)[0]);
  // Verdict au classement posé : l'objectif est déplacé pour que le club finisse `place` rang(s) sous la limite annoncée.
  c.run(`S.nativeBoardCalendar.objectives[0].target=${x.place}-${place}-(${limite}-${x.objectif});S.nativeBoardCalendar.objectives[0].status='missed';
   S.trust=39;S.worldMode.week=S.round=${x.fin};S.phase='ended';${D}.observe()`);
  assert.equal(lire('S.national.role.club')===false,renvoye);
 }
});
test('trois places de retard, confiance de 56, objectif tenu, détente, sans la règle de fin de saison : aucune lettre',()=>{
 for(const [retard,trust,avant] of [[3,40,''],[4,56,''],[0,20,''],[4,55,'S.renvoi.detente=true;'],[4,55,'delete S.renvoi.finSaison;'],[4,55,'S.national.role.club=false;']]){
  poser('elite',retard,trust,{avant});assert.deepEqual(fin(lundis()),[],[retard,trust,avant].join(' '));
 }
});
test('journal d’avant la marque : aucune lettre',()=>{
 poser('elite',4,55);c.run('globalThis.nativeAncienLettreFinSaison=true');
 try{assert.deepEqual(fin(lundis()),[]);}finally{c.run('delete globalThis.nativeAncienLettreFinSaison');}
});
test('un seul moment : club qui ne décroche qu’après la cinquième journée de la fin, pas de lettre',()=>{
 const x=poser('elite',3,55),sixieme=x.semaines[x.semaines.length-4];
 assert.deepEqual(fin(lundis(1,45,w=>{if(w===sixieme)c.run('S.nativeBoardCalendar.objectives[0].target-=1');})),[]);
});
test('ultimatum en cours : aucune lettre ; ultimatum posé avant ce lundi compris',()=>{
 const x=poser('elite',4,30);
 const seuil=x.semaines[x.semaines.length-6]+1;
 const v=lundis(1,45,w=>{if(w===seuil)c.run(`S.renvoi.etape='ultimatum';S.renvoi.ultimatum={semaine:${seuil-1},echeance:${seuil+5},date:null};S.renvoi.lettre=${seuil-1};S.renvoi.ultimatumSaison=true`);});
 assert.deepEqual(fin(v),[]);
});
test('pas deux messages contradictoires : après la lettre, ni « personne ne parle de ton poste » ni mi-saison ; l’étape avance quand même',()=>{
 const x=poser('elite',4,55),annonce=fin(lundis(1,x.semaines[x.semaines.length-5]));
 assert.equal(annonce.length,1);
 const v=lundis(annonce[0][0]+1,x.semaines[x.semaines.length-3],()=>c.run('S.trust=38;S.careerManagement.boardHistory[0].after=38'));
 assert.deepEqual(v,[]);assert.equal(lire('S.renvoi.etape'),'averti');
});
test('le même lundi, la confiance sous 40 : la lettre de fin de saison seule',()=>{
 const x=poser('elite',4,55),sans=fin(lundis());
 poser('elite',4,55);
 const v=lundis(1,45,w=>{if(w===sans[0][0])c.run('S.trust=38');});
 assert.deepEqual(v.filter(l=>l[0]===sans[0][0]).map(l=>l[1]),['renvoi_fin_saison']);
});
test('mi-saison puis fin de saison : la mi-saison demande de remonter, la lettre de fin vient bien après, les deux chiffres sont compatibles',()=>{
 const x=poser('elite',4,55),v=lundis();
 assert.deepEqual(v.map(l=>l[1]),['renvoi_mi_saison','renvoi_fin_saison']);
 assert.ok(v[1][0]-v[0][0]>1);
 assert.equal(v[0][2].objectif,v[1][2].objectif);
 assert.ok(Number(v[1][2].placeMini.match(/\d+/)[0])>x.objectif,'la place pour rester est plus facile que l’objectif, jamais plus dure');
});
test('poste pris à moins de cinq journées de la fin : lettre au premier lundi, sauf si la protection jouera encore au jugement',()=>{
 let x=poser('accession',4,55);
 const tard=x.semaines[x.semaines.length-3];
 assert.ok(x.fin-(tard-1)>=10,'assez de semaines avant le jugement');
 poser('accession',4,55,{avant:`S.renvoi.depuis.semaine=${tard-1};`});
 const v=fin(lundis(tard,45));
 assert.equal(v.length,1);assert.equal(v[0][0],tard);assert.equal(v[0][2].journees,'3 journées');
 poser('accession',4,55,{avant:`S.renvoi.depuis.semaine=${x.fin-9};`});
 assert.deepEqual(fin(lundis(x.fin-8,45)),[]);
});
test('trois formulations lisibles, rien à répondre ; elle arrête « Continuer » dans tous les rythmes',()=>{
 const x=poser('elite',4,55);lundis(1,x.semaines[x.semaines.length-5]);
 const id=lire("S.clubMail.mails.findLast(m=>m.type==='renvoi_fin_saison').id");
 for(let f=0;f<3;f++){
  c.run(`S.clubMail.mails.find(m=>m.id==='${id}').f=${f}`);
  const m=lire("nativeSystems.domain('clubMail').project().mails").find(y=>y.id===id),t=m.sujet+m.corps;
  assert.match(m.corps,/13e sur 14/);assert.match(m.corps,/la 12e place/);assert.match(m.corps,/la 9e place/);assert.match(m.corps,/5 journées de championnat/);
  assert.match(m.corps,/entraîneur/);assert.doesNotMatch(t,/[{}]|undefined|null/);assert.deepEqual(m.reponses,[]);
 }
 assert.ok(require('../native/engine/continuer-arrets.json').toujoursVus.types.includes('renvoi_fin_saison'));
 assert.match(require('node:fs').readFileSync(require('node:path').join(__dirname,'../native/godot/ui/regle_courrier.gd'),'utf8'),/TOUJOURS_VUS := \[.*"renvoi_fin_saison"/);
});
