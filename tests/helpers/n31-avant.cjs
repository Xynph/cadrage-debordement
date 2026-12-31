'use strict';
// SONDE TEMPORAIRE (retirée avant relecture) : ancien code e2e29bc2 à côté du nouveau.
const {execFileSync}=require('node:child_process'),fs=require('node:fs'),path=require('node:path'),os=require('node:os');
module.exports=()=>{const d=path.join(os.tmpdir(),'n31-avant-'+process.pid);const racine=path.resolve(__dirname,'../..');
 execFileSync('git',['fetch','-q','--depth=1','https://github.com/Xynph/cadrage-debordement','e2e29bc2803c6ae5827f08411af8c966489f34b1'],{cwd:racine,stdio:'inherit'});
 execFileSync('git',['worktree','add','-q','--detach',d,'FETCH_HEAD'],{cwd:racine,stdio:'inherit'});return d;};
