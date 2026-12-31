'use strict';
const {test}=require('node:test'),assert=require('node:assert/strict');
const fs=require('node:fs'),os=require('node:os'),path=require('node:path');
const {createBridge}=require('../native/engine/worker.cjs');
const {settleClubMeetings}=require('./helpers/club-meetings.cjs');
// La rencontre n'est plus projetée (écran « Préparer la suite » retiré) : la prochaine est lue au calendrier.
const nextFixture=m=>m.calendar.filter(f=>!f.played&&f.id&&(f.home?.id===m.club.id||f.away?.id===m.club.id)&&(!f.date||!m.meta.today||f.date>=m.meta.today)).sort((a,b)=>String(a.date).localeCompare(String(b.date)))[0];
test('mode Monde seul : trois intentions sans décision sportive ou financière',()=>{
 const b=createBridge({dataDir:fs.mkdtempSync(path.join(os.tmpdir(),'cd-planning-world-')),seed:27,now:1794178800000});let id=0;
 const go=(command,payload={})=>{const r=b.handle({id:++id,command,payload});assert.equal(r.ok,true,command+': '+r.error);return r.model;};
 try{
  let m=settleClubMeetings(go('new_career',{mode:'world-champ',club:0}),go);
  assert.equal(m.meta.legacyModes,false,'mode de production, sans activation historique');
  assert.ok(m.managerPlanning.available);
  const context=m.managerPlanning.context,fixtureId=nextFixture(m).id;
  const player=m.squad.find(p=>p.pos==='Pilier gauche');assert.ok(player);
  const saved=()=>JSON.parse(go('export').meta.exportText).state.managerPlanning;
  const before=JSON.parse(go('export').meta.exportText).state;
  m=go('manager_plan_lineup',{context,fixtureId,slot:0,playerId:player.id});
  assert.equal(saved().lineups[0].slots[0],player.id);
  m=go('manager_plan_scenario',{context,operations:[{kind:'renew',playerId:player.id,years:2,salary:3000,fee:0}]});
  assert.equal(m.managerPlanning.scenario.operations[0].available,true);
  m=go('manager_plan_goal',{context,metric:'lineouts',target:80});
  assert.equal(saved().goal.metric,'lineouts');
  const after=JSON.parse(go('export').meta.exportText).state;
  delete before.managerPlanning;delete after.managerPlanning;
  assert.deepEqual(after,before,'une intention ne change ni sélection réelle, ni économie, ni progression');
 }finally{b.close();}
});
