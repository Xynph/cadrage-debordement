'use strict';
const a=require('node:assert/strict');
const fs=require('node:fs');
const path=require('node:path');
const {settleClubMeetings}=require('./club-meetings.cjs');

function workerFixture(t,club=0){
 const os=require('node:os'),root=fs.mkdtempSync(path.join(os.tmpdir(),'cd-interclub-')),engine=path.join(root,'app/engine');fs.mkdirSync(engine,{recursive:true});
 for(const name of fs.readdirSync(path.resolve(__dirname,'../../native/engine')))if(/\.(cjs|json)$/.test(name))fs.copyFileSync(path.resolve(__dirname,'../../native/engine',name),path.join(engine,name));
 // Achats immédiats (période des mutations ouverte toute la saison) : ces tests portent sur l'écriture atomique et la
 // reprise ; l'accord différé hors période est vérifié par tests/calendrier-mutations.cjs.
 const vente=path.join(engine,'vente-joueurs.json'),reglages=JSON.parse(fs.readFileSync(vente,'utf8'));reglages.fenetres.mode='saison';fs.writeFileSync(vente,JSON.stringify(reglages));
 // Calendrier « semaines » (ancien comportement : transfert immédiat) ; l'accord exécuté au changement de saison (v2) est
 // vérifié par tests/calendrier-mutations.cjs et tests/clubs-geres-mutations.cjs.
 const cal=path.join(engine,'calendrier-mutations.json'),rc=JSON.parse(fs.readFileSync(cal,'utf8'));rc.clubsGeres.calendrier='semaines';fs.writeFileSync(cal,JSON.stringify(rc));
 const system=path.join(engine,'native-systems.cjs');fs.writeFileSync(system,fs.readFileSync(system,'utf8').replace('const domains={',"const domains={interclubMarket:require('./interclub-market.cjs'),"));
 const {createBridge}=require(path.join(engine,'worker.cjs')),opts={dataDir:path.join(root,'profile'),distDir:path.resolve(__dirname,'../../dist'),seed:827381,now:1794178800000};let b=createBridge(opts),n=0;
 const raw=(command,payload={})=>b.handle({id:++n,command,payload}),go=(command,payload={})=>{const r=raw(command,payload);a.equal(r.ok,true,command+': '+r.error);return r.model;};
 t.after(()=>{b.close();fs.rmSync(root,{recursive:true,force:true});});settleClubMeetings(go('new_career',{mode:'world-champ',club}),(command,payload)=>go(command,payload));
 return {raw,go,model:()=>go('snapshot').clubLife.interclubMarket,state:()=>JSON.parse(go('export').meta.exportText).state,export:()=>go('export').meta.exportText,disk:()=>fs.readFileSync(path.join(root,'profile/PrototypeGodot/donnees.json')),file:path.join(root,'profile/PrototypeGodot/donnees.json'),restart:()=>{b.close();b=createBridge({...opts,seed:1,now:1});}};
}

module.exports={workerFixture};
