'use strict';
// Banc de finisseurs : changements par vagues préparés avant le match (choix de Léo, maquette B du 07/12/2026).
//
// Avant le match (carrière) : S.finisseurs = {v:1, demander, plans:{base?, mene?, devant?}} ; une vague =
// {minute, quand:'toujours'|'devant'|'mene'|'bout', lignes:[{slot (titulaire 0 à 14), banc (remplaçant 0 à 7)}]}.
// La feuille change d'une semaine à l'autre : le plan vise des maillots, jamais des joueurs. Plan « de base » absent =
// proposition du staff ; « mené » ou « devant » absent = on suit le plan de base.
//
// Pendant le match : l.finisseurs (posé au coup d'envoi, rencontres à marqueur de journal `finisseurs` seulement). Une
// vague due part dans la file « prochain arrêt de jeu » (match-arrets.cjs) ; avec « Me demander », elle attend l'accord
// du manager. Aucun tirage au sort. Un changement impossible (blessure, carton, joueur déjà entré, limite de 8) saute.
// Match délégué : sans plan préparé par le manager, l'adjoint garde son banc d'avant ; avec un plan, le plan s'applique.
//
// Les rencontres d'avant (sans l.finisseurs) et les journaux sans marqueur sont inchangés.
const files=Object.freeze([]),commands=Object.freeze(['finisseurs_plan','finisseurs_direct']);
function factory(){
 const PLANS=['base','mene','devant'],QUAND=['toujours','devant','mene','bout'];
 const SEUILS=Object.freeze({mene:7,devant:14}),BOUT=60,MIN=30,MAX=78,MAX_VAGUES=4,RETARD=5,PERTE_BUTEUR=5;
 const obj=x=>!!x&&typeof x==='object'&&!Array.isArray(x),check=(ok,m)=>{if(!ok)throw Error(m);};
 const entier=(x,a,b)=>Number.isInteger(x)&&x>=a&&x<=b;
 const copie=x=>JSON.parse(JSON.stringify(x));
 const regime=()=>typeof nativeFinisseursVersion==='undefined'?1:nativeFinisseursVersion;
 const delegue=()=>typeof nativeSystems!=='undefined'&&!!nativeSystems.domain('matchDelegation')?.actif?.();
 function vaguesValides(v){
  if(!Array.isArray(v)||v.length>MAX_VAGUES)return false;
  const slots=new Set(),bancs=new Set();
  return v.every(w=>obj(w)&&entier(w.minute,MIN,MAX)&&QUAND.includes(w.quand)&&Array.isArray(w.lignes)&&w.lignes.every(x=>{
   if(!obj(x)||!entier(x.slot,0,14)||!entier(x.banc,0,7)||slots.has(x.slot)||bancs.has(x.banc))return false;
   slots.add(x.slot);bancs.add(x.banc);return true;}));
 }
 const propres=v=>v.map(w=>({minute:w.minute,quand:w.quand,lignes:w.lignes.map(x=>({slot:x.slot,banc:x.banc}))}));
 // --- Proposition du staff : première ligne, puis le pack, puis les trois-quarts ---
 function proposition(c,xv,banc){
  const byId=new Map((c?.players||[]).map(p=>[p.id,p])),on=xv.map(id=>byId.get(id)),res=banc.map(id=>byId.get(id)),pris=new Set();
  const note=p=>p?roleNote(p,p.fam):999;
  const buteur=typeof chooseScorer==='function'?chooseScorer(c,xv.filter(Boolean)):null;
  // Poste remplacé : le titulaire le moins bien noté parmi ceux que le remplaçant sait tenir ; le buteur reste si
  // son remplaçant tire nettement moins bien.
  function choisir(b,slots){
   const p=res[b];if(!p)return null;
   const libres=slots.filter(s=>!pris.has(s)&&on[s]&&slotEligible(p,s)&&!(buteur&&on[s].id===buteur.id&&skill(p,'goal')<skill(on[s],'goal')-PERTE_BUTEUR));
   libres.sort((x,y)=>note(on[x])-note(on[y])||x-y);
   if(!libres.length)return null;pris.add(libres[0]);return {slot:libres[0],banc:b};
  }
  const vague=(minute,lignes)=>({minute,quand:'toujours',lignes:lignes.filter(Boolean).sort((a,b)=>a.slot-b.slot)});
  return [
   vague(50,[choisir(1,[0]),choisir(0,[1]),choisir(2,[2])]),
   vague(57,[choisir(3,[3,4]),choisir(4,[5,6,7])]),
   vague(66,[choisir(5,[8]),choisir(6,[9,14,11,12]),choisir(7,[11,12,10,13,14])])
  ].filter(w=>w.lignes.length);
 }
 function nomVague(lignes){
  if(!lignes.length)return 'Libre';
  if(lignes.every(x=>x.slot<=2))return 'Mêlée';
  if(lignes.every(x=>x.slot<=7))return 'Puissance';
  if(lignes.every(x=>x.slot>=8))return 'Vitesse';
  return 'Mixte';
 }
 // --- Carrière ---
 function plansCarriere(s=S){
  const f=s.finisseurs,c=s.clubs?.[s.club],base=f?.plans?.base??proposition(c,s.lineup||[],s.reserves||[]);
  return {base,mene:f?.plans?.mene??base,devant:f?.plans?.devant??base};
 }
 const personnel=s=>PLANS.some(k=>s?.finisseurs?.plans?.[k]!==undefined);
 function avisStaff(s,base){
  const c=s.clubs?.[s.club],byId=new Map((c?.players||[]).map(p=>[p.id,p])),avis=[];
  const premiere=[[1,0],[0,1],[2,2]].map(([b,slot])=>[byId.get(s.reserves?.[b]),byId.get(s.lineup?.[slot])]).filter(([r,t])=>r&&t);
  if(premiere.length===3){
   const ecart=premiere.reduce((n,[r,t])=>n+roleNote(r,t.fam)-roleNote(t,t.fam),0)/3;
   avis.push(ecart>-4?{texte:'Mêlée de fin : très solide',ton:'bon'}:ecart>-9?{texte:'Mêlée de fin : solide',ton:'bon'}:{texte:'Mêlée de fin : fragile',ton:'alerte'});
  }
  const entres=new Set(base.flatMap(w=>w.lignes.map(x=>x.banc))),reste=(s.reserves||[]).filter((id,b)=>id&&!entres.has(b)).length;
  if(reste)avis.push({texte:reste+(reste>1?' remplaçants gardés en réserve':' remplaçant gardé en réserve'),ton:'neutre'});
  return avis;
 }
 function project(){
  if(typeof S==='undefined'||!S||!S.worldMode||!S.clubs?.[S.club]||!Array.isArray(S.lineup)||!Array.isArray(S.reserves)||S.live)return null;
  const c=S.clubs[S.club],byId=new Map(c.players.map(p=>[p.id,p])),plans=plansCarriere();
  const detail=v=>v.map(w=>({...w,nom:nomVague(w.lignes)}));
  return {
   demander:S.finisseurs?.demander===true,personnel:personnel(S),
   definis:Object.fromEntries(PLANS.map(k=>[k,S.finisseurs?.plans?.[k]!==undefined])),
   plans:{base:detail(plans.base),mene:detail(plans.mene),devant:detail(plans.devant)},
   seuils:SEUILS,minuteMin:MIN,minuteMax:MAX,maxVagues:MAX_VAGUES,
   // Pour chaque remplaçant, les titulaires qu'il sait relever (glisser-déposer).
   postes:S.reserves.map(id=>{const p=byId.get(id);return p?Array.from({length:15},(_,i)=>i).filter(i=>slotEligible(p,i)):[];}),
   avis:Object.fromEntries(PLANS.map(k=>[k,avisStaff(S,plans[k])]))
  };
 }
 // --- Direct ---
 const actif=l=>!!(l&&l.finisseurs&&typeof CDMatchArrets!=='undefined'&&CDMatchArrets.actif(l));
 function creer(l){
  if(regime()!==1||!l||l.pilotageVersion!==1||!(l.userSide>=0))return;
  const sh=l.sheets[l.userSide],c=S.clubs[l.pair[l.userSide]],f=S.finisseurs;
  const base=f?.plans?.base??proposition(c,sh.on,sh.bench);
  l.finisseurs={v:1,personnel:personnel(S),demander:f?.demander===true,banc:sh.bench.slice(0,8),
   plans:copie({base,mene:f?.plans?.mene??null,devant:f?.plans?.devant??null}),
   force:null,lancees:{},faites:{},annulees:[],retards:{}};
 }
 function planActif(l){
  const f=l.finisseurs;
  if(f.force)return f.force;
  const u=l.userSide,marge=l.score[u]-l.score[1-u];
  if(f.plans.mene&&marge<=-SEUILS.mene)return 'mene';
  if(f.plans.devant&&marge>=SEUILS.devant)return 'devant';
  return 'base';
 }
 const vagues=(l,plan=planActif(l))=>l.finisseurs.plans[plan]||l.finisseurs.plans.base;
 // Le suivi d'une vague est propre à son plan : la vague 1 « mené » reste à jouer après la vague 1 « de base ».
 const cle=(plan,i)=>plan+':'+i;
 const minuteDe=(l,k,w)=>Math.min(MAX+RETARD,w.minute+(l.finisseurs.retards[k]||0));
 const joueur=(l,id)=>id?matchPlayer(l,l.userSide,id):null;
 function condition(l,w,lignes){
  const u=l.userSide,marge=l.score[u]-l.score[1-u];
  if(w.quand==='devant')return marge>0;
  if(w.quand==='mene')return marge<0;
  if(w.quand==='bout')return lignes.some(x=>(joueur(l,x.outId)?.condition??100)<BOUT);
  return true;
 }
 const file=l=>l.pilotage?.file||[];
 // Une ligne reste jouable si le titulaire visé est toujours là, le finisseur pas encore entré, et le changement légal.
 // Une demande du manager sur le même poste ou le même joueur passe avant le plan.
 function lignesDe(l,w){
  const u=l.userSide,sh=l.sheets[u];
  return w.lignes.map(x=>{
   const outId=sh.initial[x.slot]??null,inId=l.finisseurs.banc[x.banc]??null;
   const manuel=file(l).some(e=>e.type==='remplacement'&&e.auteur!=='staff'&&(e.slot===x.slot||e.inId===inId));
   const possible=!!inId&&!!outId&&sh.on[x.slot]===outId&&!sh.used.includes(inId)&&!manuel&&eligibleChanges(l,u,x.slot).some(p=>p.id===inId);
   return {slot:x.slot,banc:x.banc,outId,inId,possible};
  });
 }
 function lancer(l,i,w,plan){
  const f=l.finisseurs,ids=[];
  // Posé avant d'ajouter : un ballon mort applique tout de suite.
  for(const x of lignesDe(l,w).filter(x=>x.possible)){
   try{const r=CDMatchArrets.ajouter(l,{type:'remplacement',slot:x.slot,inId:x.inId},'staff');if(!r.annule&&r.applique!==false)ids.push(x.inId);}catch(e){}
  }
  if(ids.length)f.lancees[cle(plan,i)]={plan,i,ids};
  return ids.length;
 }
 // Avant d'appliquer la file : les vagues dues partent.
 function avant(l){
  if(!actif(l))return;
  const f=l.finisseurs,deleg=delegue();
  if(deleg&&!f.personnel)return;
  const plan=planActif(l),m=matchMinute(l);
  vagues(l,plan).forEach((w,i)=>{
   const k=cle(plan,i);
   if(f.lancees[k]||f.faites[k]||f.annulees.includes(k)||m<minuteDe(l,k,w))return;
   if(f.demander&&!deleg)return;
   const lignes=lignesDe(l,w).filter(x=>x.possible);
   if(lignes.length&&condition(l,w,lignes))lancer(l,i,w,plan);
  });
 }
 function releve(l){
  const u=l.userSide,s=l.stats,o=1-u;
  return {minute:matchMinute(l),score:l.score.slice(),essais:(l.tries||[0,0]).slice(),melees:[s[u].scrumsWon||0,s[u].scrums||0],
   penalites:s[u].penalties||0,territoire:[s[u].territory||0,s[o].territory||0]};
 }
 // Après la file : noter les vagues entrées en jeu (score et chiffres à ce moment-là).
 function apres(l){
  if(!l?.finisseurs||!(l.userSide>=0))return;
  const f=l.finisseurs,u=l.userSide;
  for(const [k,v] of Object.entries(f.lancees)){
   if(f.faites[k])continue;
   const entres=(l.subs||[]).filter(s=>s.side===u&&v.ids.includes(s.in));
   if(entres.length)f.faites[k]={...releve(l),plan:v.plan,i:v.i,ids:entres.map(s=>s.in)};
   else if(!file(l).some(e=>e.type==='remplacement'&&v.ids.includes(e.inId))){delete f.lancees[k];if(!f.annulees.includes(k))f.annulees.push(k);}
  }
 }
 function retirerFile(l,k){
  const f=l.finisseurs,v=f.lancees[k];if(!v||f.faites[k])return;
  for(const e of file(l).slice())if(e.type==='remplacement'&&e.auteur==='staff'&&v.ids.includes(e.inId))CDMatchArrets.retirer(l,e.cle);
  delete f.lancees[k];
 }
 // Tous ses finisseurs déjà sur le terrain (par un autre plan ou le manager) : la vague est faite.
 const rentree=lignes=>lignes.length>0&&lignes.every(x=>x.entre!==null);
 function etatVague(l,k,w,lignes){
  const f=l.finisseurs;
  if(f.faites[k]||rentree(lignes))return 'faite';
  if(f.annulees.includes(k))return 'annulee';
  if(f.lancees[k])return 'file';
  const jouables=lignes.filter(x=>x.possible);
  if(!jouables.length)return 'impossible';
  if(matchMinute(l)<minuteDe(l,k,w))return 'prete';
  if(!condition(l,w,jouables))return 'attend';
  return f.demander?'propose':'prete';
 }
 // Bilan par vague : écarts entre le relevé d'entrée de chaque vague et le suivant (puis la fin).
 function bilan(l,list){
  const faites=Object.entries(l.finisseurs.faites).map(([k,v])=>({k,...v})).sort((a,b)=>a.minute-b.minute||a.i-b.i);
  if(!faites.length)return [];
  const zero={minute:0,score:[0,0],essais:[0,0],melees:[0,0],penalites:0,territoire:[0,0]},bornes=[zero];
  for(const v of faites){const dernier=bornes[bornes.length-1];if(dernier.vague!==undefined&&dernier.minute===v.minute){dernier.vagues.push(v.i);continue;}bornes.push({...v,vague:v.i,vagues:[v.i]});}
  bornes.push(releve(l));
  const u=l.userSide;
  return bornes.slice(0,-1).map((a,n)=>{
   const b=bornes[n+1],terr=b.territoire[0]-a.territoire[0],total=terr+b.territoire[1]-a.territoire[1];
   const i=a.vague??null,w=i===null?null:(l.finisseurs.plans[a.plan]||list)[i];
   return {de:a.minute,a:b.minute,cle:a.k??null,vague:i,nom:w?nomVague(w.lignes):'',score:[0,1].map(s=>b.score[s]-a.score[s]),essais:b.essais[u]-a.essais[u],
    melees:[b.melees[0]-a.melees[0],b.melees[1]-a.melees[1]],penalites:b.penalites-a.penalites,occupation:total>0?Math.round(100*terr/total):50};
  }).filter(t=>t.vague!==null||t.a>t.de||t.score[0]+t.score[1]>0);
 }
 function live(l){
  if(!l?.finisseurs||!(l.userSide>=0))return {};
  const f=l.finisseurs,u=l.userSide,sh=l.sheets[u],plan=planActif(l),list=vagues(l,plan);
  const details=list.map((w,i)=>{
   const k=cle(plan,i),faite=f.faites[k];
   const lignes=lignesDe(l,w).map(x=>{const entree=(l.subs||[]).find(s=>s.side===u&&s.in===x.inId);return {...x,entre:entree?entree.minute:null};});
   const dejaLa=rentree(lignes);
   return {i,nom:nomVague(w.lignes),minute:faite?faite.minute:dejaLa?Math.max(...lignes.map(x=>x.entre)):minuteDe(l,k,w),quand:w.quand,
    etat:l.finished&&!faite&&!dejaLa?'annulee':etatVague(l,k,w,lignes),lignes};
  });
  const tranches=bilan(l,list),premiere=tranches.find(t=>t.vague!==null);
  let depuis=null;
  if(premiere){
   const v=f.faites[premiere.cle],r=releve(l),terr=r.territoire[0]-v.territoire[0],total=terr+r.territoire[1]-v.territoire[1];
   depuis={vague:premiere.vague,minute:v.minute,points:[0,1].map(s=>r.score[s]-v.score[s]),melees:[r.melees[0]-v.melees[0],r.melees[1]-v.melees[1]],penalites:r.penalites-v.penalites,occupation:total>0?Math.round(100*terr/total):50};
  }
  // Tous les remplaçants entrés (vagues, blessures, choix du manager).
  const entres=[],vus=new Set(sh.initial);
  for(const s of l.subs||[]){
   if(s.side!==u||vus.has(s.in))continue;vus.add(s.in);
   const v=Object.values(f.faites).find(x=>x.ids.includes(s.in));
   entres.push({id:s.in,minute:s.minute,vague:v?v.i:null,nom:v?nomVague(vagues(l,v.plan)[v.i].lignes):''});
  }
  const propose=l.finished?null:details.find(v=>v.etat==='propose')?.i??null;
  return {finisseurs:{plan,force:f.force,demander:f.demander,plans:Object.fromEntries(PLANS.map(k=>[k,k==='base'||!!f.plans[k]])),
   seuils:SEUILS,vagues:details,propose,changements:[sh.subs,8],depuis,bilan:tranches,entres}};
 }
 function executeDirect(payload){
  const l=S.live;
  check(actif(l),'Le banc de finisseurs n’est pas disponible pour ce match.');
  const f=l.finisseurs,a=payload.action;
  if(a==='plan'){check(payload.plan===null||PLANS.includes(payload.plan)&&(payload.plan==='base'||!!f.plans[payload.plan]),'Plan de finisseurs inconnu.');
   for(const i of Object.keys(f.lancees))retirerFile(l,i);
   f.force=payload.plan;return {finisseurs:{plan:planActif(l)}};}
  if(a==='demander'){check(typeof payload.valeur==='boolean','Réglage invalide.');f.demander=payload.valeur;return {finisseurs:{demander:f.demander}};}
  const plan=planActif(l),i=payload.vague,w=vagues(l,plan)[i];
  const k=cle(plan,i);
  check(entier(i,0,MAX_VAGUES-1)&&!!w&&!f.faites[k],'Vague indisponible.');
  if(a==='lancer'){
   f.annulees=f.annulees.filter(x=>x!==k);retirerFile(l,k);
   check(lancer(l,i,w,plan)>0,'Aucun changement possible dans cette vague.');
   apres(l);return {finisseurs:{lancee:i}};
  }
  if(a==='retarder'){retirerFile(l,k);f.retards[k]=Math.min(60,Math.max(f.retards[k]||0,matchMinute(l)-w.minute)+RETARD);return {finisseurs:{retardee:i,minute:minuteDe(l,k,w)}};}
  check(a==='annuler','Action de finisseurs inconnue.');
  retirerFile(l,k);if(!f.annulees.includes(k))f.annulees.push(k);
  return {finisseurs:{annulee:i}};
 }
 function executePlan(payload){
  check(!(S.live&&!(S.live.finished&&S.worldMode?.resultConfirmed===true)),'Le plan se prépare avant le match.');
  check(!!S.worldMode,'Plan de finisseurs indisponible.');
  const f=S.finisseurs?copie(S.finisseurs):{v:1,demander:false,plans:{}};
  if(payload.staff===true)f.plans={};
  else if(payload.plan!==undefined){
   check(PLANS.includes(payload.plan),'Plan de finisseurs inconnu.');
   if(payload.vagues===null)delete f.plans[payload.plan];
   else{check(vaguesValides(payload.vagues),'Vagues invalides.');f.plans[payload.plan]=propres(payload.vagues);}
  }else check(typeof payload.demander==='boolean','Réglage invalide.');
  if(payload.demander!==undefined){check(typeof payload.demander==='boolean','Réglage invalide.');f.demander=payload.demander;}
  if(!f.demander&&!Object.keys(f.plans).length)delete S.finisseurs;else S.finisseurs=f;
  return {finisseurs:{enregistre:true}};
 }
 function execute(command,payload){
  check(typeof S!=='undefined'&&!!S&&obj(payload),'Commande de finisseurs invalide.');
  return command==='finisseurs_direct'?executeDirect(payload):executePlan(payload);
 }
 function validate(s){
  const f=s?.finisseurs;
  if(f!==undefined)check(obj(f)&&f.v===1&&typeof f.demander==='boolean'&&obj(f.plans)&&Object.entries(f.plans).every(([k,v])=>PLANS.includes(k)&&vaguesValides(v)),'Plan de finisseurs invalide.');
  const d=s?.live?.finisseurs;
  if(d!==undefined)check(obj(d)&&d.v===1&&Array.isArray(d.banc)&&obj(d.plans)&&vaguesValides(d.plans.base)&&['mene','devant'].every(k=>d.plans[k]===null||vaguesValides(d.plans[k]))&&obj(d.lancees)&&obj(d.faites)&&Array.isArray(d.annulees)&&obj(d.retards),'Banc de finisseurs du match invalide.');
  return true;
 }
 const api=Object.freeze({creer,avant,apres,live,proposition,personnel:l=>!!l?.finisseurs?.personnel});
 function installHooks(){
  globalThis.CDFinisseurs=api;
  if(typeof initPilotage==='function'&&!initPilotage.finisseurs){
   const base=initPilotage;
   initPilotage=function(l){const r=base.apply(this,arguments);creer(l);return r;};
   initPilotage.finisseurs=true;
  }
  return true;
 }
 return {project,validate,execute,installHooks,...api};
}
module.exports={files,commands,factory};
