const fs=require('fs');const {ouvrir,jusquAuMatch}=require('../tests/helpers/carriere-monde.cjs');
const j=ouvrir({seed:12345});const brut=j.call('new_career',{mode:'world-champ',club:102,start:'premiers-clubs'});
const w=(n,m)=>{fs.writeFileSync(process.env.CAP_MODELES+'/'+n+'.json',JSON.stringify(m));console.log(n,m.meta.calendarToday,(m.amicaux||[]).map(a=>a.date+':'+(a.score||'')).join(' '),!!m.next,!!m.decisions?.preparation,m.history.length,JSON.stringify(m.clubLife.reprise.decisions?.map(d=>[d.key,d.pending,d.editable])))};
w('m0',brut);let m=j.regler(brut);let a=false,h=false,g=false,p=false;
for(let i=0;i<69;i++){const t=m.meta.calendarToday;
 if(!a&&(m.amicaux||[]).length){a=true;w('m1',m)}
 if(a&&!h&&m.history.length){h=true;w('m2',m)}
 if(a&&!g&&m.amicaux?.every(x=>x.played)&&!m.next){g=true;w('m3',m)}
 if(m.decisions?.preparation&&!p){p=true;w('m4',m);break}
 if(m.meta.calendarCadence?.matchReady)break;
 m=j.call('advance_day',{fromDate:t});m=j.regler(m);}
process.exit(0)
