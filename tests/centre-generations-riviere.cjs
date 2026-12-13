'use strict';
// Rivière des générations (07/12/2026) : passés pro lus de la carrière ; total du centre et départs notés quand ils
// arrivent (marque « riviereCentre »), jamais reconstitués depuis la photo de saison arrêtée à 35 jeunes.
const {test}=require('node:test'),assert=require('node:assert/strict');
const H=require('./helpers/carriere-monde.cjs');
const {cloreSaison}=require('./helpers/clore-saison-monde.cjs');

test('Générations : départs et total notés au fil de la carrière',{timeout:900000},()=>{
 const jeu=H.ouvrir({simulation:true,testVm:true,deferredCommits:true,savePolicy:'mois',dailyCalendar:false,mandatoryPress:false});
 try{
  const lire=expr=>JSON.parse(jeu.bridge.vm.run('JSON.stringify('+expr+')'));
  let model=H.creer(jeu,102);
  const ap=()=>model.clubLife.academyPathways;
  const ok=(command,payload)=>{const r=jeu.brut(command,{...ap().context,confirmed:true,...payload});assert.equal(r.ok,true,command+' : '+r.error);model=jeu.regler(r.model);};
  const centre=()=>lire('S.development.academy.map(p=>p.id)');
  ok('academy_activate');
  assert.equal(ap().riviere,undefined,'sans promotion ni saison passée : modèle inchangé');
  const jeune=ap().players.find(p=>p.age>=19&&!p.injury);
  ok('academy_promote',{playerId:jeune.id,years:2});
  assert.deepEqual(ap().riviere.partis,[{season:1,joueurs:[]}],'saison suivie depuis l’ouverture');
  assert.deepEqual(ap().riviere.totaux,[],'pas de total avant la clôture');
  assert.deepEqual(ap().riviere.promus.map(x=>[x.season,x.joueurs.map(j=>j.id)]),[[1,[jeune.id]]]);
  const pro=ap().riviere.promus[0].joueurs[0];
  assert.equal(pro.clubId,102);assert.equal(pro.minutes,0);assert.equal(pro.selections,0);
  // Matchs de jeunes retirés des minutes ; un passé pro introuvable n'a pas de minutes (et pas zéro).
  const lues=lire(`(()=>{const c=S.clubs[S.club],p=c.players.find(x=>x.id===${JSON.stringify(jeune.id)}),garde=[p.dev.minutes,p.dev.history,p.youthLoad,c.players];
   const lire=()=>nativeSystems.domain('academyPathways').riviere({active:true}).riviere.promus[0].joueurs[0].minutes,r=[];
   try{p.dev.history=[{season:0,minutes:420}];p.dev.minutes=500;p.youthLoad=[1,5,5,300,0,0,0,0,0,0];r.push(lire());c.players=c.players.filter(x=>x!==p);r.push(lire());}
   finally{c.players=garde[3];[p.dev.minutes,p.dev.history,p.youthLoad]=garde;if(p.youthLoad===undefined)delete p.youthLoad;}return r;})()`);
  assert.deepEqual(lues,[200,null]);

  cloreSaison(expr=>jeu.bridge.vm.run(expr));
  const cloture=centre();
  model=jeu.regler(jeu.call('next_season',{confirmed:true}));
  const restes=new Set([...centre(),jeune.id]),attendus=cloture.filter(id=>!restes.has(id)).sort();
  assert.ok(attendus.length>0,'des jeunes sortent en fin de saison');
  const de=s=>ap().riviere.partis.find(x=>x.season===s).joueurs.map(j=>j.id).sort();
  assert.deepEqual(de(1),attendus,'tous les départs de la saison, au-delà de la photo de 35 compris');
  assert.deepEqual(ap().riviere.totaux,[{season:1,total:cloture.length}]);

  // Libérations de la rentrée : elles comptent dans la saison en cours et ne changent pas la saison passée.
  assert.ok(lire('S.academyIntake||null'),'nouvelle génération à examiner');
  const libere=centre().find(id=>id.startsWith('youth-'));
  ok('academy_intake_confirm',{context:{season:ap().context.season,week:ap().context.week,club:ap().context.club},season:undefined,week:undefined,club:undefined,keep:[],release:[libere]});
  assert.deepEqual(de(2),[libere]);assert.deepEqual(de(1),attendus,'le passé ne bouge plus');
  jeu.bridge.vm.run('validateCareer(S)');

  // Lignes de journal d'avant la marque : rien n'est ajouté à la carrière, la saison reste inconnue.
  jeu.bridge.vm.run('globalThis.nativeAncienRiviere=true');
  try{model=H.creer(jeu,102);ok('academy_activate');assert.equal(lire('S.v101to104.riviere===undefined'),true);}
  finally{jeu.bridge.vm.run('delete globalThis.nativeAncienRiviere');}
 }finally{jeu.fermer();}
});
