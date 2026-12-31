'use strict';
// Dilemmes de gestion sans bonne réponse (chantier du 19/12/2026, leçon Frostpunk : chaque option coûte et rapporte,
// les suites se découvrent plus tard, une courte marge de revirement). Règles et tirages seulement : la carrière
// (effets, courrier, arrêt du temps) est branchée par dilemmes-carriere.cjs.
//
// Marqueur : rien ne se passe sans `s.dilemmesVersion === 1`, posé à la création d'une carrière (marque de journal
// `dilemmes`). Les carrières déjà commencées se rejouent donc à l'identique ; le bloc `s.dilemmes` n'existe qu'après
// un premier dilemme.
//
// Rythme : un seul dilemme ouvert (en attente ou en marge de revirement) à la fois, 21 jours au moins entre deux
// ouvertures, 5 par saison, jamais deux fois le même dans une saison. Un dilemme naît de la situation réelle du club
// (signaux ci-dessous) ; le hasard ne fait que choisir le jour, par empreinte de la carrière (jamais le flux aléatoire).
// Valeurs de jeu : dilemmes.json (hypothèses signalées).
const R=require('./dilemmes.json');
const ETATS=Object.freeze(['ouvert','grace','engage','clos']);
const DATE=/^\d{4}-\d{2}-\d{2}$/;
const check=(ok,message)=>{if(!ok)throw Error(message);};

function mix(text){let h=0x811c9dc5;for(let i=0;i<text.length;i++){h^=text.charCodeAt(i);h=Math.imul(h,0x01000193)>>>0;}h^=h>>>16;h=Math.imul(h,0x85ebca6b)>>>0;h^=h>>>13;h=Math.imul(h,0xc2b2ae35)>>>0;h^=h>>>16;return h>>>0;}
const careerSalt=s=>String(s?.careerVariation?.seed??s?.leagueDetail?.salt??s?.commonDatabase?.id??'cd');
const draw=(s,key)=>mix('dilemme|'+careerSalt(s)+'|'+key)/4294967296;
const addDays=(d,n)=>new Date(Date.parse(d+'T00:00:00Z')+n*86400000).toISOString().slice(0,10);
const daysBetween=(a,b)=>Math.round((Date.parse(b+'T00:00:00Z')-Date.parse(a+'T00:00:00Z'))/86400000);
const actif=s=>!!s&&s.dilemmesVersion===1;
const dossiers=s=>s?.dilemmes?.dossiers??[];
const trouver=(s,id)=>dossiers(s).find(d=>d.id===id)||null;
const modele=id=>R.modeles.find(m=>m.id===id)||null;
const option=(d,id)=>modele(d.modele).options.find(o=>o.id===id)||null;
const ouvert=s=>dossiers(s).find(d=>d.etat==='ouvert'||d.etat==='grace')||null;

