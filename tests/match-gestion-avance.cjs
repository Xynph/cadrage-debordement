'use strict';
// Fin de match de l'équipe qui mène de deux scores (docs/remontees-tardives-20261225.md, DEFENSE_REGROUPEE.deuxScores.avance,
// marque de journal `gestionAvance`) : elle gère et défend plus bas, sauf consigne « Fin de match » contraire.
// Méthode : de vrais matchs IA contre IA figés à la 75e, score fixé, rejoués jusqu'au bout avec les mêmes tirages sous chaque
// réglage. La condition des joueurs est remise après chaque rejeu : sinon ils s'épuisent d'un rejeu à l'autre.
const { test, after } = require('node:test');
const assert = require('node:assert/strict');
const { context } = require('./monde-harness.cjs');
const h = context(20261225, { club: 102, console: false });
after(() => h.close());
const MATCHS = 48, REJEUX = 24;

test('La part de défense gardée dépend de l’avance et de la consigne, pareil pour les deux équipes', () => {
  const r = JSON.parse(h.run(`(()=>{
   const l=(meneur,ecart,consigne,version=1,minute=79)=>{const s=[10,10];s[meneur]+=ecart;const c=[{consignes:{finDeMatch:'normal'}},{consignes:{finDeMatch:'normal'}}];c[meneur].consignes.finDeMatch=consigne;
    return {iaDecisionsVersion:1,...(version?{avanceVersion:version}:{}),score:s,minute,userSide:-1,pilotageVersion:1,worldContext:{competitionId:'prem'},pilotage:{cotes:c}}};
   const d=(...a)=>defenseRegroupee(l(...a),1-a[0]),out={};
   for(const m of [0,1])out[m]={avant:d(m,11,'normal',0),onze:d(m,11,'normal'),quatorze:d(m,14,'normal'),trente:d(m,30,'normal'),montre:d(m,30,'montre'),tout:d(m,11,'tout'),dix:d(m,10,'normal'),tot:d(m,12,'normal',1,70),
     attaque:gestionScore(l(m,20,'normal'),m),attaqueTout:gestionScore(l(m,20,'tout'),m),attaqueToutAvant:gestionScore(l(m,20,'tout',0),m)};
   return JSON.stringify(out)})()`));
  assert.deepEqual(r[0], r[1], 'même règle des deux côtés');
  const x = r[0];
  assert.ok(x.onze < x.avant && x.quatorze < x.onze && x.trente <= x.quatorze && x.trente > 0, 'défend plus bas quand l’avance grandit : ' + JSON.stringify(x));
  assert.equal(x.montre, x.avant, '« Jouer la montre » ferme le jeu comme avant');
  assert.ok(x.tout < x.trente, '« Tout tenter » laisse la défense plus ouverte');
  assert.equal(x.dix, 0, 'moins de deux scores : rien'); assert.equal(x.tot, 0, 'avant la 72e : rien');
  assert.ok(x.attaque < 0 && x.attaqueTout === 0 && x.attaqueToutAvant === x.attaque, '« Tout tenter » : l’attaque du meneur ne lève plus le pied');
});

test('Une rencontre d’avant garde l’ancienne défense, ainsi que les autres affiches du jour d’un match commencé avant', () => {
  const r = JSON.parse(h.run(`(()=>{const f=S.worldMode.fixtures.find(f=>f.competitionId==='elite'&&f.homeId!==S.club&&f.awayId!==S.club),live=S.live;for(const id of [f.homeId,f.awayId])CDFranceCareer.ensureAISheet(S.clubs[id]);S.round=f.week;
   const v=()=>createRugbyMatch([f.homeId,f.awayId],null,true).avanceVersion??null,out={neuf:v()};
   try{globalThis.nativeAncienneAvance=true;out.sansMarque=v();globalThis.nativeAncienneAvance=false;globalThis.nativeAncienRealisme=true;out.plusAncien=v();globalThis.nativeAncienRealisme=false;
    S.live={worldContext:{},realismeVersion:1};out.directAvant=v();S.live={worldContext:{},realismeVersion:1,avanceVersion:1};out.directNeuf=v()}
   finally{S.live=live;delete globalThis.nativeAncienneAvance;delete globalThis.nativeAncienRealisme}
   return JSON.stringify(out)})()`));
  assert.deepEqual(r, { neuf: 1, sansMarque: null, plusAncien: null, directAvant: null, directNeuf: 1 });
});

