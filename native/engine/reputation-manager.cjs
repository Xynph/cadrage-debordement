'use strict';
// Réputation du manager nourrie par son parcours (30/12/2026). Réputation = celle du club, de la confiance et du classement
// (dist/manager-mobility.js, managerMobilityProfile) + le parcours : titres, montées, maintiens, objectifs dépassés, renvois.
// Réglages : reputation-manager.json. Mesures avant/après : scripts/mesure-reputation.cjs.
//
//  - Une saison est notée une seule fois, dès qu'elle est finie (observe, worker.cjs), au club que le manager dirige alors ;
//    arrivé depuis moins de temps que la protection du conseil (renvoi-manager.json), il n'en porte ni la gloire ni la faute.
//  - Une saison pèse un peu moins chaque année (`garde`) ; le parcours reste entre ses bornes. Les renvois se lisent dans
//    S.renvoi.renvois ; sans club, la réputation gardée baisse aussitôt (apresRenvoi).
//  - Après une belle saison, un club plus coté (jamais un champion en titre) peut écrire, une lettre par été au plus ; elle ne demande aucune réponse : le
//    manager postule s'il le veut (Carrière), le club accepte sa candidature le jour où il écrit.
// Aucun tirage dans le flux de hasard de la carrière (empreintes seulement).
//
// Sauvegarde, posée à la création seulement (worker.cjs, marque de journal `reputationParcours`) ; une carrière d'avant n'a rien :
//  S.parcoursManager = {version:1, saisons:[{saison, club, faits:[clé], points}], ete:saison|null (dernier été jugé pour la
//   lettre), lettres:[{saison, club}]}.
// Projection : clubLife.reputationManager = {valeur, mot, parcours:null|{points, faits:[{texte, annee, points}]}} | null.
const files=Object.freeze([]),commands=Object.freeze([]);
const prelude='const nativeReputationReglages='+JSON.stringify(require('./reputation-manager.json'))+';';
function factory(){
 const MAX=60,R=()=>nativeReputationReglages;
 const obj=x=>!!x&&typeof x==='object'&&!Array.isArray(x),arr=x=>Array.isArray(x)?x:[],int=(x,a,b)=>Number.isSafeInteger(x)&&x>=a&&x<=b;
 const check=(ok,msg)=>{if(!ok)throw Error('Réputation du manager : '+msg+'.');};
 const etat=()=>typeof S==='undefined'?null:S;
 const present=s=>obj(s?.parcoursManager)&&s.parcoursManager.version===1;
 const monde=s=>typeof CDWorldCareer!=='undefined'&&CDWorldCareer.active(s)&&!!s.worldMode;
 const hash=t=>{let h=2166136261;for(const c of String(t)){h^=c.charCodeAt(0);h=Math.imul(h,16777619);}return h>>>0;};
 const sansClub=s=>s.national?.role?.club===false;
 const D2=['accession','nationale','champ','jlo-d2'],MONTE={accession:'elite',nationale:'accession','jlo-d2':'jlo-d1'},DESCEND={elite:'accession',accession:'nationale','jlo-d1':'jlo-d2'};
 function activer(s){if(monde(s)&&!obj(s.parcoursManager))s.parcoursManager={version:1,saisons:[],ete:null,lettres:[]};return present(s);}

 // Points du parcours aujourd'hui. `renvois` : liste à compter (défaut : tous).
 const age=(s,saison)=>Math.max(0,s.season-saison);
 function detail(s,renvois=arr(s.renvoi?.renvois)){
  const T=R(),out=[];
  for(const x of s.parcoursManager.saisons)for(const [i,k] of x.faits.entries())out.push({cle:k,saison:x.saison,points:x.points[i]*T.garde**age(s,x.saison)});
  for(const r of renvois)out.push({cle:'renvoi',saison:r.saison,points:T.points.renvoi*T.garde**age(s,r.saison)});
  return out;
 }
 function parcours(s,renvois){
  if(!present(s))return 0;
  const [bas,haut]=R().bornes;return Math.max(bas,Math.min(haut,Math.round(detail(s,renvois).reduce((n,x)=>n+x.points,0))));
 }
 // Renvoyé (renvoi-manager.cjs) : la réputation gardée sans club perd ce que coûte ce renvoi.
 function apresRenvoi(s){
  if(!present(s)||!Number.isInteger(s.national?.reputationGardee))return;
  const l=s.renvoi.renvois;s.national.reputationGardee=Math.max(0,Math.min(100,s.national.reputationGardee+parcours(s,l)-parcours(s,l.slice(0,-1))));
 }

 // ------------------------------------------------------------------ une saison finie
 function faitsSaison(s){
  const w=s.worldMode,moi=s.club,lid=CDWorldCareer.leagueId(s),l=w.leagues[lid];
  if(!l||lid==='guest')return [];
  const T=R(),out=[],table=CDWorldCareer.rows(s,lid),n=table.length,champion=l.champion===moi,rang=champion?1:table.findIndex(r=>r.clubId===moi)+1;
  const va=id=>!!id&&arr(w.nationale?.movement?.[id]||w.movement?.[id]||w.japan?.movement?.[id]).includes(moi);
  const monte=va(MONTE[lid]),descend=va(DESCEND[lid]);
  if(champion)out.push(D2.includes(lid)?'titre_d2':'titre');
  if(w.europe?.champions?.champion===moi)out.push('europe');
  if(w.europe?.challenge?.champion===moi)out.push('challenge');
  if(!D2.includes(lid)&&l.finalist===moi||['champions','challenge'].some(id=>w.europe?.[id]?.finalist===moi))out.push('finale');
  if(monte)out.push('montee');
  if(descend)out.push('relegation');
  const but=arr(s.nativeBoardCalendar?.season===s.season?s.nativeBoardCalendar.objectives:[]).find(o=>o.type==='rank'&&/^(pres|defi):/.test(String(o.id??'')))?.target;
  const promu=w.yearbook.at(-1)?.standings?.[lid]?.includes(moi)===false&&!DESCEND_DE(w,lid,moi);
  // Maintien : seulement là où l'on peut descendre, pour un promu ou un club attendu dans le dernier tiers.
  if(DESCEND[lid]&&!monte&&!descend&&(promu||but>n*2/3))out.push('maintien');
  if(Number.isInteger(but)&&rang>0&&but-rang>=T.ecarts.depasse)out.push('depasse');
  return out;
 }
 // Le club vient-il d'en dessus ? (un relégué qui reste dans sa nouvelle division ne s'est pas « maintenu »)
 const DESCEND_DE=(w,lid,moi)=>{const haut=MONTE[lid];return !!haut&&arr(w.yearbook.at(-1)?.standings?.[haut]).includes(moi);};
 const recent=s=>obj(s.renvoi)&&s.renvoi.depuis.saison===s.season&&s.worldMode.week-s.renvoi.depuis.semaine<nativeRenvoiReglages.delais.protection;
 function observe(){
  const s=etat();if(!present(s)||!monde(s)||s.phase!=='ended'||s.live||sansClub(s))return 0;
  const p=s.parcoursManager;if(p.saisons.some(x=>x.saison===s.season)||recent(s))return 0;
  const faits=faitsSaison(s);
  p.saisons=[...p.saisons,{saison:s.season,club:s.club,faits,points:faits.map(k=>R().points[k])}].slice(-MAX);
  return 1;
 }

 // ------------------------------------------------------------------ un club écrit après une belle saison
 const ordinal=n=>n===1?'1er':n+'e';
 function inviter(){
  const s=etat();if(!present(s)||!monde(s)||s.phase!=='ended'||s.live||sansClub(s))return 0;
  const p=s.parcoursManager,L=R().lettre;if(p.ete===s.season)return 0;
  const x=p.saisons.find(y=>y.saison===s.season);if(!x)return 0;
  p.ete=s.season;
  const beau=Object.keys(L.exploits).filter(k=>x.faits.includes(k)).sort((a,b)=>R().points[b]-R().points[a])[0],h=k=>hash([s.season,s.club,k].join(':'));
  if(!beau||s.managerMobility?.pending||h('lettre')%100>=L.chance||!worldActive()||!careerIntegrated()||!aiRosterActive())return 1;
  const reg=new Map(CDWorldCareer.edition(s).registry.clubs.map(c=>[c.id,c.country??null])),ici=worldClub(s.club).reputation,moi=managerMobilityProfile(),deja=new Set(p.lettres.slice(-4).map(l=>l.club));
  const rangs=s.clubs.map(c=>({id:c.id,rep:worldClub(c.id).reputation})).filter(c=>c.id!==s.club&&!deja.has(c.id)&&c.rep>=ici+L.ecart&&c.rep<=moi+L.marge&&CDWorldCareer.leagueId(s,c.id)!=='guest'&&s.worldMode.leagues[CDWorldCareer.leagueId(s,c.id)]?.champion!==c.id)
   .map(c=>({...c,note:c.rep+(reg.get(c.id)===reg.get(s.club)?L.pays:0)+h(c.id)%12+(s.passeManager?nativeSystems.domain('passeManager').banDete(s,c.id):0)})).sort((a,b)=>b.note-a.note||a.id-b.id);
  const cible=rangs.find(c=>managerMobilityOutlook(c.id)?.accepted);if(!cible)return 1;
  const id=cible.id,nom=String(s.clubs[id].name),lid=CDWorldCareer.leagueId(s,id),table=CDWorldCareer.rows(s,lid),mots=L.exploits[beau],n=p.lettres.length;
  const pr=s.clubDirections?.clubs?.[id]?.president?.name;
  const vars={club:nom,president:pr||'Le président de '+nom,championnat:CDWorldCareer.edition(s).registry.leagues.find(l=>l.id===lid)?.name||'',classement:ordinal(table.findIndex(r=>r.clubId===id)+1)+' sur '+table.length,exploit:mots[(n+Math.floor(n/6))%mots.length]};
  vars.exploit_maj=vars.exploit[0].toUpperCase()+vars.exploit.slice(1);
  // Tournures à la suite : la même ne revient qu'une fois les autres lues.
  if(!nativeSystems.domain('clubMail').deposer(s,'banc_ete',s.season+':'+id,vars,{club:id,tournure:hash(String(s.careerVariation?.seed??0))%97+n}))return 1;
  p.lettres=[...p.lettres,{saison:s.season,club:id}].slice(-MAX);
  if(!managerMobilityActive()){s.managerMobilityVersion=1;s.managerMobility=managerMobilityVierge();}
  return 1;
 }

 // ------------------------------------------------------------------ projection, validation
 function mot(v,s=etat()){const l=R().echelle.find(x=>v>=x[0]);return l[s?.identiteManager?.genre==='f'?2:1];}
 function project(){
  const s=etat();if(!s||!monde(s)||s.live||typeof managerMobilityProfile!=='function')return null;
  const valeur=managerMobilityProfile();if(!Number.isFinite(valeur))return null;
  let p=null;
  if(present(s)){
   const faits=detail(s).map(x=>({texte:R().libelles[x.cle],annee:(s.worldMode.startYear??2026)+x.saison,points:Math.round(x.points)})).filter(x=>x.points!==0);
   p={points:parcours(s),faits:faits.sort((a,b)=>Math.abs(b.points)-Math.abs(a.points)||b.annee-a.annee).slice(0,6)};
  }
  return {valeur,mot:mot(valeur,s),parcours:p};
 }
 function validate(s){
  const p=s?.parcoursManager;if(p===undefined)return true;
  const club=x=>int(x,0,s.clubs.length-1),cles=(x,l)=>obj(x)&&Object.keys(x).length===l.length&&l.every(k=>Object.hasOwn(x,k));
  check(cles(p,['version','saisons','ete','lettres'])&&p.version===1&&(p.ete===null||int(p.ete,1,s.season)),'état invalide');
  check(Array.isArray(p.saisons)&&p.saisons.length<=MAX&&p.saisons.every((x,i)=>cles(x,['saison','club','faits','points'])&&int(x.saison,i?p.saisons[i-1].saison+1:1,s.season)&&club(x.club)&&Array.isArray(x.faits)&&Array.isArray(x.points)&&x.faits.length===x.points.length&&new Set(x.faits).size===x.faits.length&&x.faits.every(k=>Object.hasOwn(R().points,k))&&x.points.every(n=>int(n,-50,50))),'saisons invalides');
  check(Array.isArray(p.lettres)&&p.lettres.length<=MAX&&p.lettres.every((x,i)=>cles(x,['saison','club'])&&int(x.saison,i?p.lettres[i-1].saison+1:1,s.season)&&club(x.club)),'lettres invalides');
  return true;
 }
 return {project,validate,activer,observe,inviter,parcours,apresRenvoi,mot,execute(){throw Error('Aucune commande de la réputation.');},installHooks(){return true;}};
}
module.exports={files,commands,factory,prelude};