// ------------------------------------------------------------------ lecture de la situation du club
const club=s=>s?.clubs?.[s.club]||null;
const joueurs=s=>club(s)?.players||[];
const titulaires=s=>{const ids=new Set(s?.lineup||[]);return joueurs(s).filter(p=>ids.has(p.id));};
const parNote=s=>[...joueurs(s)].sort((a,b)=>(b.rating||0)-(a.rating||0)||String(a.id).localeCompare(String(b.id)));
// Semaine de masse salariale : `salary` est un salaire HEBDOMADAIRE en euros (club-budget.cjs, budgetMasse). Jusqu'au
// 25/12/2026 il était lu en milliers d'euros par an : tout montant était 19 fois trop fort (−15,8 M€ pour un club à 7,5 M€
// de caisse). Une ligne de journal sans la marque `dilemmeSalaires` se rejoue à l'ancien montant.
// Option dont le prix a changé (« Couper en deux », moitié moins cher depuis le 25/12/2026) : `avant` garde ses valeurs pour
// une ligne de journal sans la marque `demiEnveloppe`.
const reglage=o=>o.avant&&globalThis.nativeAncienDemiEnveloppe===true?{...o,...o.avant}:o;
const ancienne=()=>globalThis.nativeAncienDilemmeSalaires===true;
const semaine=s=>Math.max(1,joueurs(s).reduce((n,p)=>n+(Number(p.salary)||0),0)*(ancienne()?1000/52:1));
const montant=(s,sem)=>{const pas=ancienne()?10000:1000;return Math.round(sem*semaine(s)/pas)*pas;};
// Forme du club : lettres du jeu (V victoire, N nul, D défaite), plus récente en dernier.
const forme=s=>club(s)?.form||[];
const fan=s=>Number(s?.pressRelations?.fanTrust);
const age=p=>Number(p.age)||0;
const acteur=p=>({id:p.id,name:p.name,age:age(p),pos:p.pos||p.gameplayPosition||''});
// Prochaine rencontre du club joué, à 1 jour ou plus.
function prochaine(s,today){
 const all=Array.isArray(s?.worldMode?.fixtures)?s.worldMode.fixtures:[];
 const joue=f=>(s.history||[]).some(r=>r.fixtureId===f.id);
 let best=null;
 for(const f of all){
  if(!f||(f.homeId!==s.club&&f.awayId!==s.club)||!DATE.test(String(f.date))||f.phase!=='league'||joue(f))continue;
  const j=daysBetween(today,f.date);
  if(j>=1&&(!best||j<best.jours))best={f,jours:j};
 }
 return best;
}
const tresorerieTendue=s=>Number(club(s)?.cash)<R.seuils.tresorerieSemaines*semaine(s);

