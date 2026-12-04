'use strict';
const assert=require('node:assert/strict');
const fs=require('node:fs');
const os=require('node:os');
const path=require('node:path');
const {createBridge}=require('../../native/engine/worker.cjs');

function openProfile(t){
 const folder=fs.mkdtempSync(path.join(os.tmpdir(),'cd-press-invitations-'));
 const dir=path.join(folder,'PrototypeGodot');
 const current=path.join(dir,'donnees.json');
 const backup=path.join(dir,'donnees-precedentes.json');
 const open=()=>createBridge({testVm:true,mandatoryPress:true,dataDir:dir,seed:20261110,now:1700000000000});
 let bridge=open(), sequence=0;
 const send=(command,payload={})=>bridge.handle({id:++sequence,command,payload});
 const good=(command,payload)=>{const result=send(command,payload);assert.equal(result.ok,true,result.error);return result.model;};
 const bytes=()=>[current,backup].map(file=>fs.existsSync(file)?fs.readFileSync(file):null);
 t.after(()=>{
  bridge.close();
  fs.rmSync(folder,{recursive:true,force:true});
 });
 return {send,good,bytes,current,get vm(){return bridge.vm;},reopen(){
  good('shutdown');
  assert.equal(fs.existsSync(path.join(dir,'profil.lock')),false);
  bridge=open();
  return good('snapshot');
 }};
}
function payload(model,invitationId){
 const press=model.clubLife.press;
 return {context:press.context,answers:press.conference.questions.map(q=>({questionId:q.id,answerId:'r4'})),
  ...(invitationId===undefined?{}:{invitationId})};
}

module.exports={openProfile,payload};
