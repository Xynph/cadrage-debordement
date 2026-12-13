'use strict';
// Suspensions après carton (07/12/2026). Référence : règlement LNR 2026-27, livre 8 (version du 18/11/2026).
//  - rouge (ou carton orange direct) : commission après le match. L'arbitre du jeu n'expulse que pour jeu dangereux
//    (plaquage) : points d'entrée 2 / 6 / 10 semaines (art. 8039), contact à la tête au moins « moyen », réduction au
//    plus de moitié, récidive plus sévère ;
//  - deux jaunes dans le même match : 1 semaine, ces deux jaunes sortent du cumul (art. 8027) ;
//  - trois jaunes en saison régulière de championnat : 1 semaine, purgée sur un match de saison régulière, reportée à la
//    saison suivante s'il n'en reste plus (art. 8027.IV). Coupes continentales et sélections : trois jaunes, 1 semaine.
// Une semaine vaut un match officiel (art. 8042) : la purge reste celle de world-career.cjs (player.suspension).
//
// Carrières NOUVELLES seulement : S.suspensionsCartons est posé à la création (worker.cjs). Sans lui, rien n'est lu ni
// écrit. Tous les tirages viennent d'une empreinte (graine de création, saison, rencontre, joueur) : aucun Math.random,
// la suite aléatoire de la carrière ne bouge pas.
//
// Sauvegarde : S.suspensionsCartons = {version:1, sel, saison, jaunes:{id:{compteur:n}}, attente:{id:semaines},
//  antecedents:{id:nombre de passages pour un rouge}}.
const files=Object.freeze([]),commands=Object.freeze([]);
function factory(){
 const ENTREE=Object.freeze({inferieur:2,moyen:6,superieur:10});
 const EUROPE=['champions','challenge'];
 // Suivi de loin et sélections (aucun carton nominatif) : fréquences par équipe et par match, calées sur le moteur.
 const TAUX=Object.freeze({rouge:.035,double:.01,aucunJaune:.48,unJaune:.84});
 const obj=x=>!!x&&typeof x==='object'&&!Array.isArray(x);
 const int=(x,a,b)=>Number.isSafeInteger(x)&&x>=a&&x<=b;
 const check=(ok,msg)=>{if(!ok)throw Error('Suspensions : '+msg+'.');};
 const etat=s=>s&&obj(s.suspensionsCartons)?s.suspensionsCartons:null;
 function mix(text){let h=0x811c9dc5;for(let i=0;i<text.length;i++){h^=text.charCodeAt(i);h=Math.imul(h,0x01000193)>>>0;}h^=h>>>16;h=Math.imul(h,0x85ebca6b)>>>0;h^=h>>>13;h=Math.imul(h,0xc2b2ae35)>>>0;h^=h>>>16;return h>>>0;}
 const tirage=cle=>mix('discipline|'+cle)/4294967296;
 // Cartons des rencontres simulées, gardés le temps de la clôture de semaine (jamais sauvegardés).
 let releves=new Map();
 function creer(s,graine){
  if(typeof CDWorldCareer==='undefined'||!CDWorldCareer.active(s))return false;
  s.suspensionsCartons={version:1,sel:Number(graine)>>>0,saison:s.season,jaunes:{},attente:{},antecedents:{}};
  return true;
 }
 // Cartons d'un match du moteur complet : [{id, type:'jaune'|'double'|'rouge'}].
 function lire(l){
  const out=[];
  for(const sh of l?.sheets||[]){
   const jaunes=sh.yellowCounts||{},sortis=new Set(sh.sentOff||[]);
   for(const [id,n] of Object.entries(jaunes))if(n>=2)out.push({id,type:'double'});else if(n===1)out.push({id,type:'jaune'});
   for(const id of sortis)if(!(jaunes[id]>=2))out.push({id:String(id),type:'rouge'});
  }
  return out;
 }
 // Cartons tirés pour un camp sans moteur de match : `joueurs` [[id, minutes]], `jaunes` imposés par la feuille de
 // statistiques s'il y en a une.
 function tirer(cle,joueurs,jaunes){
  const total=joueurs.reduce((n,[,m])=>n+m,0),out=[];
  if(!total)return out;
  const choisir=quoi=>{let reste=tirage(cle+'|'+quoi)*total;for(const [id,m] of joueurs){reste-=m;if(reste<0)return id;}return joueurs[joueurs.length-1][0];};
  const u=tirage(cle+'|jaunes'),n=Number.isInteger(jaunes)?jaunes:u<TAUX.aucunJaune?0:u<TAUX.unJaune?1:2;
  const pris=new Map();
  for(let i=0;i<n;i++){const id=choisir('jaune'+i);pris.set(id,(pris.get(id)||0)+1);}
  if(tirage(cle+'|double')<TAUX.double){const id=choisir('second');pris.set(id,2);}
  for(const [id,k] of pris)out.push({id,type:k>=2?'double':'jaune'});
  if(tirage(cle+'|rouge')<TAUX.rouge){const id=choisir('expulse');if(pris.get(id)!==2)out.push({id,type:'rouge'});}
  return out;
 }
 // Barème d'un rouge : point d'entrée selon la gravité, puis réduction (au plus la moitié) ou majoration (récidive).
 function commission(cle,anterieurs=0){
  const tete=tirage(cle+'|tete')<.7,g=tirage(cle+'|gravite');
  const degre=tete?(g<.85?'moyen':'superieur'):(g<.5?'inferieur':g<.9?'moyen':'superieur');
  const entree=ENTREE[degre],moitie=Math.floor(entree/2),r=tirage(cle+'|reduction');
  let reduction=r<.6?moitie:r<.85?Math.ceil(moitie/2):0;
  if(anterieurs)reduction=Math.floor(reduction/2);
  const majoration=Math.min(3,anterieurs);
  return {tete,degre,entree,reduction,majoration,semaines:entree-reduction+majoration};
 }
 const trouver=(s,id,clubs)=>{for(const ci of clubs||s.clubs.keys()){const p=s.clubs[ci]?.players.find(x=>String(x.id)===id);if(p)return {p,ci};}return null;};
 const pluriel=n=>n+' match'+(n>1?'s':'')+' officiel'+(n>1?'s':'');
 const suspendre=(p,n)=>{p.suspension=(Number(p.suspension)||0)+n;};
 function courrier(titre,texte){if(typeof managerMessage==='function')managerMessage(titre,texte,'staff','team');}
 const duManager=(s,ci)=>ci===s.club&&s.national?.role?.club!==false;
 // Cartons d'une rencontre. `o` : {cle, compteur:'championnat'|'coupe'|édition|null, clubs?, avertir?:id=>boolean}.
 function appliquer(s,cartons,o){
  const st=etat(s);if(!st||!cartons.length)return;
  if(st.saison!==s.season){st.saison=s.season;st.jaunes={};}
  for(const {id:brut,type} of cartons){
   const id=String(brut),trouve=trouver(s,id,o.clubs);if(!trouve)continue;
   const {p,ci}=trouve,avertir=duManager(s,ci)||!!o.avertir?.(id);
   if(type==='rouge'){
    const c=commission(st.sel+'|'+s.season+'|'+o.cle+'|'+id,st.antecedents[id]||0);
    st.antecedents[id]=(st.antecedents[id]||0)+1;suspendre(p,c.semaines);
    if(avertir)courrier(p.name+' : '+pluriel(c.semaines)+' de suspension',
     'Commission de discipline après son carton rouge pour plaquage dangereux'+(c.tete?' avec contact à la tête':'')+'. Barème : '+c.entree+' semaines'
     +(c.reduction?', moins '+c.reduction+' pour circonstances atténuantes':'')+(c.majoration?', plus '+c.majoration+' pour récidive':'')+'.');
   }else if(type==='double'){
    suspendre(p,1);
    if(avertir)courrier(p.name+' : 1 match officiel de suspension','Deux cartons jaunes dans le même match.');
   }else if(o.compteur){
    const row=st.jaunes[id]??={},n=(row[o.compteur]||0)+1;
    if(n<3){row[o.compteur]=n;continue;}
    delete row[o.compteur];if(!Object.keys(row).length)delete st.jaunes[id];
    const championnat=o.compteur==='championnat';
    if(championnat)st.attente[id]=(st.attente[id]||0)+1;else suspendre(p,1);
    if(avertir)courrier(p.name+' : suspendu un match','Troisième carton jaune '+(championnat?'de la saison en championnat. Il manquera un match de saison régulière.':o.compteur==='coupe'?'en coupe continentale.':'en sélection.'));
   }
  }
 }
 // Clôture de semaine, rencontre par rencontre : `live` pour le match joué par le manager (direct ou délégué).
 function rencontre(s,f,live){
  if(!etat(s))return;
  const cartons=live?lire(live):[...(releves.get(f.id)?.values()||[])].flat();
  releves.delete(f.id);
  appliquer(s,cartons,{cle:f.id,clubs:[f.homeId,f.awayId],compteur:EUROPE.includes(f.competitionId)?'coupe':f.phase==='league'?'championnat':null});
 }
 function noter(id,camp,cartons){if(!releves.has(id))releves.set(id,new Map());releves.get(id).set(camp,cartons);}
 // Rencontre suivie de loin (league-detail.cjs), un camp à la fois.
 function loin(s,f,clubId,minutes,jaunes){
  const st=etat(s);if(!st)return;
  noter(f.id,clubId,tirer(st.sel+'|'+s.season+'|'+f.id+'|'+clubId,[...minutes].filter(([,m])=>m>0),jaunes));
 }
 // Matchs de sélection (international-native.cjs) : [{cle, fixtureId, nation, joueurs:[[id, minutes]]}].
 function selections(s,groupes){
  const st=etat(s);if(!st)return;
  const dirigee=s.national?.role?.nation;
  for(const g of groupes){
   const edition=/^(.*?-\d{4})(?:-|$)/.exec(g.fixtureId)?.[1]||g.fixtureId;
   appliquer(s,tirer(st.sel+'|'+g.cle,g.joueurs),{cle:g.cle,compteur:edition.slice(0,60),avertir:()=>!!dirigee&&g.nation===dirigee});
  }
  // Suspendu en cours de semaine : il quitte aussitôt la feuille composée par le manager.
  if(typeof viderIndisponiblesFeuille==='function')viderIndisponiblesFeuille();
 }
 // Club sans championnat dans le jeu (invités des coupes continentales) : une semaine sans rencontre vaut un match de son
 // championnat, non disputé ici. Rend les indices des clubs qui ont un championnat.
 function purgerSansChampionnat(s){
  const membres=new Set(Object.values(s.worldMode.leagues).flatMap(l=>l.members));
  const joue=new Set(s.worldMode.fixtures.filter(f=>f.week===s.round-1).flatMap(f=>[f.homeId,f.awayId]));
  s.clubs.forEach((c,ci)=>{
   if(membres.has(ci)||joue.has(ci))return;
   for(const p of c.players)if(p.suspension>0&&!p.injury&&!CDWorldCareer.clubReleaseOn(s,p.id))p.suspension--;
  });
  return membres;
 }
 // Nouvelle semaine : la suspension de cumul en championnat commence quand le prochain match du club est de saison régulière.
 function ouvrirSemaine(s){
  releves=new Map();
  const st=etat(s);if(!st)return;
  const membres=purgerSansChampionnat(s);
  for(const [id,n] of Object.entries(st.attente)){
   const trouve=trouver(s,id);if(!trouve)continue;
   // Sans championnat, aucun match de saison régulière à attendre.
   if(membres.has(trouve.ci)){
    const prochain=CDWorldCareer.fixtures(s).filter(f=>f.homeId===trouve.ci||f.awayId===trouve.ci).sort((a,b)=>a.date<b.date?-1:a.date>b.date?1:0)[0];
    if(!prochain||prochain.phase!=='league'||EUROPE.includes(prochain.competitionId))continue;
   }
   suspendre(trouve.p,n);delete st.attente[id];
  }
 }
 function validate(s){
  if(!s||s.suspensionsCartons===undefined)return true;
  const st=s.suspensionsCartons;
  check(obj(st)&&st.version===1&&int(st.sel,0,0xffffffff)&&int(st.saison,1,s.season)&&obj(st.jaunes)&&obj(st.attente)&&obj(st.antecedents),'état invalide');
  check(Object.values(st.jaunes).every(row=>obj(row)&&Object.values(row).every(n=>int(n,1,2))),'cumul de cartons invalide');
  check([st.attente,st.antecedents].every(x=>Object.values(x).every(n=>int(n,1,1000))),'compteurs invalides');
  return true;
 }
 function project(){return undefined;}
 function execute(){throw Error('Suspensions : aucune commande.');}
 function installHooks(){
  if(typeof applyMatchInjuries==='function'&&!applyMatchInjuries.__suspensions){
   const original=applyMatchInjuries,wrapped=function(l){
    if(etat(S)&&l?.worldContext&&l.worldContext.competitionId!=='amical')noter(l.worldContext.id,'moteur',lire(l));
    return original.apply(this,arguments);
   };
   Object.assign(wrapped,original);wrapped.__suspensions=true;applyMatchInjuries=wrapped;
  }
  return true;
 }
 return {ENTREE,creer,lire,tirer,commission,appliquer,rencontre,loin,selections,ouvrirSemaine,validate,project,execute,installHooks,clearTransient(){releves=new Map();}};
}
module.exports={files,commands,factory};
