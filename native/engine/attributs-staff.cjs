'use strict';
// Attributs communs du staff (décision de Léo, 31/12/2026 : « il faut que chaque membre du staff ait les mêmes attributs, juste plus
// ou moins élevés en fonction de leur rôle et compétences, capacités »). Une seule grille de 19, de 1 à 20, la même pour le manager
// (attributs-manager.cjs). Règles et chiffres : attributs-staff.json ; conception : docs/attributs-staff-manager-20261231.md.
//
//  - Rien dans la sauvegarde : les valeurs se déduisent du niveau, de la fonction, de l'identifiant, de l'âge et du passé de joueur.
//    La moyenne pondérée des attributs clés vaut niveau / 5 : le niveau, sa lettre et le salaire ne bougent pas. L'âge déplace le
//    profil, jamais cette moyenne.
//  - Effets existants : `niveau(p, attribut)` remplace p.level dans un calcul déjà là. Un profil moyen pour son métier et son niveau
//    rend exactement p.level ; l'écart est borné (±4 points de niveau).
//  - Effet nouveau : les entraîneurs en place pèsent sur la progression de la séance (±3 % au plus), pour tous les clubs, contre un
//    repère qui suit la base du club : un grand club ne gagne rien du seul fait d'être grand.
//  Jamais le score, la note d'un joueur, l'argent, la confiance du président ou le renvoi. Aucun tirage dans le hasard de la carrière.
//
// S.attributsStaff = {version:1}, posé à la création seulement (worker.cjs, marque de journal `attributsStaff`) ; sans lui, chaque
// lecture rend p.level et chaque facteur vaut 1 : une carrière d'avant se joue au bit près comme avant.
// Projection : champs `metier` et `attributs` de chaque membre (lecteurEcran). Écran : ui/immersive08/attributs_communs.gd (mêmes listes, comparées par
// tests/attributs-staff.cjs).
const files=Object.freeze([]),commands=Object.freeze([]);
const prelude='const nativeAttributsReglages='+JSON.stringify(require('./attributs-staff.json'))+';';
function factory(){
 const completion=(function staffCompletionPolicy(){return null;})();
 const g=globalThis,T=()=>nativeAttributsReglages,E=()=>nativeAttributsReglages.effets;
 const etat=()=>typeof S==='undefined'?null:S;
 const actif=s=>s?.attributsStaff?.version===1&&s.staffCareer?.version===1&&Array.isArray(s.staffCareer.people);
 const borne=(x,a,b)=>Math.max(a,Math.min(b,x));
 const hash=t=>{let h=2166136261;for(let i=0;i<t.length;i++){h^=t.charCodeAt(i);h=Math.imul(h,16777619);}h^=h>>>13;h=Math.imul(h,1540483477);return (h^h>>>15)>>>0;};
 const gens=s=>(s?.staffCareer?.people||[]).flat();
 function activer(s){
  if(typeof CDWorldCareer!=='undefined'&&CDWorldCareer.active(s)&&s.staffCareer?.version===1&&!s.attributsStaff)s.attributsStaff={version:1};
  return actif(s);
 }

 // ------------------------------------------------------------------ valeurs (pures ; mémoires sans effet sur le résultat)
 const DU_ROLE={coach:'assistant',assistant:'assistant',fitness:'conditioning',medical:'physio',analyst:'analyst',scout:'scout',formation:'formation'};
 const fonctions=new Map(),bases=new Map(),profils=new Map();
 // Fonction d'un membre : celle de son titre ; un entraîneur sans spécialité compte comme un adjoint, un poste hors liste comme un intendant.
 function fonction(p){
  const titre=String(p.roleLabel||p.role||''),cle=p.role+'|'+titre;let f=fonctions.get(cle);
  if(f===undefined){
   const c=completion.capabilities(titre);
   f=c.length>=4?'assistant':c.length>1&&c.includes('assistant')?c.find(x=>x!=='assistant'):c[0]||DU_ROLE[p.role]||'equipment';
   fonctions.set(cle,f);
  }
  return f;
 }
 const importance=(f,k)=>T().importance[k][T().fonctions.indexOf(f)];
 // Pentes d'une fonction : valeur attendue de chaque attribut, en écart à niveau / 5, et poids des clés.
 function base(f){
  let b=bases.get(f);
  if(!b){
   const cles=T().attributs.map(a=>a[0]),imp=cles.map(k=>importance(f,k)),poids=imp.map(n=>n>=3?n:0),total=poids.reduce((a,n)=>a+n,0);
   const pente=imp.map(n=>T().pente[n]),centre=pente.reduce((a,x,i)=>a+x*poids[i],0)/total;
   b={cles,poids,total,pente,attendu:pente.map(x=>x-centre)};bases.set(f,b);
  }
  return b;
 }
 // Profil : {v: 19 valeurs entières, attendu: valeur d'un collègue moyen du même métier et du même niveau}.
 function profil(p){
  const age=p.age??45,famille=p.conversion?.family,cle=p.id+'|'+p.level+'|'+age+'|'+p.role+'|'+(p.roleLabel||'')+'|'+(famille??'');
  let r=profils.get(cle);if(r)return r;
  const f=fonction(p),b=base(f),N=(Number.isFinite(p.level)?p.level:50)/5,a=borne((age-45)/10,-1.5,1.5),joueur=T().joueur[famille]||{};
  const brut=b.cles.map((k,i)=>{
   const d=(hash(p.id+'|a|'+k)%10001+hash(p.id+'|b|'+k)%10001)/10000-1;
   return b.pente[i]+d*T().tirage+(T().age[k]||0)*a+(joueur[k]||0);
  });
  const centre=brut.reduce((n,x,i)=>n+x*b.poids[i],0)/b.total;
  r={f,v:brut.map(x=>borne(Math.round(N+x-centre),1,20)),attendu:b.attendu.map(x=>N+x)};
  if(profils.size>=6000)profils.clear();
  profils.set(cle,r);return r;
 }
 const rang=k=>base('assistant').cles.indexOf(k);
 const valeur=(p,k)=>profil(p).v[rang(k)];
 // Nouveau dans notre club : son écart compte à moitié, de 2 à 8 semaines selon « Adaptation ». Lu sur son contrat et l'événement
 // d'embauche ; un membre déjà là, prolongé ou d'un autre club n'est pas concerné.
 function semainesAdaptation(p){const A=E().adaptation;return Math.round(A.max-(A.max-A.min)*borne((valeur(p,'adaptation')-A.de)/(A.a-A.de),0,1));}
 function arrive(s,p){
  if(p.clubId!==s.club||!s.staffEmployment)return false;
  const c=s.staffEmployment.contracts.find(x=>x.staffId===p.id&&x.clubId===s.club);
  if(!c||c.startSeason!==s.season||(s.worldMode?.week??s.round??0)-c.startWeek>=semainesAdaptation(p))return false;
  const e=(s.staffCareer.history||[]).filter(x=>x.id===p.id&&x.clubId===s.club).at(-1);
  return e?.kind==='hire'&&e.season===s.season;
 }
 // Écart au collègue moyen, en points d'attribut.
 function ecart(s,p,k){const r=profil(p),i=rang(k),d=r.v[i]-r.attendu[i];return arrive(s,p)?d/2:d;}

 // ------------------------------------------------------------------ effets
 // Niveau à lire pour cette tâche : p.level, décalé par l'attribut. Personne sans niveau ou carrière d'avant : p.level.
 function niveau(p,k,s=etat()){
  if(!p||!Number.isFinite(p.level)||!actif(s))return p?.level;
  const max=E().niveauMax;return borne(p.level+borne(ecart(s,p,k)*5,-max,max),40,85);
 }
 const part=(s,p,k,R)=>1+R.part*borne(ecart(s,p,k)/R.ecart,-1,1);
 // Renfort de staff-services (prévention : physique ; soins : soins) : 0,8 à 1,2 fois le bonus du poste.
 const poste=(p,k,s=etat())=>actif(s)?part(s,p,k,E().postes):1;
 // Mentorat : part ciblée des séances du jeune.
 const mentorat=(p,s=etat())=>p&&actif(s)?part(s,p,'gestion',E().mentorat):1;
 // Clause de formation : +1 à +3 points de niveau au lieu de +2.
 const formation=(p,gain,s=etat())=>{if(!actif(s))return gain;const d=ecart(s,p,'determination'),x=E().formation;return gain+(d>=x?1:d<=-x?-1:0);};
 // Entretien avec toi : l'imprévu d'une réponse (-1, 0, 0, 1) ne tombe jamais mal chez qui gère bien les gens, jamais bien chez l'autre.
 const entretien=(p,imprevu,s=etat())=>{if(!p||!actif(s)||!imprevu)return imprevu;const d=ecart(s,p,'gestion'),x=E().entretien;return d>=x?Math.max(0,imprevu):d<=-x?Math.min(0,imprevu):imprevu;};

 // Séance collective : quel attribut chaque groupe de qualités travaille (entrainement-cible.cjs).
 const DU_GROUPE={force:'physique',physique:'physique',vitesse:'physique',activation:'physique',melee:'conquete',touche:'conquete',conquete:'conquete',
  lancements:'attaque',ligne:'attaque',circulation:'attaque',transitions:'attaque',plaquage:'defense',miseEnPlace:'defense',passes:'technique',pied:'pied'};
 const TOTAL=6;
 const TERRAIN=['attaque','defense','conquete','pied','technique','physique'];
 // Poids des attributs dans la semaine d'un camp ; semaine sans séance connue : la semaine type du staff.
 function poidsSemaine(seances,camp){
  const d=typeof nativeSystems!=='undefined'?nativeSystems.domain('entrainementCible'):null,p={};if(!d)return p;
  const compter=l=>{for(const x of l){if(x?.camp&&x.camp!==camp)continue;const k=DU_GROUPE[d.groupe(x,camp==='avants')],n=d.COTE[x?.kind]?.[camp==='avants'?'a':'b']||0;if(k&&n)p[k]=(p[k]||0)+n;}};
  compter(seances||[]);if(!Object.keys(p).length)compter(d.STANDARD);
  return p;
 }
 // Meilleur du club dans chaque attribut du terrain, en écart au repère de sa base : -1 à 1. null : personne (neutre).
 function encadrement(s,ci){
  const R=E().seance,c=s.clubs[ci],mieux={};
  for(const l of s.staffCareer.people)for(const p of l){
   if(p.clubId!==ci||!Number.isFinite(p.level))continue;
   const roles=p.role==='fitness'?['physique']:p.role==='coach'||p.role==='assistant'?TERRAIN.slice(0,5):null;if(!roles)continue;
   const neuf=ci===s.club&&arrive(s,p);
   for(const k of roles){const [a,b]=R.repere[k];let x=borne((valeur(p,k)-a-b*(c.base??65))/R.ecart,-1,1);if(neuf)x/=2;if(mieux[k]===undefined||x>mieux[k])mieux[k]=x;}
  }
  return mieux;
 }
 function semaineDe(s,ci){
  if(ci!==s.club)return null;const e=g.nativeProgrammeEffets;
  return e&&g.nativeProgrammeDesactive!==true&&e.season===s.season&&e.round===s.round?e.seances:null;
 }
 // Part de progression (en %) que l'encadrement ajoute ou retire à la séance du club `ci`, par camp.
 function progression(s,ci){
  const moi=ci===s?.club?manager(s):null;
  if(!actif(s)&&!moi||!s.clubs?.[ci])return {avants:0,arrieres:0};
  const m=actif(s)?encadrement(s,ci):{},l=semaineDe(s,ci),out={};
  for(const camp of ['avants','arrieres']){
   const p=poidsSemaine(l,camp);let n=0,t=0;for(const [k,x] of Object.entries(p)){t+=x;n+=x*(E().seance.max*(m[k]??0)+(moi?moi.terrain(s,k):0));}
   out[camp]=t?Math.round(n/t*1000)/1000:0;
  }
  return out;
 }
 // Attributs du manager (attributs-manager.cjs), pour son club ; null sans eux.
 const manager=s=>s?.attributsManager&&typeof nativeSystems!=='undefined'?nativeSystems.domain('attributsManager'):null;
 // Séances jouées club par club (trainWeek, pré-saison) : l'encadrement se calcule une fois par club, au premier joueur.
 let dernier=null;
 function facteur(s,p,ci){
  const moi=manager(s);
  // Jeune du centre, entraîné hors de l'effectif : les attributs du manager seulement.
  if(!Number.isInteger(ci))return moi&&(s.development?.academy||[]).includes(p)?1+moi.jeunes(s,p)/100:1;
  if(!actif(s)&&!(moi&&ci===s.club))return 1;
  if(!dernier||dernier.s!==s||dernier.ci!==ci)dernier={s,ci,pct:progression(s,ci)};
  const pct=dernier.pct[p.fam<=3?'avants':'arrieres'];
  // Entraîneurs et manager réunis : ±6 % au plus.
  return 1+(moi&&ci===s.club?borne(pct+moi.jeunes(s,p),-TOTAL,TOTAL):pct)/100;
 }
 function installHooks(){
  g.CDAttributsStaff=api;
  if(typeof g.trainWeek==='function'&&!g.trainWeek.__attributsStaff){
   const avant=g.trainWeek,w=function(){dernier=null;try{return avant.apply(this,arguments);}finally{dernier=null;}};
   Object.assign(w,avant);w.__attributsStaff=true;g.trainWeek=w;
  }
  // Jeunes qui arrivent au centre : « Travail avec les jeunes » du responsable de la formation, même calcul et même borne (dist/development.js).
  if(typeof g.academyFormationStaffBonus==='function'&&!g.academyFormationStaffBonus.__attributsStaff){
   const avant=g.academyFormationStaffBonus,w=function(club){
    const s=etat();if(!actif(s))return avant.apply(this,arguments);
    const l=gens(s).filter(p=>p.clubId===club?.id&&p.role==='formation'&&Number.isFinite(p.level)).map(p=>niveau(p,'jeunes',s));
    return l.length?borne((Math.max(...l)-60)/10,-1.5,1.5):0;
   };
   w.__attributsStaff=true;g.academyFormationStaffBonus=w;
  }
  if(typeof g.developmentTraining==='function'&&!g.developmentTraining.__attributsStaff){
   const avant=g.developmentTraining,w=function(p,mode,ci){
    const s=etat(),f=mode==='repos'||!p||p.injury?1:facteur(s,p,ci);
    if(f===1)return avant.apply(this,arguments);
    const grow=g.growPlayer;
    g.growPlayer=function(q,xp,...reste){return grow.call(this,q,q===p&&Number.isFinite(xp)?xp*f:xp,...reste);};
    try{return avant.apply(this,arguments);}finally{g.growPlayer=grow;}
   };
   Object.assign(w,avant);w.__attributsStaff=true;g.developmentTraining=w;
  }
  return true;
 }

 // ------------------------------------------------------------------ projection
 const enFourchette=s=>s.qualitesJoueurs?.mode==='fourchette';
 // Demi-largeur des fourchettes d'un candidat : 2 à 6 points selon le meilleur « Juger le staff » du club.
 function flou(s){
  const F=E().fourchette,v=Math.max(0,...gens(s).filter(p=>p.clubId===s.club).map(p=>valeur(p,'jugeStaff')));
  return Math.round(F.max-(F.max-F.min)*borne((v-F.bas)/(F.haut-F.bas),0,1));
 }
 // Fourchette stable qui contient toujours la vraie valeur, sans qu'elle en soit le milieu.
 function fourchette(p,k,v,largeur){const bas=borne(v-hash('fourchette|'+p.id+'|'+k)%(largeur+1),1,Math.max(1,20-largeur));return [bas,Math.min(20,bas+largeur)];}
 // Ce que l'écran reçoit de chaque membre (staff-career.cjs, project) : `metier` et `attributs`, 19 lettres dans l'ordre de la
 // grille (A = 1 … T = 20). Dans une carrière « En fourchette », hors de notre club : `attributs` = les bas, `attributsHaut` = les
 // hauts, jamais la valeur. Rien dans une carrière d'avant.
 const lettres=v=>String.fromCharCode(...v.map(x=>64+x));
 function lecteurEcran(s){
  if(!actif(s))return ()=>null;
  const cache=enFourchette(s),l=cache?flou(s):0,cles=base('assistant').cles;
  return p=>{
   const r=profil(p);if(!cache||p.clubId===s.club)return {metier:r.f,attributs:lettres(r.v)};
   const f=r.v.map((v,i)=>fourchette(p,cles[i],v,l));return {metier:r.f,attributs:lettres(f.map(x=>x[0])),attributsHaut:lettres(f.map(x=>x[1]))};
  };
 }
 // Règle en vigueur ? (les valeurs partent avec chaque membre du staff)
 function project(){return actif(etat())?{version:1}:null;}
 function validate(s){
  if(s?.attributsStaff===undefined)return true;
  if(!(s.attributsStaff&&typeof s.attributsStaff==='object'&&Object.keys(s.attributsStaff).length===1&&s.attributsStaff.version===1))throw Error('Attributs du staff : état invalide.');
  return true;
 }
 const api=Object.freeze({actif,fonction,importance,profil,valeur,niveau,poste,mentorat,formation,entretien,progression,facteur,lecteurEcran});
 return {project,validate,activer,installHooks,execute(){throw Error('Aucune commande des attributs du staff.');},...api,_tests:{ecart,encadrement,poidsSemaine,semainesAdaptation,arrive,flou,fourchette}};
}
// Seule la politique locale de confiance est recomposée ici (même procédé que staff-services.cjs).
const serializedFactory=Function('return ('+factory.toString().replace('function staffCompletionPolicy(){return null;}',require('./staff-completion.cjs').factory.toString())+')')();
module.exports={files,commands,factory:serializedFactory,prelude};
