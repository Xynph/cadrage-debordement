'use strict';
const assert=require('node:assert/strict');
const fs=require('node:fs');
const path=require('node:path');
const {settleClubMeetings}=require('./club-meetings.cjs');

function worker(t){
 const os=require('node:os'),root=fs.mkdtempSync(path.join(os.tmpdir(),'cd-individual-')),engine=path.join(root,'app/engine');fs.mkdirSync(engine,{recursive:true});
 for(const name of fs.readdirSync(path.resolve(__dirname,'../../native/engine')))if(/\.(cjs|json)$/.test(name))fs.copyFileSync(path.resolve(__dirname,'../../native/engine',name),path.join(engine,name));
 const manifest=path.join(engine,'native-systems.cjs'),text=fs.readFileSync(manifest,'utf8');if(!text.includes("require('./player-match-history.cjs')"))fs.writeFileSync(manifest,text.replace('const domains={',"const domains={playerMatchHistory:require('./player-match-history.cjs'),"));
 const {createBridge}=require(path.join(engine,'worker.cjs')),options={dataDir:path.join(root,'profile'),distDir:path.resolve(__dirname,'../../dist'),seed:827381,now:1700000000000};let bridge=createBridge(options),serial=0;
 const raw=(command,payload={})=>bridge.handle({id:++serial,command,payload}),good=(command,payload={})=>{const r=raw(command,payload);assert.equal(r.ok,true,command+': '+r.error);return r.model;};
 t.after(()=>{bridge.close();fs.rmSync(root,{recursive:true,force:true});});settleClubMeetings(good('new_career',{mode:'world-champ',club:0}),(command,payload)=>good(command,payload));
 return {root,raw,good,restart:()=>{bridge.close();bridge=createBridge({...options,seed:1,now:1});},export:()=>good('export').meta.exportText};
}

module.exports={worker};