// Un signal rend `null` ou les acteurs du dilemme et les faits de la situation.
const SIGNAUX={
 alerte_medicale(s,today){
  const p=prochaine(s,today);if(!p||p.jours>R.seuils.alerteJoursMax)return null;
  const top=new Set(parNote(s).slice(0,10).map(x=>x.id));
  const j=titulaires(s).filter(x=>top.has(x.id)&&Number(x.injury)>0&&Number(x.injury)<=2).sort((a,b)=>(b.rating||0)-(a.rating||0))[0];
  return j?{acteurs:{joueur:acteur(j)},faits:{jours:p.jours,fixtureId:p.f.id,match:p.f.date}}:null;
 },
 tresorerie_tendue(s){return tresorerieTendue(s)?{acteurs:{},faits:{}}:null;},
 jeune_temps_de_jeu(s){
  const tit=titulaires(s),ids=new Set(tit.map(p=>p.id));
  const jeunes=joueurs(s).filter(p=>age(p)<=R.seuils.jeuneAgeMax&&!ids.has(p.id)&&!(Number(p.injury)>0)).sort((a,b)=>(b.rating||0)-(a.rating||0));
  for(const j of jeunes){
   const t=tit.filter(x=>x.fam===j.fam&&(x.condition??100)>=85&&(x.rating||0)>=(j.rating||0)&&(x.rating||0)-(j.rating||0)<=6).sort((a,b)=>(a.rating||0)-(b.rating||0))[0];
   if(t)return {acteurs:{joueur:acteur(j),autre:acteur(t)},faits:{}};
  }
  return null;
 },
 formation_ou_premiere(s){
  const jeunes=joueurs(s).filter(p=>age(p)<=20&&(Number(p.potential)||0)>=75);
  return jeunes.length>=2?{acteurs:{},faits:{}}:null;
 },
 vieille_gloire(s){
  const rang=parNote(s),seuil=rang[Math.min(11,rang.length-1)]?.rating||0;
  const g=rang.find(p=>age(p)>=R.seuils.gloireAgeMin&&(p.rating||0)>=seuil&&Number(p.contractEnd)<=s.season);
  return g?{acteurs:{joueur:acteur(g)},faits:{}}:null;
 },
 fatigue_collective(s,today){
  const p=prochaine(s,today);if(!p||p.jours>R.seuils.fatigueJoursMax)return null;
  const t=titulaires(s);if(t.length<10)return null;
  const moy=t.reduce((n,x)=>n+(Number(x.condition)||100),0)/t.length;
  if(moy>=R.seuils.fatigueCondition)return null;
  const j=[...t].sort((a,b)=>(a.condition??100)-(b.condition??100)||String(a.id).localeCompare(String(b.id)))[0];
  return {acteurs:{joueur:acteur(j)},faits:{jours:p.jours,fixtureId:p.f.id,match:p.f.date}};
 },
 supporters_froids(s){return fan(s)<=R.seuils.supportersMax?{acteurs:{},faits:{}}:null;},
 propos_vestiaire(s){
  const f=forme(s);if(f[f.length-1]!=='D')return null;
  const j=parNote(s).slice(0,15).filter(p=>(p.satisfaction?.score??65)<=55).sort((a,b)=>(a.satisfaction?.score??65)-(b.satisfaction?.score??65))[0];
  return j?{acteurs:{joueur:acteur(j)},faits:{}}:null;
 },
 deplacement(s,today){
  if(!tresorerieTendue(s))return null;
  const p=prochaine(s,today);
  if(!p||p.f.awayId!==s.club||p.f.neutral||p.jours<R.seuils.deplacementJoursMin||p.jours>R.seuils.deplacementJoursMax)return null;
  const adv=s.clubs?.[p.f.homeId]?.name||'';
  const t=titulaires(s).sort((a,b)=>String(a.id).localeCompare(String(b.id)))[0];
  return t?{acteurs:{joueur:acteur(t)},faits:{jours:p.jours,adversaire:adv,fixtureId:p.f.id,match:p.f.date}}:null;
 },
 prodige_convoite(s){
  const j=joueurs(s).filter(p=>age(p)<=R.seuils.prodigeAgeMax&&(Number(p.potential)||0)>=R.seuils.prodigePotentiel).sort((a,b)=>(b.potential||0)-(a.potential||0))[0];
  if(!j)return null;
  const ids=new Set(titulaires(s).map(p=>p.id));
  const t=titulaires(s).filter(x=>x.fam===j.fam&&x.id!==j.id).sort((a,b)=>(b.rating||0)-(a.rating||0))[0];
  return {acteurs:{joueur:acteur(j),...(t&&!ids.has(j.id)?{autre:acteur(t)}:t?{autre:acteur(t)}:{})},faits:{}};
 },
 serie_victoires(s){
  const f=forme(s),n=R.seuils.serieVictoires;
  return f.length>=n&&f.slice(-n).every(x=>x==='V')?{acteurs:{},faits:{}}:null;
 },
};

