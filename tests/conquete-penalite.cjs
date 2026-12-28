'use strict';
// Conquête finie par une pénalité pour soi (marque « conqueteObtenue », dist/tactical-plans.js penaliteConquete) :
// comptée gagnée, sans rien changer au match. Mêmes rencontres, mêmes graines, avec et sans la marque.
// Usage : node tests/conquete-penalite.cjs [rencontres] (mesure des taux sur davantage de matchs).
const assert=require('node:assert'),{context}=require('./monde-harness.cjs');
const N=+process.argv[2]||60;
const h=context(281228,{club:0});
h.ctx.__n=N;
const debut=Date.now();
const res=h.run(`(()=>{const out=[];const toutes=S.worldMode.fixtures.filter(f=>f.phase==='league');
 // Les rencontres du club suivi d'abord : lui seul porte le relevé des lancers joués (lineoutThrows).
 const mien=f=>f.homeId===S.club||f.awayId===S.club,miennes=toutes.filter(mien).slice(0,4),fixtures=toutes.filter(f=>!mien(f));
 const reste=Math.max(1,__n-miennes.length),pas=Math.max(1,Math.floor(fixtures.length/reste));
 const jouer=(g,i,ancien)=>{const f={...g,id:'conquete-'+i,week:S.round};
  for(const id of [f.homeId,f.awayId]){CDFranceCareer.ensureAISheet(S.clubs[id]);for(const p of S.clubs[id].players){p.condition=100;p.injury=0;p.suspension=0}}
  S.worldMode.fixtures.push(f);let x=(1000+i)>>>0;Math.random=()=>{x=(Math.imul(x,1664525)+1013904223)>>>0;return x/4294967296};
  globalThis.nativeAncienConqueteObtenue=ancien;const l=createRugbyMatch([f.homeId,f.awayId],null,!mien(f));
  for(let n=0;!l.finished&&n<700;n++){l.paused=false;advanceRugby(l)}
  return{fini:l.finished,version:l.conqueteVersion||0,score:l.score,textes:l.events.map(e=>e.text).join('|'),retire:S.worldMode.fixtures.splice(S.worldMode.fixtures.indexOf(f),1).length,stats:l.stats.map(s=>({...s})),events:l.events.filter(e=>e.obtenue).map(e=>e.obtenue)}};
 const alea=Math.random;
 try{for(let i=0;i<__n;i++){const f=i<miennes.length?miennes[i]:fixtures[((i-miennes.length)*pas)%fixtures.length];out.push([jouer(f,i,true),jouer(f,i,false)])}}
 finally{Math.random=alea;delete globalThis.nativeAncienConqueteObtenue}
 return out})()`,Math.max(600000,N*6000));
const tot={scrums:[0,0,0],lineouts:[0,0,0]};
let releves=0;
for(const [avant,apres] of res){
 assert.ok(avant.fini&&apres.fini,'match terminé');
 assert.strictEqual(avant.version,0,'sans la marque : aucun champ');
 assert.strictEqual(apres.version,1);
 assert.deepStrictEqual(apres.score,avant.score,'même score');
 assert.strictEqual(apres.textes,avant.textes,'même déroulé');
 for(let s=0;s<2;s++){const a=avant.stats[s],b=apres.stats[s];
  for(const c of ['scrums','lineouts']){
   assert.strictEqual(a[c+'Obtenues'],undefined);
   assert.strictEqual(b[c],a[c],'mêmes introductions');
   assert.strictEqual(b[c+'Won'],a[c+'Won']+(b[c+'Obtenues']||0),'gagnées = conservées + pénalités obtenues');
   assert.ok(b[c+'Won']<=b[c]);
   if(c==='lineouts'&&Object.hasOwn(b,'lineoutThrows')){releves++;
    assert.strictEqual(b.lineoutThrows,a.lineoutThrows+(b.lineoutsObtenues||0));
    assert.ok(b.lineoutsWon<=b.lineoutThrows&&b.lineoutThrows<=b.lineouts,'relevé des lancers valide');
   }
   tot[c][0]+=b[c];tot[c][1]+=a[c+'Won'];tot[c][2]+=b[c+'Won'];
  }
 }
 for(const [c,k] of [['scrums','melees'],['lineouts','touches']]){
  const n=(apres.stats[0][c+'Obtenues']||0)+(apres.stats[1][c+'Obtenues']||0);
  assert.strictEqual(apres.events.filter(x=>x===k).length,n,'chaque pénalité obtenue est portée au journal');
 }
}
assert.ok(releves>0,'au moins un match avec relevé des lancers');
const taux=(c,i)=>Math.round(tot[c][i]/tot[c][0]*1000)/10;
console.log(`conquête, ${res.length} matchs : mêlée ${taux('scrums',1)} % → ${taux('scrums',2)} %, touche ${taux('lineouts',1)} % → ${taux('lineouts',2)} % (${Math.round((Date.now()-debut)/1000)} s)`);
assert.ok(taux('scrums',2)>taux('scrums',1)+8,'mêlées');
assert.ok(taux('lineouts',2)>taux('lineouts',1)+2,'touches');
h.close();
