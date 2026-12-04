'use strict';
// Blessures de la saison du club du manager (décision de Léo, 30/11/2026, récap de la saison passée) : compteur
// persisté, seule donnée du récap gardée dans la sauvegarde (le reste est recalculé à l'arrêt, season-recap.cjs).
//
// Une blessure est comptée quand un joueur du club passe de valide à blessé. Relevés : avant et après l'entraînement
// de la semaine (trainWeek, blessures à l'entraînement), avant et après l'application des blessures d'une rencontre
// (applyMatchInjuries), et après chaque commande (worker : incidents du direct, rechutes, décisions médicales).
// Une blessure prolongée pendant qu'elle court (rechute, aggravation) ajoute ses semaines sans compter une blessure de plus.
// Nouvelle saison : compteur remis à zéro (saison de S différente de celle du compteur).
// Ancienne sauvegarde (sans S.blessuresSaison) : chargée telle quelle ; au premier relevé, compteur à zéro et blessures
// en cours marquées comme déjà connues (rien n'est inventé). Jamais de hasard ici : la carrière reste identique.
//
// Sauvegarde : S.blessuresSaison = {version:1, saison, nombre, semaines, plusLongue:{id, semaines}|null,
//  joueurs:{id:[nombre, semaines]}, ouvertes:{id:[semainesRestantes, semainesDeCetteBlessure]}}.
// Projection : clubLife.blessuresSaison = {saison, nombre, semaines} | null.
const files=Object.freeze([]),commands=Object.freeze([]);
function factory(){
 const VERSION=1,MAX_JOUEURS=400;
 const obj=x=>!!x&&typeof x==='object'&&!Array.isArray(x);
 const int=(x,a,b)=>Number.isSafeInteger(x)&&x>=a&&x<=b;
 const text=(x,max=180)=>typeof x==='string'&&x.length>0&&x.length<=max;
 const check=(ok,msg)=>{if(!ok)throw Error('Blessures de la saison : '+msg+'.');};
 const etat=()=>typeof S==='undefined'?null:S;
 const joueurs=s=>{const c=s?.clubs?.[s.club];return Array.isArray(c?.players)?c.players:[];};
 const semaines=p=>{const n=Number(p?.injury);return Number.isFinite(n)&&n>0?Math.max(1,Math.ceil(n)):0;};
 const neuf=(s,ouvertes={})=>({version:VERSION,saison:s.season,nombre:0,semaines:0,plusLongue:null,joueurs:{},ouvertes});
 // Blessures en cours connues sans être comptées (ancienne sauvegarde, nouvelle saison).
 const enCours=s=>{const o={};for(const p of joueurs(s)){const w=semaines(p);if(w&&p.id!=null)o[String(p.id)]=[w,w];}return o;};
 function reporter(s){
  const ouvertes=enCours(s);
  if(Object.keys(ouvertes).length)s.blessuresSaison=neuf(s,ouvertes);
 }
 function assurer(s){
  let st=s.blessuresSaison;
  if(!obj(st)||st.version!==VERSION)st=s.blessuresSaison=neuf(s,enCours(s));
  else if(st.saison!==s.season)st=s.blessuresSaison=neuf(s,{});
  return st;
 }
 // Relevé : nouvelles blessures, prolongations, guérisons.
 function releve(s){
  if(!s||!Number.isInteger(s.season)||!joueurs(s).length)return 0;
  const st=assurer(s),vus=new Set();let n=0;
  for(const p of joueurs(s)){
   if(p?.id==null)continue;
   const id=String(p.id),w=semaines(p),o=st.ouvertes[id];vus.add(id);
   if(w>0&&!o){
    st.ouvertes[id]=[w,w];st.nombre++;st.semaines+=w;const j=st.joueurs[id]||(st.joueurs[id]=[0,0]);j[0]++;j[1]+=w;n++;
    if(!st.plusLongue||w>st.plusLongue.semaines)st.plusLongue={id,semaines:w};
   }else if(w>0){
    if(w>o[0]){
     const plus=w-o[0],j=st.joueurs[id];
     o[1]+=plus;
     if(j){
      st.semaines+=plus;j[1]+=plus;
      if(!st.plusLongue||o[1]>st.plusLongue.semaines)st.plusLongue={id,semaines:o[1]};
     }
    }
    if(w!==o[0]){o[0]=w;n++;}
   }else if(o){delete st.ouvertes[id];n++;}
  }
  // Joueur parti (transfert, fin de contrat) : sa blessure n'est plus suivie ; ses chiffres de la saison restent.
  for(const id of Object.keys(st.ouvertes))if(!vus.has(id)){delete st.ouvertes[id];n++;}
  return n;
 }
 function observe(){
  const s=etat();
  if(!s||s.live&&!s.live.finished)return 0;
  return releve(s);
 }
 function project(){
  const st=etat()?.blessuresSaison;
  return obj(st)&&st.saison===S.season?{saison:st.saison,nombre:st.nombre,semaines:st.semaines}:null;
 }
 function validate(s){
  if(!s||s.blessuresSaison===undefined)return true;
  const st=s.blessuresSaison;
  check(obj(st)&&st.version===VERSION&&int(st.saison,1,1e6)&&int(st.nombre,0,1e6)&&int(st.semaines,0,1e7)&&obj(st.joueurs)&&obj(st.ouvertes),'état invalide');
  check(st.plusLongue===null||obj(st.plusLongue)&&text(st.plusLongue.id)&&int(st.plusLongue.semaines,1,1e4),'plus longue blessure invalide');
  check(Object.keys(st.joueurs).length<=MAX_JOUEURS&&Object.keys(st.ouvertes).length<=MAX_JOUEURS,'trop de joueurs');
  let nombre=0,total=0;
  // Une blessure connue au premier relevé peut se prolonger sans compter comme nouvelle.
  for(const [id,j] of Object.entries(st.joueurs)){check(text(id)&&Array.isArray(j)&&j.length===2&&int(j[0],0,1e4)&&int(j[1],1,1e6),'joueur invalide');nombre+=j[0];total+=j[1];}
  check(nombre===st.nombre&&total===st.semaines,'totaux incohérents');
  for(const [id,o] of Object.entries(st.ouvertes))check(text(id)&&Array.isArray(o)&&o.length===2&&int(o[0],1,1e4)&&int(o[1],o[0],1e4),'blessure en cours invalide');
  return true;
 }
 // Relevés autour des deux points où une blessure survient (entraînement, rencontre) : avant (guérisons de la veille)
 // et après (nouvelles blessures). Les enveloppes existantes (courrier, relève) sont gardées.
 function installHooks(){
  for(const name of ['trainWeek','applyMatchInjuries']){
   const prior=globalThis[name];
   if(typeof prior!=='function'||prior.__blessuresSaison)continue;
   const wrapped=function(){const s=etat();if(s)releve(s);const result=prior.apply(this,arguments);const t=etat();if(t)releve(t);return result;};
   Object.assign(wrapped,prior);wrapped.__blessuresSaison=true;globalThis[name]=wrapped;
  }
  return true;
 }
 return {project,validate,execute(){throw Error('Aucune commande des blessures de la saison.');},installHooks,observe,releve,reporter};
}
module.exports={files,commands,factory};