// Dilemmes dont la situation est réunie aujourd'hui, dans l'ordre du catalogue.
function eligibles(s,today){
 const faits=new Set(dossiers(s).filter(d=>d.saison===s.season).map(d=>d.modele));
 const out=[];
 for(const m of R.modeles){
  if(faits.has(m.id))continue;
  const sig=SIGNAUX[m.signal]?.(s,today);
  if(sig)out.push({modele:m.id,...sig});
 }
 return out;
}
// Ouvertures permises : actif, un seul ouvert, écart, plafond de saison.
function peutOuvrir(s,today){
 if(!actif(s))return {ok:false,raison:'inactif'};
 if(!DATE.test(String(today)))return {ok:false,raison:'date'};
 if(ouvert(s))return {ok:false,raison:'en-cours'};
 const L=dossiers(s);
 if(L.filter(d=>d.saison===s.season).length>=R.plafonds.parSaison)return {ok:false,raison:'plafond'};
 const dernier=L.reduce((a,d)=>!a||d.ouvert>a?d.ouvert:a,null);
 if(dernier&&daysBetween(dernier,today)<R.plafonds.ecartJours)return {ok:false,raison:'ecart'};
 return {ok:true,raison:null};
}
const idDe=(s,m)=>'dilemme-'+m+'-'+s.season;
// Ouvre le dilemme `modeleId` sur la situation donnée (sans tirage : les tests passent par ici).
function ouvrir(s,modeleId,sig,today){
 const p=peutOuvrir(s,today);if(!p.ok)return null;
 const m=modele(modeleId);if(!m||trouver(s,idDe(s,m.id)))return null;
 let echeance=addDays(today,m.echeanceJours??R.plafonds.echeanceJours);
 if(sig.faits?.match&&echeance>=sig.faits.match)echeance=addDays(sig.faits.match,-1);
 if(echeance<today)echeance=today;
 const d={id:idDe(s,m.id),modele:m.id,saison:s.season,ouvert:today,echeance,acteurs:sig.acteurs||{},faits:sig.faits||{},
  etat:'ouvert',choisi:null,finGrace:null,suites:[],frise:[{etape:'ouvert',date:today}]};
 if(!s.dilemmes)s.dilemmes={dossiers:[]};
 s.dilemmes.dossiers.push(d);
 while(s.dilemmes.dossiers.length>R.plafonds.dossiersGardes){const i=s.dilemmes.dossiers.findIndex(x=>x.etat==='clos');if(i<0)break;s.dilemmes.dossiers.splice(i,1);}
 return d;
}
// Tirage du jour : au plus un dilemme, choisi parmi ceux que la situation justifie.
function tirer(s,today,sur=false){
 if(!peutOuvrir(s,today).ok)return null;
 const L=eligibles(s,today);if(!L.length)return null;
 if(!sur&&draw(s,'jour|'+today)>=R.plafonds.probaParJour)return null;
 const sig=L[Math.min(L.length-1,Math.floor(draw(s,'choix|'+today)*L.length))];
 return ouvrir(s,sig.modele,sig,today);
}

// ------------------------------------------------------------------ texte
const MOIS_JOURS=n=>n===1?'1 jour':n+' jours';
function texte(d,t){
 const a=d.acteurs||{},f=d.faits||{};
 return String(t).replace(/\{(joueur|jeune|titulaire|age|jours|adversaire)\}/g,(m,k)=>{
  if(k==='joueur'||k==='jeune')return a.joueur?.name??'';
  if(k==='titulaire')return a.autre?.name??'';
  if(k==='age')return String(a.joueur?.age??'');
  if(k==='jours')return MOIS_JOURS(f.jours??1);
  return f.adversaire??'';
 });
}

