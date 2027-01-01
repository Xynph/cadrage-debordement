'use strict';
// Attributs toujours visibles (décision de Léo, 01/01/2027, comme Football Manager) : un joueur jamais observé (autre club, libre,
// relève) montre ses 36 attributs, en chiffres ou, avec l'option « En fourchette », en fourchettes ; son Niveau, son Potentiel, sa note
// au poste et ses notes de rôle restent inconnus. Affichage seul : lire un écran ne change rien à la carrière.
const {test}=require('node:test'),assert=require('node:assert/strict');
const M=require('./helpers/carriere-monde.cjs');
const {CLES}=require('../native/engine/niveau-calcule.cjs');
const nombre=v=>typeof v==='number'&&Number.isFinite(v),vide=v=>v===null||v===undefined||typeof v==='object'&&!Object.keys(v).length;
const SECRETS=['rating','potential','niveauCalcule','positionRatings','positionNotes','_familyNotes','roleRatings','note','roleNote'];
const etat=jeu=>jeu.bridge.vm.run('JSON.stringify(S)');
function parcourir(v,voir,chemin=''){
 if(Array.isArray(v))return v.forEach((x,i)=>parcourir(x,voir,chemin+'['+i+']'));
 if(!v||typeof v!=='object')return;voir(v,chemin);for(const [k,x] of Object.entries(v))parcourir(x,voir,chemin+'.'+k);
}
// Chaque joueur jamais observé du modèle : attributs complets (s'il en porte), rien qui donne son Niveau ou son Potentiel.
function controler(model,flou,quand){
 let montres=0;
 parcourir(model,(o,chemin)=>{
  const k=o.knowledge;if(!k||k.owned!==false||k.stage!=='unobserved'||k.selection)return;
  for(const s of SECRETS)assert.ok(vide(o[s]),quand+chemin+' : '+s+' inconnu');
  assert.equal(o.ratingRange??null,null,quand+chemin);assert.equal(o.potentialRange??null,null,quand+chemin);assert.equal(o.sansNiveau,undefined);
  if(!Object.hasOwn(o,'attributesV2'))return;
  montres++;assert.ok(CLES.every(c=>nombre(o.attributesV2[c])),quand+chemin+' : 36 attributs');
  if(!flou){assert.equal(k.exact,true);assert.equal(o.attributesV2Range,undefined);return;}
  assert.equal(k.exact,undefined);assert.equal(k.qualitesLargeur,11);assert.equal(o.nativeAttributesV1,undefined);
  for(const c of CLES){const r=o.attributesV2Range[c];assert.equal(r.max-r.min,10,c);assert.equal(o.attributesV2[c],(r.min+r.max)/2,c+' : milieu seulement');}
 });
 return montres;
}
const ailleurs=jeu=>JSON.parse(jeu.bridge.vm.run('JSON.stringify(Object.values(S.worldMode.leagues).filter(x=>!x.members.includes(S.club)).map(x=>x.members[0]).slice(0,2))'));

