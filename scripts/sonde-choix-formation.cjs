'use strict';
// Sonde des vrais choix (entraînement et centre de formation, choix-formation.cjs). Lecture et simulation seules.
//   node scripts/sonde-choix-formation.cjs semaines          toutes les semaines possibles (6 jours libres, 2 cases) avant / après
//   node scripts/sonde-choix-formation.cjs groupe [graine]   effectif du club après 30 semaines : semaine du staff, travail et récupération alternés
//   node scripts/sonde-choix-formation.cjs centre [graine]   accompagnement, spécialisation, départs, éducateurs, avant / après
//   node scripts/sonde-choix-formation.cjs stage [graine]    stage U20 : les mêmes jeunes avec et sans stage, 12 semaines plus tard
const P=require('../native/engine/calendar-planning.cjs');
const {REGLES}=require('../native/engine/choix-formation.cjs');
const [mode='semaines',g='4242']=process.argv.slice(2),graine=Number(g);
const BORNES={fatigue:8,condition:5,avants:12,arrieres:12,cohesion:6,blessure:4,moral:2},BON=a=>a==='fatigue'||a==='blessure'?-1:1;
const FAM=['strength','team','skills','kicking','tactics','video','speed'];

function semaines(){
 const jours=['2026-09-21','2026-09-22','2026-09-23','2026-09-24','2026-09-25','2026-09-27'];
 const effets=(c,rep)=>P.weekEffects(FAM.concat('recovery').flatMap(k=>Array.from({length:c[k]||0},(_,i)=>({date:jours[i%6],kind:k,label:k}))),'2026-09-23',false,rep).effects;
 for(const [nom,rep]of [['avant',null],['apres',P.REPETITION]]){
  const std=effets({strength:1,team:1,video:1,kicking:1,skills:1,tactics:1,speed:1,recovery:1},rep);
  for(const ligne of ['avants','arrieres']){
   const axes=['fatigue','condition',ligne,'cohesion','blessure','moral'],front={};let n=0,plafonds=0,dominent=0,ex='';
   const essai=c=>{n++;const e=effets(c,rep),k=axes.filter(a=>e[a]*BON(a)>=BORNES[a]).length;
    if(k>plafonds){plafonds=k;ex=JSON.stringify(c)+' '+JSON.stringify(e);}
    front[e.fatigue]=Math.max(front[e.fatigue]??-99,e[ligne]);
    if(axes.every(a=>e[a]*BON(a)>=std[a]*BON(a))&&axes.some(a=>e[a]!==std[a]))dominent++;};
   // Jour de match : activation (vitesse) ; les 12 autres cases sont toutes remplies.
   const aller=(i,reste,c)=>{if(i===FAM.length){essai({...c,speed:c.speed+1,recovery:reste});return;}for(let k=0;k<=reste;k++)aller(i+1,reste-k,{...c,[FAM[i]]:k});};
   aller(0,12,{});
   console.log(nom,ligne,'| semaines pleines',n,'| plafonds atteints ensemble',plafonds+'/6','| meilleures que la semaine standard sur tout',dominent);
   console.log('   progression maximale selon la fatigue',Object.keys(front).map(Number).sort((a,b)=>a-b).filter(f=>f%2===0).map(f=>f+':'+front[f]).join('  '));
   console.log('   exemple',ex);
  }
 }
}
function ouvrir(regle){
 const H=require('../tests/helpers/carriere-monde.cjs'),jeu=H.ouvrir({testVm:true,hebdomadaire:true,rapide:true,seed:graine,choixFormation:regle});
 let model=H.creer(jeu,102);const run=x=>jeu.bridge.vm.run(x),lire=x=>JSON.parse(run('JSON.stringify('+x+')'));
 const ctx=()=>lire('({season:S.season,week:S.franceMode?.week??S.round,club:S.club})');
 jeu.call('academy_activate',{...ctx(),confirmed:true});
 return {H,jeu,run,lire,ctx,model};
}
function groupe(){
 const {jeu,run,lire}=ouvrir(true),etat=run('JSON.stringify(S)');
 const plans={staff:{strength:1,team:1,video:1,kicking:1,skills:1,tactics:1,speed:1,recovery:1},alternance:{strength:1,team:3,skills:2,speed:1,recovery:6},fraicheur:{speed:1,skills:1,tactics:2,video:2,recovery:2},travail:{strength:2,team:2,skills:2,kicking:2,speed:2,tactics:1,video:1,recovery:1}};
 const jours=['2026-09-21','2026-09-22','2026-09-23','2026-09-24','2026-09-25','2026-09-27'];
 for(const [nom,rep]of [['avant',null],['apres',P.REPETITION]])for(const [plan,c]of Object.entries(plans)){
  const e=P.weekEffects(Object.entries(c).flatMap(([kind,n])=>Array.from({length:n},(_,i)=>({date:jours[i%6],kind,label:kind}))),'2026-09-23',false,rep).effects;
  run('S=JSON.parse('+JSON.stringify(etat)+')');jeu.bridge.vm.setSeed(graine);if(!rep)run('delete S.choixFormation');if(process.argv[4])run('CDChoixFormation.REGLES.entrainement.progression.pente='+Number(process.argv[4]));
  // Match chaque semaine : 80 minutes pour les 15 mieux notés (charge +18, condition −25), comme le relevé du match.
  const r=lire(`(()=>{const L=S.clubs[S.club].players,quinze=[...L].sort((a,b)=>b.rating-a.rating).slice(0,15),N=()=>L.reduce((n,p)=>n+p.rating+(p.dev?.xp||0),0),a=N();let f=0,co=0,bl=0;
   for(let w=0;w<30;w++){nativeProgrammeDesactive=false;nativeProgrammeEffets={season:S.season,round:S.round,effects:${JSON.stringify(e)}};S.trained=false;const sains=L.filter(p=>!p.injury);trainWeek();bl+=sains.filter(p=>p.injury).length;
    f+=quinze.reduce((n,p)=>n+(p.physicalLoad?.fatigue||0),0)/15;co+=quinze.reduce((n,p)=>n+p.condition,0)/15;for(const p of quinze)if(!p.injury){ensurePhysicalLoad(p).fatigue=Math.min(100,p.physicalLoad.fatigue+18);p.condition=Math.max(20,p.condition-25);}}
   return {fatigue:f/30,condition:co/30,niveau:N()-a,blesses:bl};})()`);
  console.log(nom,'graine',graine,plan.padEnd(10),'| fatigue du XV',r.fatigue.toFixed(1),'| condition',r.condition.toFixed(1),'| niveau gagné par le groupe',r.niveau.toFixed(1),'| blessés',r.blesses,'|',JSON.stringify(e));
 }
 jeu.fermer();
}
function centre(){
 for(const regle of [false,true]){
  const {jeu,run,lire}=ouvrir(regle);console.log('==',regle?'APRES':'AVANT','graine',graine);
  const etat=run('JSON.stringify(S)');
  // Dix semaines sur le même jeune : accompagné chaque semaine (ou spécialisé), réservoir versé à la fin.
  const essai=(focus,prog)=>{run('S=JSON.parse('+JSON.stringify(etat)+')');jeu.bridge.vm.setSeed(7);
   return lire(`(()=>{const p=S.development.academy.filter(p=>!p.injury&&p.age<=18&&p.dev.potential-p.rating>=12).sort((a,b)=>a.id<b.id?-1:1)[0];
    nativeAttributeStore.complete(S);const q=()=>nativeAttributeStore.project(p).attributesV2,a={...q()},n=p.rating,x=p.dev.xp||0;
    ${prog?`CDEspoirsDynamicsV90V94.specialize(S,p.id,${JSON.stringify(prog)},()=>true);`:''}
    for(let w=0;w<10;w++){${focus?`S.v72Youth.mentors.unshift({id:p.id,focus:${JSON.stringify(focus)},season:S.season,week:S.franceMode?.week??S.round,done:false});`:''}S.trained=false;trainWeek();p.injury=0;}
    const gagne=p.rating+(p.dev.xp||0)-n-x;for(let k=0;k<4;k++)growPlayer(p,1,false);nativeInSeasonDevelopment.liberer(p);const b=q(),d={};for(const k in b)d[k]=b[k]-a[k];
    if(${!!prog}){S.phase='ended';const r=p.rating;CDEspoirsDynamicsV90V94.seasonEnd(S);d.offert=p.rating-r;}
    return {poste:p.pos,gagne:Math.round(gagne*100)/100,d};})()`);};
  const somme=(d,l)=>l.reduce((t,k)=>t+(d[k]||0),0),F=(familles,r)=>Object.entries(familles).map(([n,l])=>n+' '+somme(r.d,l)).join(', ');
  for(const f of ['technique','mental','physique']){const r=essai(f,null);console.log('accompagnement',f,'| niveau gagné',r.gagne,'| points par famille :',F(REGLES.accompagnement.familles,r));}
  for(const f of ['puissance','vitesse','endurance','technique']){const r=essai(null,f);console.log('spécialisation',f,'| niveau offert à la clôture',r.d.offert,'| points par famille :',F(REGLES.specialisation.familles,r));}
  // Clôture du centre selon ce que le manager protège.
  const depart=garde=>{run('S=JSON.parse('+JSON.stringify(etat)+')');return lire(`(()=>{const D=CDEspoirsDynamicsV90V94,o=D.offers(S);let paye=0;S.clubs[S.club].cash=1e8;
   for(const x of o){const c=S.clubs[S.club].cash;if(${JSON.stringify(garde)}==='fideliser')D.retain(S,x.id,x.clubs[0].club,()=>true);if(${JSON.stringify(garde)}==='contrat')CDEspoirsPathwaysV78V81.contract(S,x.id,3,()=>true);paye+=c-S.clubs[S.club].cash;}
   S.phase='ended';const n=S.development.academy.length,c=S.clubs[S.club].cash,ids=new Set(S.development.academy.map(p=>p.id));CDNativeAcademy.cloreSaison(S);
   return {convoites:o.length,paye,departs:n-S.development.academy.length,indemnites:S.clubs[S.club].cash-c};})()`);};
  for(const x of ['rien','fideliser','contrat'])console.log('convoités :',x,JSON.stringify(depart(x)));
  for(const [f,c]of [[0,1],[0,2],[0,3],[1,1]]){run('S=JSON.parse('+JSON.stringify(etat)+')');
   console.log('installations',f,'éducateurs',c,'| niveau moyen gagné à la rentrée',lire(`(()=>{const T=()=>S.development.academy.reduce((n,p)=>n+p.rating+(p.dev.xp||0),0)/S.development.academy.length;S.v78to81.facilities=${f};S.v78to81.coaches=${c};const a=T();CDEspoirsPathwaysV78V81.year(S,S.season-1);return Math.round((T()-a)*100)/100;})()`));}
  jeu.fermer();
 }
}
function stage(){
 for(const regle of [false,true]){
  const {jeu,run,lire}=ouvrir(regle);
  // Matchs des jeunes et séances du centre seuls (tout le reste du monde attend) : `semaines` semaines d'affilée.
  run(`function sondeSemaines(n){for(let w=0;w<n;w++){sondeJour+=7;nativeSystems.domain('youthMatches').process(S,sondeJour);for(const p of S.development.academy){developmentTraining(p,'normal');p.condition=Math.min(100,p.condition+10);}}}
   function sondeRang(){return S.development.academy.filter(p=>p.age<=20&&!p.injury&&p.dev.potential-p.rating>=4).sort((a,b)=>CDNativeAcademy.minutes(S,b.id)-CDNativeAcademy.minutes(S,a.id)||(a.id<b.id?-1:1)).map(p=>p.id);}
   globalThis.sondeJour=Math.floor(Date.UTC(2025+S.season,6,1)/864e5);sondeSemaines(16);`);
  const etat=run('JSON.stringify(S)'),jour=run('sondeJour');
  for(const k of ['titulaires','remplacants'])for(const avec of [false,true]){
   run('S=JSON.parse('+JSON.stringify(etat)+');sondeJour='+jour);jeu.bridge.vm.setSeed(7);
   const r=lire(`(()=>{const l=sondeRang(),ids=${k==='titulaires'}?l.slice(0,5):l.slice(-5),M=()=>ids.map(id=>S.development.academy.find(p=>p.id===id)).map(p=>[p.rating+(p.dev.xp||0)+(p.dev.specialization?.xp||0),CDNativeAcademy.minutes(S,p.id)]),a=M();
    if(${avec})for(const id of ids)if(!CDEspoirsPathwaysV78V81.u20(S,id,()=>true))throw Error('stage refusé');
    sondeSemaines(12);const b=M();return [0,1].map(i=>b.reduce((n,x,j)=>n+x[i]-a[j][i],0)/ids.length);})()`);
   console.log(regle?'APRES':'AVANT','graine',graine,k.padEnd(11),avec?'avec stage':'sans stage','| niveau +'+r[0].toFixed(2),'| minutes en 12 semaines',Math.round(r[1]));
  }
  jeu.fermer();
 }
}
({semaines,groupe,centre,stage})[mode]();