// ------------------------------------------------------------------ décision, revirement, suites
const opt=(d,id)=>option(d,id);
// Effets d'engagement + suites tirées (groupes : une seule suite par groupe, tirée par empreinte).
function engager(s,d,date){
 const o=opt(d,d.choisi.id);
 d.etat='engage';d.finGrace=null;
 const suites=[];
 const groupes={};
 o.suites.forEach((x,i)=>{
  if(x.groupe){(groupes[x.groupe]=groupes[x.groupe]||[]).push(i);}
  else suites.push({i,date:addDays(date,x.jours),fait:false});
 });
 for(const [g,idx] of Object.entries(groupes)){
  const total=idx.reduce((n,i)=>n+(o.suites[i].poids||1),0);let u=draw(s,'suite|'+d.id+'|'+g)*total,pick=idx[idx.length-1];
  for(const i of idx){u-=o.suites[i].poids||1;if(u<0){pick=i;break;}}
  suites.push({i:pick,date:addDays(date,o.suites[pick].jours),fait:false});
 }
 suites.sort((a,b)=>a.date.localeCompare(b.date)||a.i-b.i);
 d.suites=suites;
 d.frise.push({etape:'engage',date});
 if(!suites.length){d.etat='clos';d.frise.push({etape:'clos',date});}
 return [{id:d.id,etape:'engage',effets:reglage(o).immediat.map(e=>({...e})),courrier:null}];
}
// Décision du manager (ou du temps à l'échéance, `parDefaut`) : un clic ; marge de revirement si l'option en a une.
function decider(s,id,choix,date,parDefaut=false){
 check(actif(s),'Dilemmes inactifs.');
 const d=trouver(s,id);check(!!d,'Dilemme introuvable.');
 check(d.etat==='ouvert','Dilemme déjà tranché.');
 const o=opt(d,choix);check(!!o,'Choix de dilemme invalide.');
 check(DATE.test(String(date))&&date>=d.ouvert&&(parDefaut||date<=d.echeance),'Date de décision invalide.');
 d.choisi={id:choix,date,parDefaut:!!parDefaut,revire:false};
 d.frise.push({etape:'choix',date});
 if(o.grace>0&&!parDefaut){d.etat='grace';d.finGrace=addDays(date,Math.min(o.grace,R.plafonds.graceJours));return [];}
 return engager(s,d,date);
}
// Revirement : une seule fois, pendant la marge, vers une autre option ; il coûte (R.revirement) et ne rallonge pas la marge.
function revenir(s,id,choix,date){
 check(actif(s),'Dilemmes inactifs.');
 const d=trouver(s,id);check(!!d,'Dilemme introuvable.');
 check(d.etat==='grace','Marge de revirement terminée.');
 check(!d.choisi.revire,'Revirement déjà utilisé.');
 check(DATE.test(String(date))&&date<d.finGrace,'Marge de revirement terminée.');
 const o=opt(d,choix);check(!!o&&choix!==d.choisi.id,'Choix de dilemme invalide.');
 d.choisi={id:choix,date,parDefaut:false,revire:true};
 d.frise.push({etape:'revirement',date});
 const cout=R.revirement.map(e=>({...e}));
 if(!(o.grace>0)){const ev=engager(s,d,date);ev[0].effets=[...cout,...ev[0].effets];return ev;}
 return [{id:d.id,etape:'revirement',effets:cout,courrier:null}];
}
// Avance le temps : défaut à l'échéance, fin de marge, suites à leur date.
function avancer(s,date){
 if(!actif(s)||!s.dilemmes)return [];
 check(DATE.test(String(date)),'Date invalide.');
 const out=[];
 for(const d of s.dilemmes.dossiers){
  if(d.etat==='ouvert'&&date>d.echeance){
   out.push(...decider(s,d.id,modele(d.modele).defaut,d.echeance,true));
  }
  if(d.etat==='grace'&&date>=d.finGrace)out.push(...engager(s,d,d.finGrace));
  if(d.etat==='engage'){
   const o=opt(d,d.choisi.id);
   for(const x of d.suites){
    if(x.fait||date<x.date)continue;
    x.fait=true;
    const su=o.suites[x.i];
    out.push({id:d.id,etape:'suite',effets:su.effets.map(e=>({...e})),courrier:su.courrier?{sujet:texte(d,su.courrier.sujet),texte:texte(d,su.courrier.texte),signature:su.courrier.signature,date:x.date}:null});
   }
   if(d.suites.every(x=>x.fait)){d.etat='clos';d.frise.push({etape:'clos',date});}
  }
 }
 return out;
}

