'use strict';
// SONDE TEMPORAIRE : déroulé exact de match-consignes-direct (toutes les consignes), écarts de points gardés.
const fs=require('node:fs'),path=require('node:path'),crypto=require('node:crypto');const [,,R,D,N,nom]=process.argv;
let src=fs.readFileSync(path.join(R,'tests/match-consignes-direct.cjs'),'utf8').replace("require('./monde-harness.cjs')",'require('+JSON.stringify(path.join(R,'tests/monde-harness.cjs'))+')');
src=src.slice(0,src.indexOf("test('Chaque consigne")).replace('for (let s = 0; s < GRAINES; s++)',`for (let s = ${D}; s < ${+D+ +N}; s++)`)
 .replace('h.ctx.__pair = pair;',"h.ctx.__pair = pair; globalThis.sig=(globalThis.sig||'')+require('node:crypto').createHash('md5').update(JSON.stringify([h.ctx.__clubs,h.ctx.__base])).digest('hex').slice(0,4)+' ';")+'\nreturn mesurer();';
const X=new Function('require',src)(require),b=X.base,v=X['finDeMatch=montre'].map((x,i)=>x.d.encaisses-b[i].d.encaisses),n=v.length,m=v.reduce((a,c)=>a+c,0)/n;
console.log(nom,'graines',D+'+'+N,n,'encaissés',m.toFixed(3),'±',Math.sqrt(v.reduce((a,c)=>a+(c-m)**2,0)/(n-1)/n).toFixed(3),'par affiche',Array.from({length:24},(_,k)=>v.slice(k*N,(k+1)*N).reduce((a,c)=>a+c,0)).join(' '));
console.log(nom,'clubs',globalThis.sig);
