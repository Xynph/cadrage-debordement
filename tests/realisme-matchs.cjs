'use strict';
// Matchs plus réalistes (docs/realisme-matchs-20261225.md, marque de journal `realismeMatchs`) : renvois aux 22 m et sur la
// ligne d'essai plus fréquents, un peu plus de cartons jaunes. Mêmes affiches et mêmes graines avec et sans la marque.
const { test, after } = require('node:test');
const assert = require('node:assert/strict');
const { context } = require('./monde-harness.cjs');
const h = context(20261225, { club: 102, console: false });
after(() => h.close());
const N = 160;

// Chaque match part de la même carrière et de son propre flux de hasard ; `ancien` : ligne de journal sans la marque.
const serie = ancien => JSON.parse(h.run(`(()=>{const reel=Math.random,sauve=JSON.stringify(S),out=[];globalThis.nativeAncienRealisme=${ancien};
 try{for(let i=0;i<${N};i++){if(i%20===0)S=JSON.parse(sauve);const fx=S.worldMode.fixtures.filter(f=>['elite','urc','accession'].includes(f.competitionId)&&f.phase==='league'),f=fx[(i*37)%fx.length];S.round=f.week;
   for(const id of [f.homeId,f.awayId]){CDFranceCareer.ensureAISheet(S.clubs[id]);for(const p of S.clubs[id].players){p.condition=100;p.injury=0;p.suspension=0}}
   let x=(i*7919+11)>>>0;Math.random=()=>{x=(Math.imul(x,1664525)+1013904223)>>>0;return x/4294967296};
   const l=createRugbyMatch([f.homeId,f.awayId],null,true);for(let k=0;!l.finished&&k<700;k++){l.paused=false;advanceRugby(l)}
   out.push({v:l.realismeVersion??null,fini:l.finished,score:l.score,renvois:l.restartLog.filter(r=>r.kind==='drop22'||r.kind==='goalLine').length,jaunes:l.stats[0].yellows+l.stats[1].yellows})}
 }finally{Math.random=reel;S=JSON.parse(sauve);delete globalThis.nativeAncienRealisme}
 return JSON.stringify(out)})()`, 900000));

test('Renvois et cartons plus proches du réel, scores au même niveau ; sans la marque, réglages d’avant', { timeout: 1200000 }, () => {
  const neuf = serie(false), ancien = serie(true), moy = (s, f) => s.reduce((a, m) => a + f(m), 0) / s.length;
  assert.ok(neuf.every(m => m.fini && m.v === 1) && ancien.every(m => m.fini && m.v === null), 'version posée seulement avec la marque');
  const r = [moy(neuf, m => m.renvois), moy(ancien, m => m.renvois)], j = [moy(neuf, m => m.jaunes), moy(ancien, m => m.jaunes)], p = [neuf, ancien].map(s => moy(s, m => m.score[0] + m.score[1]));
  console.log(`renvois ${r.map(x => x.toFixed(2))}, jaunes ${j.map(x => x.toFixed(2))}, points ${p.map(x => x.toFixed(1))} (avec, sans la marque)`);
  assert.ok(r[0] >= 2.3 && r[0] <= 3.6, 'renvois aux 22 m et sur la ligne, environ 3 par match : ' + r[0]);
  assert.ok(r[0] - r[1] >= .5, 'plus de renvois qu’avant : ' + r);
  assert.ok(j[0] >= 1.05 && j[0] <= 1.7, 'jaunes par match (réel 1,1 à 1,5, plus le bruit) : ' + j[0]);
  assert.ok(Math.abs(p[0] - p[1]) <= 5, 'points au même niveau : ' + p);
});

test('Tir au but manqué : le plus souvent mort, donc renvoi aux 22 m', () => {
  const suite = (tirage, version) => h.run(`(()=>{const f=S.worldMode.fixtures.find(f=>f.competitionId==='elite'),reel=Math.random;for(const id of [f.homeId,f.awayId])CDFranceCareer.ensureAISheet(S.clubs[id]);S.round=f.week;
   const l=createRugbyMatch([f.homeId,f.awayId],null,true);if(!${version})delete l.realismeVersion;ballPossession(l,0,65);const n=l.restartLog.length;Math.random=()=>${tirage};
   try{missedGoal(l,0)}finally{Math.random=reel}return l.restartLog.length>n?l.restartLog.at(-1).kind:'jeu'})()`);
  assert.equal(suite(.7, true), 'drop22'); assert.equal(suite(.7, false), 'lineout');
  assert.equal(suite(.88, true), 'lineout'); assert.equal(suite(.95, true), 'jeu');
});
