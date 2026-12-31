const os=require('os'),fs=require('fs'),path=require('path');const {createBridge}=require(process.argv[2]+'/native/engine/worker.cjs');
const d=fs.mkdtempSync(path.join(os.tmpdir(),'n31-'));
const b=createBridge({dataDir:d,seed:777,dailyCalendar:true,mandatoryPress:true,internationalCareer:true,matchHighlights:'dynamique',journal:true,deferredCommits:true});
let id=0;const c=(k,p={})=>{const t=performance.now(),r=b.handle({id:++id,command:k,payload:p});console.log(k,JSON.stringify(p),Math.round(performance.now()-t),'ms',r.ok,r.error||'');return r.model};
c('snapshot');c('new_career',{club:102,mode:'world-champ'});c('new_career',{club:102,mode:'world-champ',start:'veille'});
b.close();fs.rmSync(d,{recursive:true,force:true});
