'use strict';
// Preuve temporaire (retirée avant relecture) : règle éteinte, deux saisons jouées par main et par cette branche, au bit près.
const {test}=require('node:test'),assert=require('node:assert/strict'),{spawnSync,spawn}=require('node:child_process'),path=require('node:path'),fs=require('node:fs');
const ici=path.resolve(__dirname,'..'),main='/tmp/rl27-main',GRAINE=4242,sh=(c,a,cwd=ici)=>{const r=spawnSync(c,a,{cwd,encoding:'utf8',maxBuffer:1e9});if(r.status)throw Error(c+' '+a.join(' ')+'\n'+(r.stdout+r.stderr).slice(-1500));return r.stdout;};
test('identique à main, saison 1, graine '+GRAINE,{timeout:890000},async()=>{
 if(!fs.existsSync(main)){sh('git',['fetch','--depth=1','origin','8440c6365e579d040a72fa645d22616640cd13b2']);sh('git',['worktree','add','--detach',main,'FETCH_HEAD']);if(fs.existsSync(ici+'/node_modules'))fs.symlinkSync(ici+'/node_modules',main+'/node_modules');}
 const f=n=>'/tmp/ident-'+n+'-'+GRAINE+'.json',lance=(cwd,n)=>new Promise((ok,non)=>{let t='';const e=spawn(process.execPath,['--max-old-space-size=3500','scripts/carriere-chrono.cjs','--graine',GRAINE,'--saisons','1','--depuis','1','--sortie',f(n)],{cwd,env:{...process.env,CD_REPRISES:'/tmp/rl27-ident-reprises'}});e.stdout.on('data',d=>t+=d);e.stderr.on('data',d=>t+=d);e.on('exit',c=>c?non(Error(n+t.slice(-1500))):ok());});
 await Promise.all([lance(main,'main'),lance(ici,'branche')]);
 const r=spawnSync(process.execPath,['scripts/carriere-chrono.cjs','--comparer',f('main'),f('branche')],{cwd:ici,encoding:'utf8'});console.log('IDENT graine '+GRAINE+'\n'+r.stdout);assert.equal(r.status,0,r.stdout);
});
