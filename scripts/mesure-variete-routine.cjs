// textes des lettres par type sur une saison ; usage: node var.cjs <racine> <graine> <sortie>
const [,,racine,graine,sortie]=process.argv;
const M=require(require('path').resolve(__dirname,'..')+'/tests/helpers/carriere-monde.cjs'),fs=require('fs');
const jeu=M.ouvrir({testVm:true,rapide:true,partieJoueur:true,seed:Number(graine)});
const vus=new Map(),T=['meteo','pelouse','affluence','rivaux','echos_mercato'];const t0=Date.now();
const lire=()=>{for(const m of jeu.bridge.vm.run(`JSON.parse(JSON.stringify((S.clubMail?.mails||[]).filter(m=>${JSON.stringify(T)}.includes(m.type)).map(m=>({id:m.id,type:m.type,date:m.date,f:m.f,t:m.t,vars:m.vars}))))`))vus.set(m.id,m)};
let m=jeu.call('new_career',{mode:'world-champ',club:29,start:'veille'}),fin='';
try{for(let i=0;i<400&&Date.now()-t0<1500000;i++){m=jeu.regler(m);lire();if(m.meta.canAdvanceSeason||m.next==null&&i>200)break;
 if(m.meta.calendarCadence?.matchReady)m=M.jouerLeMatch(jeu,m);else m=jeu.call('advance_day',{fromDate:m.meta.calendarToday});}}catch(e){fin=e.message}
lire();fs.writeFileSync(sortie,JSON.stringify({au:m.meta.calendarToday,fin,s:Math.round((Date.now()-t0)/1000),mails:[...vus.values()]}));console.log('VARIETE '+fs.readFileSync(sortie,'utf8'));process.exit(0)
