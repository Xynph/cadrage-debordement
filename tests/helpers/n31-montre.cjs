'use strict';
// SONDE TEMPORAIRE : effet de « jouer la montre » sur beaucoup de graines, racine du code en argument.
const fs=require('node:fs'),path=require('node:path');const R=process.argv[2];
const {context}=require(path.join(R,'tests/monde-harness.cjs'));
const src=fs.readFileSync(path.join(R,'tests/match-consignes-direct.cjs'),'utf8');
const USER=102,MINUTE=50;const JOUER=eval(src.match(/const JOUER = (`[\s\S]*?`);\n/)[1]);
const N=Number(process.argv[3]);const h=context(827381,{club:USER,console:false});h.ctx.__setSeed=s=>h.setSeed(s);
const out=[],crypto=require('node:crypto');let sig='';
for(let m=0;m<24;m++){h.toMatch();const pair=JSON.parse(h.run('JSON.stringify(nextMatch())'));
 h.ctx.__clubs=Object.fromEntries(pair.map(id=>[id,h.run('JSON.stringify(S.clubs['+id+'])')]));h.ctx.__base=JSON.parse(h.run(`JSON.stringify(buildSheet(S.clubs[${USER}],S.lineup,S.reserves))`));h.ctx.__pair=pair;
 sig+=crypto.createHash('md5').update(JSON.stringify([h.ctx.__clubs,h.ctx.__base])).digest('hex').slice(0,4)+' ';
 for(let s=0;s<N;s++){const seed=s<8?((m*10+s)*7919+13)>>>0:((m*1000+s)*104729+77)>>>0;const r=[null,{axe:'finDeMatch',v:'montre'}].map(c=>{h.ctx.__cfg=c;return JSON.parse(h.run(`(${JOUER})(__pair,${seed},__cfg)`))});out.push([s<8,r[1].d.encaisses-r[0].d.encaisses,r[1].d.points-r[0].d.points,r[1].d.actions-r[0].d.actions,r[0].d.encaisses])}
 if(m<23)h.week(1)}
h.close();
const st=(l,i)=>{const v=l.map(x=>x[i]),m=v.reduce((a,b)=>a+b,0)/v.length;return m.toFixed(3)+' ± '+(Math.sqrt(v.reduce((a,b)=>a+(b-m)**2,0)/(v.length-1)/v.length)).toFixed(3)};
for(const [n,l] of [['essai (192)',out.filter(x=>x[0])],['autres graines',out.filter(x=>!x[0])],['tout',out]])if(l.length)console.log(process.argv[4],n,l.length,'encaissés',st(l,1),'marqués',st(l,2),'actions',st(l,3),'base encaissés',st(l,4));
console.log(process.argv[4],'état des clubs par affiche',sig);
