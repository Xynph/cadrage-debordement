'use strict';
// Preuve temporaire (retirée avant relecture) : règles éteintes, main et cette branche jouent la même carrière au bit près.
const {test}=require('node:test'),assert=require('node:assert/strict'),{spawnSync,spawn}=require('node:child_process'),path=require('node:path'),fs=require('node:fs');
const ici=path.resolve(__dirname,'..'),main='/tmp/rl27-main',G='4242',sh=(c,a)=>{const r=spawnSync(c,a,{cwd:ici,encoding:'utf8'});if(r.status)throw Error(a.join(' ')+(r.stdout+r.stderr).slice(-900));};
test('identique à main, graine '+G,{timeout:890000},async()=>{
 if(!fs.existsSync(main)){sh('git',['fetch','--depth=1','origin','cb65c402b82f328ba31974cc603a30cea2153832']);sh('git',['worktree','add','--detach',main,'FETCH_HEAD']);if(fs.existsSync(ici+'/node_modules'))fs.symlinkSync(ici+'/node_modules',main+'/node_modules');}
 fs.copyFileSync(ici+'/scripts/tmp-identite.cjs',main+'/scripts/tmp-identite.cjs');
 const f=n=>'/tmp/id-'+n+'-'+G+'.json',lance=(cwd,n)=>new Promise((ok,non)=>{let t='';const e=spawn(process.execPath,['--max-old-space-size=3500','scripts/tmp-identite.cjs',G,f(n)],{cwd});e.stderr.on('data',d=>t+=d);e.on('exit',c=>c?non(Error(n+t.slice(-1500))):ok());});
 await Promise.all([lance(main,'main'),lance(ici,'branche')]);
 const [a,b]=['main','branche'].map(n=>JSON.parse(fs.readFileSync(f(n),'utf8')));let n=0;
 for(let i=0;i<a.length;i++){const d=[...new Set([...Object.keys(a[i].e),...Object.keys(b[i].e)])].filter(k=>a[i].e[k]!==b[i].e[k]);if(a[i].graine!==b[i].graine)d.push('hasard');n+=d.length;console.log('IDENT graine '+G+' '+a[i].n+' : '+(d.length?'DIFFÉRENT '+d:'identique ('+Object.keys(a[i].e).length+' sections, hasard)'));}
 assert.equal(n,0);
});