for(const flou of [false,true])test((flou?'« En fourchette »':'« Précises »')+' : attributs toujours là, Niveau et Potentiel cachés',{timeout:600000},()=>{
 const jeu=M.ouvrir({hebdomadaire:true,testVm:true});
 try{
  let model=jeu.regler(jeu.call('new_career',{mode:'world-champ',club:102,...(flou?{qualites:'fourchette'}:{})}));
  const clubs=ailleurs(jeu),lectures=[['snapshot',{}],...clubs.map(club=>['club_sheet',{club}]),['base_joueurs',{}],['prets_entrants_sheet',{}]];
  const tout=quand=>{for(const [commande,charge] of lectures){
   const avant=etat(jeu),m=jeu.call(commande,charge);assert.equal(etat(jeu)===avant,true,quand+commande+' : carrière inchangée par la lecture');
   assert.ok(controler(m,flou,quand+commande)>=m.market.filter(p=>p.knowledge.stage==='unobserved').length,commande);
   assert.ok(m.market.length>20&&m.market.every(p=>CLES.every(c=>nombre(p.attributesV2[c]))),'libres : tous leurs attributs');
   if(commande==='club_sheet')assert.ok(m.clubSheet.squad.every(p=>CLES.every(c=>nombre(p.attributesV2[c]))),'autre club : tous leurs attributs');
   // Relève : chaque candidat a ses attributs, sur sa fiche du marché ou sur sa ligne.
   const marche=new Set(m.market.map(p=>p.id)),releve=m.clubLife.regenScouting.candidates;
   assert.ok(releve.length>0);assert.ok(releve.every(p=>marche.has(p.id)||CLES.every(c=>nombre(p.attributesV2?.[c]))),'relève : tous leurs attributs');
   if(commande==='snapshot')console.log('TAILLE',flou?'fourchette':'precises',quand,JSON.stringify(m).length);
  }};
  tout('création ');
  // Diplômé pas encore sur le marché : ses attributs sont sur sa ligne de la relève.
  const libre=model.clubLife.regenScouting.candidates[0].id;
  const ligne=JSON.parse(jeu.bridge.vm.run(`(()=>{const garde=S.market;S.market=garde.filter(p=>p.id!==${JSON.stringify(libre)});try{return JSON.stringify(nativeSystems.domain('regenScouting').project().candidates.find(p=>p.id===${JSON.stringify(libre)}));}finally{S.market=garde;}})()`));
  assert.ok(CLES.every(c=>nombre(ligne.attributesV2?.[c])),'hors du marché : attributs sur sa ligne');
  // Avant-match et match joué : les adversaires montrés portent leurs attributs.
  let vues=0;const voirFiches=(m,l)=>{for(const p of l||[]){vues++;assert.ok(CLES.every(c=>nombre(p.attributesV2[c])),'adversaire : attributs');if(flou)assert.ok(p.attributesV2Range,'adversaire : fourchettes');}controler(m,flou,'match ');};
  model=jeu.regler(jeu.call('snapshot'));
  if(!model.clubLife.avantMatch)model=jeu.regler(M.jusquAuMatch(jeu,model));
  voirFiches(model,model.clubLife.avantMatch?.fichesAdverses);assert.ok(vues>0,'avant-match : adversaires à surveiller');
  // Observé : mêmes informations qu'avant (fourchette de 9 points avec l'option), et son Niveau.
  const cible=jeu.call('club_sheet',{club:clubs[0]}).clubSheet.squad[0].id;
  jeu.bridge.vm.run(`S.manager.reports.unshift({playerId:${JSON.stringify(cible)},mission:'mission-test',note:70,potential:80,season:S.season,week:S.round})`);
  const vu=jeu.call('club_sheet',{club:clubs[0]}).clubSheet.squad.find(p=>p.id===cible);
  assert.equal(vu.knowledge.stage,'observed');assert.equal(vu.knowledge.qualitesLargeur,flou?9:undefined);assert.ok(vu.ratingRange&&vu.potentialRange&&vu.niveauCalcule);
 }finally{jeu.fermer();}
});

test('« En fourchette » : convoqué et appelable de la sélection gardent ce que leur sélectionneur en sait',()=>{
 const k=require('../native/engine/player-knowledge.cjs').factory(),q=Object.fromEntries(CLES.map(c=>[c,64])),p=(id,n)=>({id,name:n,pos:'Centre',rating:70,attributesV2:{...q}});
 const s={season:1,round:0,club:0,careerVariation:{seed:1},worldMode:{week:0},qualitesJoueurs:{version:1,mode:'fourchette',debut:{season:1,week:0}},clubs:[{id:0,players:[]},{id:1,players:[p('a','A'),p('b','B'),p('c','C')]}]};
 const m={players:[{...p('a','A'),connuSelection:true},{...p('b','B'),estimeSelection:true},p('c','C')]};k.project(m,k.visibility(s));const [a,b,c]=m.players;
 assert.equal(a.rating,70);assert.deepEqual(a.attributesV2,q,'convoqué : exact, comme avant');assert.equal(a.attributesV2Range,undefined);
 assert.ok(b.ratingRange&&b.knowledge.estime&&b.attributesV2Range.passing.max-b.attributesV2Range.passing.min===10,'appelable : lettre estimée, attributs en fourchettes');assert.equal(b.rating,null);assert.equal(b.niveauCalcule,undefined);
 assert.equal(c.ratingRange,null);assert.equal(c.knowledge.estime,undefined);assert.ok(c.attributesV2Range);
});
