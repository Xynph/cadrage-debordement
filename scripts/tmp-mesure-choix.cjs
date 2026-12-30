'use strict';
const R=require('node:path').resolve(__dirname,'..'),M=require(R+'/tests/helpers/carriere-monde.cjs'),P=require(R+'/native/engine/calendar-planning.cjs'),A=require(R+'/native/engine/alerte-postes.cjs');
const crypto=require('node:crypto');
const stats=l=>{const n=new Map();let gap=Infinity,suite=0;l.forEach((t,i)=>{const p=n.get(t);if(p){gap=Math.min(gap,i-p.at(-1));if(p.at(-1)===i-1)suite++;p.push(i);}else n.set(t,[i]);});return {affiches:l.length,differents:n.size,max:Math.max(0,...[...n.values()].map(x=>x.length)),ecartMin:gap===Infinity?null:gap,deSuite:suite};};
const esc=t=>t.replace(/[.*+?^${}()|[\]\\]/g,'\\$&');
const gabarits=l=>{const R=l.map(t=>[t,new RegExp('^'+esc(t).replace(/\\\{\w+\\\}/g,'.+?')+'$','u'),t.replace(/\{\w+\}/g,'').length]).sort((a,b)=>b[2]-a[2]);return x=>(R.find(r=>r[1].test(x))||['?? '+x])[0];};
const B=require(R+'/native/engine/bilan-seance.cjs').factory().MOTS,gabB=gabarits(Object.values(B).flat());
function saison(club,graine,minutes){
 const t0=Date.now(),jeu=M.ouvrir({testVm:true,rapide:true,seed:graine,mandatoryPress:false,internationalCareer:true}),vm=s=>jeu.bridge.vm.run(s),J=s=>JSON.parse(vm('JSON.stringify('+s+')')??'null');
 let m=M.creer(jeu,club);const gabR=gabarits(J('Object.values(STAFF_REASON_WORDS).flat().map(x=>x[0])'));let blesse=!!process.env.BLESSE;vm("reglerFeuille('staff')");
 const rA=[],rB=[],causes={},aAv=[],aAp=[],jours=[],seances=new Map(),bil=[];let vuCk=null,matchs=0,sansMot=0,ex=[];
 while((Date.now()-t0)/6e4<minutes){
  m=jeu.regler(m);if(m.meta.phase==='ended')break;const d=m.meta.calendarToday;
  // séances
  const faites=(m.calendarPlanning?.sessions||[]).filter(x=>x.date<d&&Date.parse(d)-Date.parse(x.date)<=14*864e5);
  vm('globalThis.__q='+JSON.stringify(JSON.stringify(faites.map(x=>({id:x.id,date:x.date,kind:x.kind,q:P.qualitesCamp(x)})))));
  const b=J("nativeSystems.domain('bilanSeance').lire(S,JSON.parse(__q),"+JSON.stringify(d)+")");
  for(const x of faites){if(!seances.has(x.id))seances.set(x.id,null);if(b?.[x.id]&&!seances.get(x.id)&&Date.parse(d)-Date.parse(x.date)<=7*864e5){seances.set(x.id,b[x.id]);bil.push(b[x.id]);}}
  // alertes
  const c=J("(()=>{const c=nativeSystems.domain('espoirsMatch').shortage(S);return c?{...c,avis:nativeSystems.domain('alertePostes').lire(S)}:null})()");
  const reste=c&&c.date?Math.round((Date.parse(c.date)-Date.parse(d))/864e5):null,ck=c&&reste>=0&&reste<=7?c.fixtureId+c.slots.map(x=>x.slot):null;
  if(jours.at(-1)!==d){
   if(ck&&(ck!==vuCk||reste===1))aAv.push([...new Set(c.slots.map(x=>x.label))].join(','));
   if(ck&&(c.avis?.date===d||reste===1))aAp.push([d,A.texte({match:'le match du '+c.date,liste:c.slots.map(x=>x.label).join(', '),places:c.slots.length,jeunes:c.youth,veille:reste===1,rang:c.avis?(reste===1?c.avis.v:c.avis.c)-1:0})]);
   vuCk=ck;jours.push(d);
  }
  if(m.meta.calendarCadence?.matchReady&&m.next){
   matchs++;if(blesse&&matchs===3){blesse=false;vm("S.clubs[S.club].players.filter(p=>p.pos==='Pilier droit').forEach(p=>{p.injury=11;p.injuryWeeks=11})");vm('autoLineup()');m=jeu.regler(jeu.call('snapshot'));}const Q=new Map(m.squad.map(p=>[p.id,p])),sheet=[...m.lineup,...(m.reserves||[])];
   for(const s of m.selection.slots){const y=Q.get(s.playerId);if(!y)continue;const n=p=>p.positionRatings?.[p.primaryPosition]??p.rating,ny=s.slot<15?(y.positionRatings?.[s.positionNumber]??y.rating):n(y);let best=null;
    for(const id in s.raisons||{}){const x=Q.get(id);if(x&&s.eligibleIds.includes(id)&&Math.round((n(x)-ny)/2)>=1&&(!best||n(x)>n(best)))best=x;}
    if(best){const w=s.raisonsMots?.[best.id];causes[s.raisons[best.id]]=(causes[s.raisons[best.id]]||0)+1;rA.push(s.raisons[best.id]);if(w){rB.push(w[0]);if(ex.length<12)ex.push(d+' n°'+(s.slot+1)+' '+w.join(' | '));}else sansMot++;}}
   m=M.jouerLeMatch(jeu,m);continue;}
  if(!m.meta.calendarCadence?.canAdvance)break;m=jeu.call('advance_day',{fromDate:d});
 }
 const formes=l=>l.map(t=>t.replace(/\d+/g,'0'));
 console.log('MESURE '+JSON.stringify({club,graine,fin:m.meta.calendarToday,phase:m.meta.phase,minutes:Math.round((Date.now()-t0)/6e3)/10,matchs,raisons:{avant:stats(rA),apres:stats(rB),tournures:stats(rB.map(gabR)),causes,sansMot,ex},seances:{total:seances.size,avecBilan:bil.length,avant:stats([...seances.keys()].map(()=>'Séance terminée')),apres:stats(bil),tournures:stats(bil.map(gabB)),ex:bil.slice(0,25)},alertes:{avant:aAv.length,apres:aAp.length,liste:aAv.slice(0,60),textes:stats(formes(aAp.map(x=>x[1]))),phrases:stats(aAp.map(x=>x[1].split(/[.]/)[0].replace(/le match du [\d-]+/,'M'))),ex:aAp.slice(0,14)}}));
 jeu.fermer();
}
function identite(){
 const jouer=ancien=>{const jeu=M.ouvrir({testVm:true,rapide:true,seed:11,mandatoryPress:false}),vm=s=>jeu.bridge.vm.run(s);let m=jeu.regler(jeu.call('new_career',{mode:'world-champ',club:102,start:'veille'}));vm("reglerFeuille('staff')");
  // Deux talonneurs sur trois écartés : le poste manque vraiment.
  vm("S.clubs[S.club].players.filter(p=>p.fam===1).slice(1).forEach(p=>{p.injury=9;p.injuryWeeks=9})");if(ancien)vm('globalThis.nativeAncienAlertePostes=true');
  for(let k=0;k<4;k++){m=M.jusquAuMatch(jeu,m);m=M.jouerLeMatch(jeu,m);m=M.jusquALaSemaineSuivante(jeu,m);}
  const memoire=vm('JSON.stringify(S.alertePostes||null)'),texte=vm("JSON.stringify(S,(k,v)=>k==='alertePostes'?undefined:v)");const r={graine:jeu.bridge.vm.seed(),sha:crypto.createHash('sha256').update(texte).digest('hex').slice(0,16),date:m.meta.calendarToday,memoire};jeu.fermer();return r;};
 console.log('IDENTITE '+JSON.stringify([jouer(false),jouer(true)]));
}
const [quoi,club,graine,minutes]=process.argv.slice(2);
if(quoi==='identite')identite();else saison(+club,+graine,+minutes);