test('Menée de 11 à 14 points à la 75e, une équipe revient un peu plus souvent ; les consignes du meneur se voient', { timeout: 1200000 }, () => {
  const r = JSON.parse(h.run(`(()=>{
   const tirages=s=>()=>{s|=0;s=s+0x6D2B79F5|0;let t=Math.imul(s^s>>>15,1|s);t=t+Math.imul(t^t>>>7,61|t)^t;return((t^t>>>14)>>>0)/4294967296};
   const reel=Math.random,out={},fige=[],fx=S.worldMode.fixtures.filter(f=>['elite','urc','prem'].includes(f.competitionId)&&f.phase==='league'&&f.homeId!==S.club&&f.awayId!==S.club);
   const forme=ids=>{const f=ids.flatMap(id=>S.clubs[id].players).map(p=>[p,p.condition]);return()=>{for(const [p,c] of f)p.condition=c}};
   try{
    for(let i=0;i<${MATCHS};i++){const f=fx[(i*37)%fx.length];S.round=f.week;const pair=[f.homeId,f.awayId],remettre=forme(pair);for(const id of pair)CDFranceCareer.ensureAISheet(S.clubs[id]);
     Math.random=tirages(1000+i);const l=createRugbyMatch(pair,null,true);initPilotageIA(l,f);
     for(let k=0;!l.finished;k++){if(k>5000)throw Error('boucle');l.paused=false;advanceRugby(l);if(matchMinute(l)>=75){const fin=pair.flatMap(id=>S.clubs[id].players).map(p=>[p,p.condition]);fige.push([JSON.stringify(l),pair,fin]);break}}
     remettre()}
    const jouer=(nom,version,consigne,ecarts)=>{const x=out[nom]={n:0,proches:0,pour:0,contre:0};
     fige.forEach(([txt,pair,fin],i)=>{const remettre=forme(pair);for(let j=0;j<${REJEUX};j++){for(const [p,c] of fin)p.condition=c;Math.random=tirages(7919*i+31*j+5);
      const c=JSON.parse(txt),ec=ecarts[j%ecarts.length],m=(i+j)%2,base=Math.min(...c.score);c.score[m]=base+ec;c.score[1-m]=base;if(version)c.avanceVersion=1;else delete c.avanceVersion;
      if(!c.pilotage?.cotes)throw Error('consignes des deux bancs attendues');if(consigne)c.pilotage.cotes[m].consignes.finDeMatch=consigne;
      const d=c.score.slice();for(let k=0;!c.finished;k++){if(k>5000)throw Error('boucle de fin');c.paused=false;advanceRugby(c)}
      x.n++;if(Math.abs(c.score[0]-c.score[1])<=7)x.proches++;x.pour+=c.score[m]-d[m];x.contre+=c.score[1-m]-d[1-m]}remettre()})};
    const E=[11,12,13,14];jouer('avant',0,null,E);jouer('neuf',1,null,E);jouer('montre',1,'montre',E);jouer('montreAvant',0,'montre',E);jouer('tout',1,'tout',E);
    jouer('serresAvant',0,null,[3,6,9]);jouer('serres',1,null,[3,6,9]);
    return JSON.stringify(out)}finally{Math.random=reel}})()`, 1200000));
  const t = k => 100 * r[k].proches / r[k].n, pts = (k, c) => r[k][c] / r[k].n;
  for (const k of Object.keys(r)) console.log(`${k} : ${t(k).toFixed(1)} % de fins à 7 points ou moins, meneur +${pts(k, 'pour').toFixed(2)}, mené +${pts(k, 'contre').toFixed(2)} (${r[k].n} fins)`);
  // Mêmes tirages : l'écart ne vient que du réglage. Mesuré le 25/12/2026 : 24,2 % avant, 28,3 % maintenant sur ce banc (score fixé,
  // effectifs de début de saison), plus haut que la saison Monde complète.
  const gain = t('neuf') - t('avant');
  assert.ok(gain >= 1 && gain <= 8, `un peu plus de remontées, sans ouvrir les vannes : ${gain.toFixed(1)} points`);
  assert.deepEqual(r.montre, r.montreAvant, '« Jouer la montre » : même fin de match qu’avant');
  assert.ok(t('neuf') - t('montre') >= 1.5 && pts('montre', 'contre') < pts('neuf', 'contre'), '« Jouer la montre » protège mieux l’avance');
  assert.ok(t('tout') - t('neuf') >= 1.5 && pts('tout', 'contre') > pts('neuf', 'contre'), '« Tout tenter » expose davantage');
  assert.ok(pts('tout', 'pour') > pts('montre', 'pour'), '« Tout tenter » : le meneur marque plus que s’il joue la montre');
  assert.ok(Math.abs(t('serres') - t('serresAvant')) <= 3, 'menée de 3 à 9 points : fins serrées inchangées');
});