// ------------------------------------------------------------------ ce que l'écran peut montrer
// Jamais d'effet en nombre : un bénéfice et un coût en mots, un montant seulement quand c'est de l'argent.
const kE=n=>{const k=Math.round(Math.abs(n)/1000);return String(k).replace(/\B(?=(\d{3})+(?!\d))/g,' ')+' k€';};
function vueDossier(s,d){
 const m=modele(d.modele);
 return {id:d.id,modele:d.modele,titre:m.titre,cause:m.cause,accroche:texte(d,m.accroche),etat:d.etat,ouvert:d.ouvert,echeance:d.echeance,
  finGrace:d.finGrace,revirement:d.etat==='grace'&&!d.choisi.revire,
  revirementCout:d.etat==='grace'?R.revirement.map(e=>({axe:e.k,axeLibelle:R.axes[e.k]})):[],
  acteurs:Object.entries(d.acteurs||{}).map(([role,a])=>({role,...a})),
  options:m.options.map(o=>{
   const r=reglage(o),cash=r.immediat.find(e=>e.k==='cash');
   return {id:o.id,libelle:texte(d,o.libelle),precision:texte(d,r.precision)+(cash?' · '+(cash.sem<0?'−':'+')+' '+kE(montant(s,cash.sem)):''),
    benefice:{axe:o.benefice.axe,axeLibelle:R.axes[o.benefice.axe],mot:o.benefice.mot},cout:{axe:o.cout.axe,axeLibelle:R.axes[o.cout.axe],mot:o.cout.mot},
    marge:o.grace>0?Math.min(o.grace,R.plafonds.graceJours):0,choisi:d.choisi?.id===o.id,parDefaut:m.defaut===o.id};
  })};
}
function vue(s){
 if(!actif(s))return {ouvert:null,suivi:[]};
 const o=ouvert(s);
 return {ouvert:o?vueDossier(s,o):null,
  suivi:dossiers(s).filter(d=>d.etat==='engage'||d.etat==='clos').map(d=>({id:d.id,titre:modele(d.modele).titre,etat:d.etat,choisi:d.choisi?texte(d,opt(d,d.choisi.id).libelle):null,parDefaut:d.choisi?.parDefaut===true,date:d.choisi?.date||d.ouvert}))};
}

// ------------------------------------------------------------------ sauvegarde
const obj=x=>!!x&&typeof x==='object'&&!Array.isArray(x);
const KEYS=['id','modele','saison','ouvert','echeance','acteurs','faits','etat','choisi','finGrace','suites','frise'];
function valider(s){
 if(s?.dilemmesVersion===undefined){check(s?.dilemmes===undefined,'Dilemmes sans version.');return true;}
 check(s.dilemmesVersion===1,'Version des dilemmes inconnue.');
 if(s.dilemmes===undefined)return true;
 check(obj(s.dilemmes)&&Object.keys(s.dilemmes).length===1&&Array.isArray(s.dilemmes.dossiers)&&s.dilemmes.dossiers.length<=R.plafonds.dossiersGardes,'Dilemmes invalides.');
 const ids=new Set();let ouverts=0;
 for(const d of s.dilemmes.dossiers){
  check(obj(d)&&Object.keys(d).length===KEYS.length&&KEYS.every(k=>Object.hasOwn(d,k)),'Dilemme invalide.');
  check(typeof d.id==='string'&&!ids.has(d.id)&&!!modele(d.modele)&&Number.isInteger(d.saison)&&DATE.test(d.ouvert)&&DATE.test(d.echeance)&&ETATS.includes(d.etat),'Dilemme invalide.');
  ids.add(d.id);
  if(d.etat==='ouvert'||d.etat==='grace')ouverts++;
  if(d.etat==='ouvert')check(d.choisi===null&&d.finGrace===null&&d.suites.length===0,'Dilemme en attente invalide.');
  else{
   check(obj(d.choisi)&&!!opt(d,d.choisi.id)&&DATE.test(d.choisi.date),'Choix de dilemme invalide.');
   if(d.etat==='grace')check(DATE.test(String(d.finGrace)),'Marge de dilemme invalide.');
   check(Array.isArray(d.suites)&&d.suites.every(x=>obj(x)&&Number.isInteger(x.i)&&DATE.test(x.date)&&typeof x.fait==='boolean'),'Suites de dilemme invalides.');
  }
  check(Array.isArray(d.frise)&&d.frise.length>=1&&d.frise.every(x=>obj(x)&&typeof x.etape==='string'&&DATE.test(x.date)),'Frise de dilemme invalide.');
 }
 check(ouverts<=1,'Plusieurs dilemmes ouverts.');
 return true;
}

module.exports=Object.freeze({REGLES:R,actif,ouvert,signaux:SIGNAUX,eligibles,peutOuvrir,ouvrir,tirer,decider,revenir,avancer,vue,valider,montant,semaine,texte,_draw:draw});
