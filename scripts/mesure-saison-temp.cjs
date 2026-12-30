// Mesure jetable : lettres hebdomadaires d'une saison, tournure avant (f) et après (t).
const racine=require('node:path').resolve(__dirname,'..'),{ouvrir,jouerLeMatch,creer}=require(racine+'/tests/helpers/carriere-monde.cjs');
const DATA=require(racine+'/native/engine/club-mail.json'),R=require(racine+'/native/engine/club-mail-routine.json');
const t0=Date.now(),limite=Number(process.argv[3]||540)*1000,club=Number(process.argv[4]||29),seed=Number(process.argv[5]||3);
const jeu=ouvrir({testVm:true,hebdomadaire:true,rapide:true,seed});
let m=jeu.regler(jeu.call('new_career',{mode:'world-champ',club,start:'premiers-clubs',varyCurrent:true,detailedLeagues:['elite','accession','nationale']}));
const run=s=>jeu.bridge.vm.run(s),jour=()=>run('CDWorldCareer.calendarToday(S)'),debut=jour(),vus=new Map();
const relever=()=>{for(const x of JSON.parse(run(`JSON.stringify(nativeSystems.domain('clubMail').project(S).mails.map(p=>{const b=S.clubMail.mails.find(z=>z.id===p.id)||{};return {id:p.id,type:p.type,date:p.date,f:b.f,t:b.t,cas:b.vars?.cas,cause:b.vars?.cause_t,impact:b.vars?.impact_t,sujet:p.sujet,corps:p.corps}}))`)))if(!vus.has(x.id))vus.set(x.id,x)};
let err=null;
try{for(let g=0;g<600&&Date.now()-t0<limite;g++){m=jeu.regler(m);if(m.meta.phase==='ended')break;
 if(m.meta.calendarCadence?.matchReady&&m.next)m=jouerLeMatch(jeu,m);else if(m.meta.calendarCadence?.canAdvance!==false)m=jeu.call('advance_day',{fromDate:m.meta.calendarToday});else break;
 if(g%8===0)relever();}}catch(e){err=String(e.message).slice(0,300)}
relever();
const stats=l=>{const n={};let ecart=1e9;const der={};l.forEach((k,i)=>{n[k]=(n[k]||0)+1;if(der[k]!==undefined)ecart=Math.min(ecart,i-der[k]);der[k]=i});return `${Object.keys(n).length} / ${Math.max(...Object.values(n))} / ${ecart===1e9?'—':ecart}`};
const L=[...vus.values()].sort((a,b)=>a.date<b.date?-1:a.date>b.date?1:Number(a.id.slice(5))-Number(b.id.slice(5)));
console.log('SAISON',debut,'→',jour(),L.length,'lettres',Math.round((Date.now()-t0)/1000)+'s',err||'');
console.log('| Lettre | Reçues | Avant (tournures / plus répétée / plus petit écart) | Après |');
for(const type of Object.keys(R.courrier)){const l=L.filter(x=>x.type===type&&x.t!==undefined);if(!l.length)continue;console.log(`| ${type} | ${l.length} | ${stats(l.map(x=>x.f))} | ${stats(l.map(x=>(x.cas||'')+x.t))} |`);}
const b=L.filter(x=>x.type==='blessure');console.log('blessure suite',stats(b.filter(x=>x.impact!==undefined).map(x=>x.impact)),'cause',stats(b.filter(x=>x.cause!==undefined).map(x=>x.cause)));
for(const x of L.filter(x=>x.t!==undefined&&R.courrier[x.type]).slice(-60))console.log(`[${x.type} ${x.date}] ${x.sujet}\n   ${x.corps.replace(/\n/g,' / ')}`);
jeu.fermer();
