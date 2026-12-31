'use strict';
// Attributs du manager (décision de Léo du 31/12/2026, « comme le staff de Football Manager ») : dix-sept valeurs de 1 à 20, visibles,
// chacune avec un effet réel, petit et borné. Réglages, noms et mots : attributs-manager.json (copie lue par l'écran de création :
// native/godot/ui/immersive08/attributs_manager.json, identique : tests/attributs-manager.cjs).
//
//  - 10 est neutre : chaque système rend alors exactement ce qu'il rendait avant. Les managers adverses n'ont pas d'attributs ;
//    au-dessous de 10, l'effet joue contre le joueur, au-dessus pour lui.
//  - Départ : passé, poste, rugby défendu et caractère déplacent des points (somme nulle : même total pour tous) ; le diplôme en
//    ajoute ou en retire, et relève les attentes (diplomes-manager.cjs). Rien ne vient du genre ni de la nationalité.
//  - Carrière : des actes déjà mémorisés (matchs, causeries, entretiens, contrats, rapports) font monter d'un point, quatre fois par
//    saison au plus, dans la limite du diplôme. Aucun attribut ne baisse. Chaque hausse est annoncée avec sa raison.
//  Aucun tirage dans le hasard de la carrière (empreintes).
//
//  Où cela agit (sans S.attributsManager, valeur neutre) : progression à l'entraînement (dist/development.js), préparation du match
//  (dist/match-preparation.js), pénalités (dist/match-pilotage.js), causeries (dist/match-pilotage.js), entretiens (conversations.cjs),
//  rapports et potentiel (player-knowledge.cjs), avis sur le staff (staff-negociation.cjs), agents (nego-donnant.cjs), moral (ici).
//
// Sauvegarde, posée à la création seulement (worker.cjs, marque de journal `attributsManager`) ; une carrière d'avant n'a rien :
//  S.attributsManager = {version:1, valeurs:{17}, depart:{17}, diplome:niveau, arrivee:{club, saison, semaine}, actes:{attribut:n},
//   vus:{match, entretien, causerie, rapports, staff}, hausses:[{attribut, valeur, saison, date, diplome:bool}]}.
// Projection : clubLife.attributsManager (voir project).
const files=Object.freeze([]),commands=Object.freeze([]);
const prelude='const nativeAttributsReglages='+JSON.stringify(require('./attributs-manager.json'))+';';
function factory(){
 const R=()=>nativeAttributsReglages,LISTE=()=>R().groupes.flatMap(([,l])=>l),MAX=120;
 const obj=x=>!!x&&typeof x==='object'&&!Array.isArray(x),int=(x,a,b)=>Number.isSafeInteger(x)&&x>=a&&x<=b,texte=(x,n=240)=>typeof x==='string'&&x.length<=n;
 const check=(ok,msg)=>{if(!ok)throw Error('Attributs du manager : '+msg+'.');};
 const borne=(x,a,b)=>Math.max(a,Math.min(b,x));
 const etat=()=>typeof S==='undefined'?null:S;
 const present=s=>obj(s?.attributsManager)&&s.attributsManager.version===1;
 const monde=s=>typeof CDWorldCareer!=='undefined'&&CDWorldCareer.active(s)&&!!s.worldMode;
 const sansClub=s=>s.national?.role?.club===false;
 const hash=t=>{let h=2166136261;for(const c of String(t)){h^=c.charCodeAt(0);h=Math.imul(h,16777619);}h^=h>>>13;h=Math.imul(h,1540483477);return (h^h>>>15)>>>0;};
 const graine=s=>String(s.careerVariation?.seed??0);
 // Profil de départ d'une identité (même calcul que l'écran de création).
 function profil(m){
  const T=R(),out={},d=T.diplome[m.diplome]??0;
  for(const k of LISTE()){
   let v=10;for(const x of [T.passe[m.passe],m.poste===null||m.poste===undefined?null:T.poste[m.poste],T.rugby[m.rugby],T.caractere[m.caractere]])v+=x?.[k]??0;
   if(T.apprises.includes(k))v+=d;
   out[k]=borne(v,T.bornes[0],T.bornes[1]);
  }
  return out;
 }
 const semaineDe=s=>s.worldMode?.week??s.round??0;
 function activer(s){
  const m=s?.identiteManager;
  if(monde(s)&&obj(m)&&!obj(s.attributsManager)){
   const v=profil(m);
   s.attributsManager={version:1,valeurs:v,depart:{...v},diplome:m.diplome,arrivee:{club:s.club,saison:s.season,semaine:semaineDe(s)},actes:{},vus:{match:null,entretien:null,causerie:null,rapports:0,staff:null},hausses:[]};
  }
  return present(s);
 }
 // Écart à la valeur neutre, 0 sans la règle ou sans club.
 const x=(s,k)=>present(s)&&!sansClub(s)?s.attributsManager.valeurs[k]-10:0;

 // ------------------------------------------------------------------ effets (lectures pures)
 // Facteur de progression d'un joueur à la séance de la semaine : ce que valent les séances de son camp pour ce manager.
 function progression(s,p,ci){
  if(!present(s)||sansClub(s)||ci!==null&&ci!==undefined&&ci!==s.club)return 1;
  const jeune=Number(p?.age)<=21?x(s,'jeunes')*R().pas.jeunes:0;
  if(ci===null||ci===undefined)return (s.development?.academy||[]).includes(p)?1+x(s,'jeunes')*R().pas.jeunes/100:1;
  const E=nativeSystems.domain('entrainementCible'),e=globalThis.nativeProgrammeEffets,avant=Number(p?.fam)<=3;
  const poses=e&&globalThis.nativeProgrammeDesactive!==true&&e.season===s.season&&e.round===s.round&&Array.isArray(e.seances)?e.seances.filter(y=>y&&typeof y.kind==='string'&&(!y.camp||y.camp==='collectif'||y.camp===(avant?'avants':'arrieres'))):[];
  let n=0,t=0;
  for(const y of poses.length?poses:E.STANDARD){
   const g=E.groupe(y,avant);if(g==='recuperation')continue;
   const a=R().seances[g];n++;if(a)t+=x(s,a)*R().pas[a];
  }
  return 1+((n?t/n:0)+jeune)/100;
 }
 // Puissance de la préparation collective du match (0,55 à 1, comme avant).
 const preparation=(s,ci,v)=>{const d=ci===s?.club?x(s,'tactique'):0;return d?Math.round(borne(v*(1+d*R().pas.tactique/100),.55,1)*100)/100:v;};
 const penalites=(s,ci)=>ci===s?.club?1-x(s,'discipline')*R().pas.discipline/100:1;
 // Causerie : écart de réaction des premières semaines dans un club, et part de l'usure d'un ton répété.
 function causerie(s){
  const d=x(s,'adaptation'),a=s?.attributsManager?.arrivee;
  const neuf=d&&a&&a.saison===s.season&&semaineDe(s)-a.semaine<R().adaptationSemaines;
  return {ecart:neuf?d*R().pas.adaptation:0,usure:1-x(s,'motivation')*R().pas.motivation/100};
 }
 // Entretien : un cran de mieux (ou de moins bien), d'autant plus souvent que l'écart est grand.
 const entretien=(s,cle)=>{const d=x(s,'gestion');return d&&hash(graine(s)+'|gestion|'+cle)%100<Math.abs(d)*R().pas.gestion?Math.sign(d):0;};
 // Rapport d'observation : 1, un premier rapport suffit ; -1, deux n'y suffisent pas ; 0, comme avant.
 const rapport=(s,id)=>{const d=x(s,'niveau');return d&&hash(graine(s)+'|niveau|'+id)%100<Math.abs(d)*R().pas.niveau?Math.sign(d):0;};
 const potentiel=(s,largeur)=>{const d=x(s,'potentiel');return d?borne(largeur-Math.round(d*R().pas.potentiel),3,9):largeur;};
 const avisStaff=(s,flou)=>{const d=x(s,'staff');return d?Math.max(1,flou-Math.trunc(d*R().pas.staff)):flou;};
 const agent=s=>1-x(s,'negociation')*R().pas.negociation/100;

 // ------------------------------------------------------------------ ce qui fait progresser
 const acte=(s,k)=>{const a=s.attributsManager.actes;a[k]=Math.min(60,(a[k]||0)+1);};
 // Dernier match du club, compté une fois : [clé, notre côté, résultat].
 function match(s){
  const l=s.live,fini=l?.finished&&l.userSide>=0&&l.pair?.[l.userSide]===s.club&&l.worldContext?.id&&(s.worldMode.resultConfirmed||s.worldMode.day===undefined);
  const h=fini?null:[...(s.history||[])].reverse().find(r=>r&&Array.isArray(r.pair)&&r.pair.includes(s.club)&&Array.isArray(r.score)&&(r.season??s.season)===s.season);
  const r=fini?{cle:l.worldContext.id,pair:l.pair,score:l.score,tries:l.tries,stats:l.stats}:h?{cle:h.fixtureId??h.week+':'+h.pair.join('-'),pair:h.pair,score:h.score,tries:h.tries,stats:h.stats}:null;
  return r&&{...r,cle:s.season+':'+r.cle};
 }
 function lireMatch(s){
  const a=s.attributsManager,r=match(s);if(!r||r.cle===a.vus.match)return;
  const avant=a.vus.match;a.vus.match=r.cle;
  if(a.arrivee.club!==s.club){a.arrivee={club:s.club,saison:s.season,semaine:semaineDe(s)};return;}
  const i=r.pair.indexOf(s.club),j=1-i,gagne=r.score[i]>r.score[j],perdu=r.score[i]<r.score[j],m=r.stats?.[i],o=r.stats?.[j],t=r.tries||[0,0];
  if(perdu){const d=Math.trunc(x(s,'determination')*R().pas.determination);if(d&&Number.isFinite(s.morale))s.morale=borne(s.morale+d,25,98);}
  if(t[i]>=4)acte(s,'attaque');
  if(t[j]<=1)acte(s,'defense');
  if(m&&o){
   const part=y=>(y.scrumsWon+y.lineoutsWon)/Math.max(1,y.scrums+y.lineouts);
   if(m.scrums+m.lineouts>=8&&part(m)>part(o))acte(s,'conquete');
   const tirs=m.goalAttempts+m.conversionAttempts;if(tirs>=4&&(m.goals+m.conversions)/tirs>=.8)acte(s,'pied');
   if(m.possession>o.possession)acte(s,'technique');
   if(m.penalties<=o.penalties&&!m.yellows)acte(s,'discipline');
   if(m.territory>o.territory&&gagne)acte(s,'physique');
  }
  if(gagne&&s.collectiveFocus&&s.collectiveFocus!=='aucune')acte(s,'tactique');
  if(gagne&&i===1)acte(s,'adaptation');
  // Une victoire juste après une défaite.
  if(gagne&&avant){const miens=(s.history||[]).filter(y=>Array.isArray(y?.pair)&&y.pair.includes(s.club)&&Array.isArray(y.score)&&(y.season??s.season)===s.season),k=miens.findIndex(y=>s.season+':'+(y.fixtureId??'')===r.cle),q=miens[k<0?miens.length-1:k-1];if(q){const n=q.pair.indexOf(s.club);if(q.score[n]<q.score[1-n])acte(s,'determination');}}
  const ages=new Map((s.clubs[s.club].players||[]).map(p=>[p.id,p.age]));
  if((s.lineup||[]).concat(s.reserves||[]).filter(id=>ages.get(id)<=21).length>=3)acte(s,'jeunes');
 }
 function lireActes(s,commande){
  const a=s.attributsManager,v=a.vus;
  const c=s.conversations?.historique?.[0];if(c&&c.id!==v.entretien){v.entretien=c.id;if(c.effet>=3)acte(s,'gestion');}
  const q=s.contextualMatch?.receipts?.at(-1),cq=q?q.key+':'+q.phase:null;if(cq&&cq!==v.causerie){v.causerie=cq;if(q.status==='decided'&&q.moraleDelta>0)acte(s,'motivation');}
  const n=(s.playerKnowledge?.jobs||[]).filter(j=>j.status==='done').length;if(n>v.rapports)acte(s,'niveau');v.rapports=n;
  if(commande==='nego_signer')acte(s,'negociation');
  if(commande==='promote_academy')acte(s,'potentiel');
  if(commande==='staff_nego_offre'){
   const ids=(s.staffCareer?.people||[]).flat().filter(p=>p?.clubId===s.club).map(p=>p.id).sort().join('|'),e=String(hash(ids));
   if(v.staff!==null&&v.staff!==e)acte(s,'staff');v.staff=e;
  }else if(v.staff===null&&commande==='new_career')v.staff=String(hash((s.staffCareer?.people||[]).flat().filter(p=>p?.clubId===s.club).map(p=>p.id).sort().join('|')));
 }
 const plafond=s=>R().plafond[s.diplomesManager?.niveau??s.attributsManager.diplome]??20;
 const seuil=(k,v)=>(R().progression.bases[k]??R().progression.base)+Math.max(0,v-8);
 function lettre(s,type,cle,vars){
  if(!obj(s.clubMail)||s.clubMail.last===null||s.worldMode?.day===undefined)return;
  nativeSystems.domain('clubMail').deposer(s,type,cle,vars,{tournure:hash(graine(s)+type)%97+s.attributsManager.hausses.length});
 }
 function jourDe(s){try{return CDWorldCareer.calendarToday(s);}catch(e){return null;}}
 function monter(s){
  const a=s.attributsManager,j=jourDe(s);if(typeof j!=='string')return;
  // Diplôme obtenu : un point dans tout ce qui s'apprend en cours.
  const n=s.diplomesManager?.niveau;
  if(n&&n!==a.diplome){
   a.diplome=n;const gagnes=[];
   for(const k of R().apprises)if(a.valeurs[k]<plafond(s)){a.valeurs[k]++;gagnes.push(k);a.hausses.push({attribut:k,valeur:a.valeurs[k],saison:s.season,date:j,diplome:true});}
   a.hausses=a.hausses.slice(-MAX);
   if(gagnes.length)lettre(s,'attribut_diplome',j,{nombre:gagnes.length,liste:gagnes.slice(0,4).map(k=>R().noms[k].toLowerCase()).join(', '),plafond:plafond(s)});
  }
  if(a.hausses.filter(h=>h.saison===s.season&&!h.diplome).length>=R().progression.saison)return;
  const k=LISTE().filter(y=>a.valeurs[y]<plafond(s)&&(a.actes[y]||0)>=seuil(y,a.valeurs[y])).sort((y,z)=>(a.actes[z]-seuil(z,a.valeurs[z]))-(a.actes[y]-seuil(y,a.valeurs[y]))||(y<z?-1:1))[0];
  if(!k)return;
  a.actes[k]=0;a.valeurs[k]++;a.hausses=[...a.hausses,{attribut:k,valeur:a.valeurs[k],saison:s.season,date:j,diplome:false}].slice(-MAX);
  lettre(s,'attribut_hausse',j+':'+k,{attribut:R().noms[k],valeur:a.valeurs[k],raison:R().raisons[k],effet:effet(k,a.valeurs[k])});
 }
 function observe(commande=''){
  const s=etat();if(!present(s)||!monde(s)||sansClub(s))return 0;
  lireMatch(s);lireActes(s,commande);
  if(!s.live&&s.phase!=='ended')monter(s);
  return 1;
 }
 // ------------------------------------------------------------------ l'effet en mots, projection, validation
 const signe=n=>{const y=Math.round(n*10)/10;return y===0?'0':(y>0?'+':'−')+String(Math.abs(y)).replace('.',',');};
 // Unités à l'envers : une bonne note réduit l'usure, les fautes, la marge des agents, les marges d'erreur.
 const INVERSE=['discipline','motivation','potentiel','staff','negociation'];
 function effet(k,v){
  const d=v-10,p=R().pas[k];
  let n=d*p;
  if(k==='determination'||k==='staff')n=Math.trunc(n);
  if(k==='potentiel')n=5-borne(5-Math.round(n),3,9);
  if(k==='adaptation')n*=100;
  return R().effets[k].replace('{v}',signe(INVERSE.includes(k)?-n:n));
 }
 function project(){
  const s=etat();if(!present(s)||!monde(s))return null;
  const a=s.attributsManager;
  return {valeurs:{...a.valeurs},depart:{...a.depart},total:LISTE().reduce((n,k)=>n+a.valeurs[k],0),plafond:plafond(s),effets:Object.fromEntries(LISTE().map(k=>[k,effet(k,a.valeurs[k])])),
   hausses:a.hausses.slice(-8).reverse().map(h=>({...h,nom:R().noms[h.attribut],raison:h.diplome?'diplôme':R().raisons[h.attribut]}))};
 }
 function validate(s){
  const a=s?.attributsManager;if(a===undefined)return true;
  const L=LISTE(),cles=(y,l)=>obj(y)&&Object.keys(y).length===l.length&&l.every(k=>Object.hasOwn(y,k)),notes=y=>cles(y,L)&&L.every(k=>int(y[k],1,20));
  check(cles(a,['version','valeurs','depart','diplome','arrivee','actes','vus','hausses'])&&a.version===1&&notes(a.valeurs)&&notes(a.depart)&&L.every(k=>a.valeurs[k]>=a.depart[k])&&Object.hasOwn(R().plafond,a.diplome),'valeurs invalides');
  check(cles(a.arrivee,['club','saison','semaine'])&&int(a.arrivee.club,0,s.clubs.length-1)&&int(a.arrivee.saison,1,s.season)&&int(a.arrivee.semaine,0,1000),'arrivée invalide');
  check(obj(a.actes)&&Object.entries(a.actes).every(([k,n])=>L.includes(k)&&int(n,0,60)),'actes invalides');
  check(cles(a.vus,['match','entretien','causerie','rapports','staff'])&&['match','entretien','causerie','staff'].every(k=>a.vus[k]===null||texte(a.vus[k],600))&&int(a.vus.rapports,0,1000),'mémoire invalide');
  check(Array.isArray(a.hausses)&&a.hausses.length<=MAX&&a.hausses.every(h=>cles(h,['attribut','valeur','saison','date','diplome'])&&L.includes(h.attribut)&&int(h.valeur,2,20)&&int(h.saison,1,s.season)&&/^\d{4}-\d{2}-\d{2}$/.test(h.date)&&typeof h.diplome==='boolean'),'hausses invalides');
  return true;
 }
 return {project,validate,activer,profil,observe,progression,preparation,penalites,causerie,entretien,rapport,potentiel,avisStaff,agent,effet,execute(){throw Error('Aucune commande des attributs du manager.');},installHooks(){return true;}};
}
module.exports={files,commands,factory,prelude};
