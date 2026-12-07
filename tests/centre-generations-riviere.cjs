'use strict';
// Rivière des générations (07/12/2026) : projection en lecture seule des passés pro et des départs de chaque saison
// gardée. Carrière Monde ; aucune écriture dans la carrière, rien d'inventé quand une saison n'est plus connue.
const {test}=require('node:test'),assert=require('node:assert/strict');
const H=require('./helpers/carriere-monde.cjs');

test('Générations : rivière lue de la carrière, sans la modifier',{timeout:600000},()=>{
 const jeu=H.ouvrir({simulation:true,testVm:true});
 try{
  const lire=expr=>JSON.parse(jeu.bridge.vm.run('JSON.stringify('+expr+')'));
  let model=H.creer(jeu,102);
  const ap=()=>model.clubLife.academyPathways;
  const ok=(command,payload)=>{const r=jeu.brut(command,{...ap().context,confirmed:true,...payload});assert.equal(r.ok,true,command+' : '+r.error);model=r.model;};
  ok('academy_activate');
  assert.equal(ap().riviere,undefined,'sans promotion ni saison passée : modèle inchangé');
  const jeune=ap().players.find(p=>p.age>=19&&!p.injury);
  ok('academy_promote',{playerId:jeune.id,years:2});
  assert.deepEqual(ap().riviere.partis,[]);
  assert.deepEqual(ap().riviere.promus.map(x=>[x.season,x.joueurs.map(j=>j.id)]),[[1,[jeune.id]]]);
  const pro=ap().riviere.promus[0].joueurs[0];
  assert.equal(pro.clubId,102);assert.equal(pro.minutes,0);assert.equal(pro.selections,0);
  // Les matchs de jeunes comptent dans les compteurs du joueur : ils ne font pas une « équipe première ».
  const minutes=lire(`(()=>{const p=S.clubs[S.club].players.find(x=>x.id===${JSON.stringify(jeune.id)}),garde=[p.dev.minutes,p.dev.history,p.youthLoad];
   try{p.dev.history=[{season:0,minutes:420}];p.dev.minutes=500;p.youthLoad=[1,5,5,300,0,0,0,0,0,0];return nativeSystems.domain('academyPathways').riviere({active:true}).riviere.promus[0].joueurs[0].minutes;}
   finally{[p.dev.minutes,p.dev.history,p.youthLoad]=garde;if(p.youthLoad===undefined)delete p.youthLoad;}})()`);
  assert.equal(minutes,200,'500 minutes dans la saison dont 300 chez les jeunes');
  // Saisons passées posées le temps d'un calcul : départs = jeunes suivis absents de la saison d'après, hors passés pro.
  const essai=lire(`(()=>{const garde=[S.season,S.v101to104,S.v77Promotions];
   const a=S.development.academy.slice(0,3),joueur=p=>({id:p.id,name:p.name,pos:p.pos,age:p.age,rating:p.rating,potential:p.rating,minutes:0,strategy:'equilibre'}),parti=id=>({id,name:'Parti',pos:'Pilier',age:21,rating:50,potential:50,minutes:0,strategy:'equilibre'});
   const archive=[{season:2,players:[joueur(a[0]),parti('youth-parti-2')],graduates:0,reputation:41},{season:1,players:[joueur(a[0]),joueur(a[1]),parti('youth-parti-1'),parti(S.v77Promotions.promotions[0].playerId)],graduates:1,reputation:40}];
   const lues=[];try{S.season=3;S.v101to104={...garde[1],season:3,archive};
    const history=[{season:1,promotions:garde[2].promotions}];
    S.v77Promotions={version:1,season:3,promotions:[],history};
    // Sorti d'âge au-delà de la photo de 35 : retrouvé par son origine.
    S.economy.freeAgents.push({id:'youth-age-2',name:'Sorti',pos:'Pilier',population:{origin:'academy',clubId:S.club,season:2}});
    const avant=JSON.stringify(S);lues.push(nativeSystems.domain('academyPathways').riviere({active:true}).riviere,avant===JSON.stringify(S));
    // Pros de la saison 2 perdus et au moins un diplômé : départs de la saison 1 impossibles à distinguer.
    S.v101to104={...S.v101to104,archive:[{...archive[0],graduates:1},archive[1]]};
    lues.push(nativeSystems.domain('academyPathways').riviere({active:true}).riviere);
   }finally{[S.season,S.v101to104,S.v77Promotions]=garde;S.economy.freeAgents=S.economy.freeAgents.filter(p=>p.id!=='youth-age-2');}return lues;})()`);
  const [riviere,intact,trou]=essai;
  assert.equal(intact,true,'lecture sans écriture');
  const partis=Object.fromEntries(riviere.partis.map(x=>[x.season,x.joueurs.map(j=>j.id)]));
  assert.deepEqual(partis[2],['youth-parti-2','youth-age-2'],'saison précédente comparée au centre actuel, sorti d’âge compris');
  assert.deepEqual(partis[1],['youth-parti-1'],'ni les jeunes toujours au centre ni le passé pro');
  assert.equal(trou.partis.some(x=>x.season===1),false,'saison inconnue plutôt qu’estimée');
  jeu.bridge.vm.run('validateCareer(S)');
 }finally{jeu.fermer();}
});
