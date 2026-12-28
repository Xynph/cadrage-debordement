'use strict';
// Le moral du vestiaire suit les résultats (option B, décision de Léo du 26/12/2026). Réglages et phrases : moral-vestiaire.json.
//  - Chaque lundi (clôture de la semaine), le moral revient d'un quart vers ce que disent les cinq derniers matchs officiels de la
//    saison. Un match vaut selon son résultat, corrigé de ce qu'on attendait du club (force des deux clubs et terrain) : perdre de
//    peu chez le favori pèse moins que perdre un match à sa portée.
//  - Conférences, causeries, promesses et entretiens gardent tous leurs effets ; ils s'usent avec ce retour, en quelques semaines.
//  - Semaine sans match du club (avant-saison, trêve) : le moral peut remonter, jamais baisser. Les amicaux n'entrent pas dans
//    l'historique officiel : ils ne comptent pas.
//  - Même règle pour tous les clubs : elle remplace, pour ceux que l'ordinateur dirige, MORAL_IA_MONDE (dist/opposition.js).
// Aucun tirage, rien de plus dans la sauvegarde : tout se relit dans S.history. Ligne de journal sans la marque
// `moralResultats` : ancien calcul (+6 / −5 / +1 pour le club du manager, MORAL_IA_MONDE pour les autres).
// Projection : clubLife.relationships.moraleCause = {texte, sens (-1, 0, 1)} | null (relationships.cjs).
const files=Object.freeze([]),commands=Object.freeze([]);
const prelude='const nativeMoralVestiaire='+JSON.stringify(require('./moral-vestiaire.json'))+';';
function factory(){
 const R=()=>nativeMoralVestiaire;
 const borne=(x,a,b)=>Math.max(a,Math.min(b,x));
 const dansBornes=x=>borne(x,R().bornes.min,R().bornes.max);
 const actif=()=>typeof S!=='undefined'&&!!S?.worldMode&&!globalThis.nativeAncienMoralResultats;
 const lire=ci=>(ci===S.club?S.morale:S.clubs[ci].morale)??75;
 const ecrire=(ci,v)=>{if(ci===S.club)S.morale=v;else S.clubs[ci].morale=v;};
 // Écart au score du point de vue de `ci` (match à élimination compris : le vainqueur désigné l'emporte).
 function issue(r,ci){
  if(typeof CDFranceCompetition!=='undefined'&&CDFranceCompetition.active(S))return Math.sign(CDFranceCompetition.outcome(r,ci));
  const i=r.pair.indexOf(ci);return Math.sign(r.score[i]-r.score[1-i]);
 }
 // Force d'un club : moyenne des notes de ses `joueurs` meilleurs joueurs, au moment du calcul.
 function force(ci){
  const n=S.clubs[ci].players.map(p=>p.rating).sort((a,b)=>b-a).slice(0,R().attente.joueurs);
  return n.length?n.reduce((a,b)=>a+b,0)/n.length:70;
 }
 // Chances de gagner de `ci` avant le match, 0 à 1.
 function chances(r,ci,forces=force){
  const A=R().attente,i=r.pair.indexOf(ci),ecart=forces(ci)-forces(r.pair[1-i]);
  return 1/(1+Math.exp(-(A.parPoint*ecart+(r.neutral?0:i===0?A.domicile:-A.domicile))));
 }
 function valeur(r,ci,forces){
  const A=R().attente,d=issue(r,ci),i=r.pair.indexOf(ci);
  return (d>0?1:d<0?0:.5)+A.poids*(.5-chances(r,ci,forces))+(d<0&&r.score[1-i]-r.score[i]<=A.courte?A.bonusCourte:0);
 }
 // Derniers matchs officiels de la saison par club, du plus récent au plus ancien (S.history repart de zéro chaque saison).
 function derniers(clubs,combien=R().matchs){
  const out=new Map(clubs.map(ci=>[ci,[]]));let reste=out.size;
  for(let n=S.history.length-1;n>=0&&reste;n--)for(const ci of S.history[n].pair){
   const l=out.get(ci);if(!l||l.length>=combien)continue;
   l.push(S.history[n]);if(l.length===combien)reste--;
  }
  return out;
 }
 function vise(ci,matchs,forces){
  const n=R().matchs,V=R().vise,somme=matchs.reduce((t,r)=>t+valeur(r,ci,forces),0)+.5*(n-matchs.length);
  return V.perdu+(V.gagne-V.perdu)*somme/n;
 }
 // Le jour du résultat ; null : ancien calcul.
 function resultat(d,avant){
  if(!actif())return null;
  const P=R().resultat;return dansBornes(avant+(d>0?P.victoire:d<0?P.defaite:P.nul));
 }
 // Montée freinée près de 100 (Léo, 28/12/2026 ; marque `plafondMoral`) : au-delà du seuil, chaque point reçu compte d'autant
 // moins que le moral est haut (ce qui sépare de 100 fond de 1/e tous les `100-seuil` points reçus). Les baisses restent entières.
 function freine(avant,apres){
  if(!(apres>avant))return apres;
  const seuil=R().frein.seuil,pas=100-seuil,sous=Math.max(0,Math.min(apres,seuil)-avant),depart=Math.max(avant,seuil),reste=apres-avant-sous;
  if(reste<=0)return apres;
  return Math.max(avant,Math.round(100-(100-depart)*Math.exp(-reste/pas)));
 }
 // Fin d'une commande : `club`, `saison`, `avant` = le moral d'avant elle. Changement de club ou de saison : ce n'est pas un gain.
 function freiner(club,saison,avant){
  if(!actif()||globalThis.nativeAncienPlafondMoral||S.club!==club||S.season!==saison||!Number.isFinite(avant)||!Number.isFinite(S.morale))return;
  if(!(S.morale>avant))return;
  const brut=S.morale;S.morale=freine(avant,brut);
  // Le bilan de la conférence qui vient d'être tenue montre le moral réel.
  const o=S.pressConference?.lastOutcome;
  if(o&&o.after.morale===brut&&o.before.morale===avant){o.after.morale=S.morale;o.delta.morale=S.morale-avant;}
 }
 // Clôture de la semaine : `resultats`, matchs de la semaine.
 function lundi(resultats){
  if(!actif())return false;
  const joue=new Set(resultats.flatMap(r=>r.pair)),listes=derniers(S.clubs.map((c,ci)=>ci)),notes=new Map(),
   forces=ci=>{if(!notes.has(ci))notes.set(ci,force(ci));return notes.get(ci);};
  for(const [ci,matchs] of listes){
   const m=lire(ci),v=Math.round(dansBornes(m+(vise(ci,matchs,forces)-m)*R().retour));
   if(joue.has(ci)||v>m)ecrire(ci,v);
  }
  return true;
 }
 // Une phrase pour le manager, sans chiffre d'effet.
 const NOMBRES=['zéro','Une','Deux','Trois','Quatre','Cinq'];
 function cause(){
  if(!actif()||!Number.isFinite(S.morale))return null;
  const P=R().phrases,A=R().attente,matchs=derniers([S.club]).get(S.club),dire=(cle,sens,n)=>({texte:P[cle].replace('{n}',NOMBRES[n]??String(n)),sens});
  if(!matchs.length)return dire('aucun',0);
  const issues=matchs.map(r=>issue(r,S.club)),r=matchs[0],p=chances(r,S.club),i=r.pair.indexOf(S.club);
  let suite=1;while(suite<issues.length&&issues[suite]===issues[0])suite++;
  const cible=vise(S.club,matchs);
  if(issues[0]>0&&p<=1-A.favori)return dire('exploit',1);
  if(issues[0]&&suite>=2)return S.morale-cible>=R().ecartMots&&issues[0]<0?dire('mots',-1):dire(issues[0]>0?'victoires':'defaites',issues[0],suite);
  if(issues[0]<0&&p>=A.favori)return dire('contre',-1);
  if(issues[0]<0&&p<=1-A.favori&&r.score[1-i]-r.score[i]<=A.courte)return dire('courte',0);
  if(issues[0]>0&&cible-S.morale>=R().ecartMots)return dire('remonte',1);
  const moyenne=issues.reduce((a,b)=>a+b,0)/issues.length;
  return moyenne>=.4?dire('bon',1):moyenne<=-.4?dire('mauvais',-1):dire('partage',0);
 }
 let pose=false;
 function installHooks(){
  if(pose||typeof updateOppositionMorale!=='function')return true;pose=true;
  const ancien=updateOppositionMorale;
  updateOppositionMorale=function(r){
   if(!actif())return ancien.apply(this,arguments);
   for(const ci of r.pair)if(ci!==S.club)S.clubs[ci].morale=resultat(issue(r,ci),lire(ci));
  };
  return true;
 }
 return {freine,freiner,project(){return null;},validate(){return true;},execute(){throw Error('Aucune commande du moral du vestiaire.');},installHooks,resultat,lundi,cause,chances,valeur,vise:ci=>vise(ci,derniers([ci]).get(ci))};
}
module.exports={files,commands,factory,prelude};
