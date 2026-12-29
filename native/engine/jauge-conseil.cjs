'use strict';
// Une seule confiance du conseil (lot B de l'équilibre de carrière, 22/12/2026) : S.trust, celle que le jeu affiche. Règles dans
// jauge-conseil.json.
//  - résultats du bilan (dist/career-integration.js, careerBoardWeekReview) : taux de victoires comparé à celui qu'on attend à la
//    place visée par le président, puis, dès que le tableau parle, moyenne avec le classement réel face à cette place ;
//  - objectif du président (tenu : +10, dist/board-calendar.js ; raté : −8, ou −16 à partir de trois places de retard) et défis du
//    conseil (+2 / −2, defis-conseil.cjs) : appliqués tout de suite à S.trust et gardés dans un acquis que chaque bilan ajoute à sa
//    note, sinon le bilan suivant les effacerait ;
//  - champion de son championnat : objectif de classement tenu, même sans la première place de la saison régulière.
// Les jalons que le manager se fixe lui-même ne comptent pas (il lui suffirait de viser zéro).
// nativeBoardCalendar.trust (0-100, repart de 60 chaque saison, −16 quel que soit le retard) reste dans la sauvegarde avec son format ; aucune règle ne la lit.
// Sauvegarde : S.jaugeConseil={version:1,club,saison,acquis}, écrit au premier défi ou objectif jugé. Absent : acquis nul.
// Ligne de journal sans marque « jaugeConseil » : bilan d'avant, défis et objectif sans effet sur S.trust.
const files=Object.freeze([]),commands=Object.freeze([]);
const prelude='const nativeJaugeConseilReglages='+JSON.stringify(require('./jauge-conseil.json'))+';';
function factory(){
 const VERSION=1;
 const R=()=>nativeJaugeConseilReglages;
 const borne=(x,a,b)=>Math.max(a,Math.min(b,x));
 const actif=()=>typeof S!=='undefined'&&!!S&&!globalThis.nativeAncienJaugeConseil;
 const duConseil=o=>/^(pres|defi):/.test(String(o?.id??''));
 // Place visée : objectif du président, ou défi de départ qui en tient lieu.
 const objectif=s=>s.nativeBoardCalendar?.season===s.season?(s.nativeBoardCalendar.objectives||[]).find(o=>o.type==='rank'&&duConseil(o))??null:null;
 function classement(s){
  if(typeof CDWorldCareer==='undefined'||!CDWorldCareer.active(s))return null;
  const table=CDWorldCareer.rows(s,CDWorldCareer.leagueId(s)),rang=table.findIndex(r=>r.clubId===s.club)+1;
  return rang>0&&table.length>1?{rang,taille:table.length}:null;
 }
 const attendu=(cible,taille)=>{const p=(cible-1)/(taille-1),A=R().resultats.attendus;return (A.find(a=>p<=a.jusqua)??A.at(-1)).taux;};
 // Note des résultats (0-100) : `taux` de victoires et rang après `joues` matchs, face à la place visée.
 function note({taux,joues,cible,rang,taille}){
  const r=R().resultats,victoires=borne(50+r.parVictoire*(taux-attendu(cible,taille)),0,100);
  if(joues<r.journeesClassement)return Math.round(victoires);
  return Math.round((victoires+borne(r.placeTenue+r.parPlace*(cible-rang),0,100))/2);
 }
 // Lecture du bilan : null sans la marque ; resultats null sans place visée (règle générale du taux de victoires).
 function bilan({joues,gagnes,nuls}){
  if(!actif())return null;
  const o=objectif(S),c=o?classement(S):null;
  return {resultats:c?retrait(note({taux:(gagnes+nuls/2)/joues,joues,cible:o.target,...c}),joues,o.target,c):null,acquis:acquis(S)};
 }
 // Points retirés cette saison (quota de formation, marque quotaStaff) : les victoires ne les rachètent pas. La note ne dépasse
 // pas celle du classement réel, retrait compris, moins `parPoint` par point retiré.
 function retrait(valeur,joues,cible,{rang,taille}){
  if(globalThis.nativeAncienQuotaStaff||typeof CDJiff==='undefined'||!CDJiff)return valeur;
  const points=CDJiff.deduction(S,S.club),r=R().resultats;
  if(!points||joues<r.journeesClassement)return valeur;
  return Math.round(borne(Math.min(valeur,r.placeTenue+r.parPlace*(cible-rang))-R().retrait.parPoint*points,0,100));
 }
 function acquis(s){
  const e=s.jaugeConseil;if(!e||e.club!==s.club||e.saison>s.season)return 0;
  let v=e.acquis;for(let n=e.saison;n<s.season&&v;n++)v=Math.trunc(v*R().acquis.report);
  return v;
 }
 // Défi clos ou objectif jugé.
 function evenement(points){
  if(!actif()||!points)return false;
  const max=R().acquis.plafond;
  S.jaugeConseil={version:VERSION,club:S.club,saison:S.season,acquis:borne(acquis(S)+points,-max,max)};
  S.trust=borne((S.trust??50)+points,0,100);
  return true;
 }
 // Confiance au premier jour (décision de Léo du 28/12/2026) : « Solide » pour tous, plus haute pour un favori. La marque reste
 // dans la carrière : un poste pris ensuite s'ouvre aussi à ce niveau (dist/manager-mobility.js).
 function depart(){
  const d=R().depart,o=objectif(S),taille=CDWorldCareer.rows(S,CDWorldCareer.leagueId(S)).length;
  S.departSerein={version:VERSION};
  S.trust=o&&taille>1&&(o.target-1)/(taille-1)<=d.favoriJusqua?d.favori:d.autre;
 }
 // Même décision, côté argent : un club dont la saison prévue finirait sous son matelas (« Sous tension » à l'écran Finances)
 // reçoit à la création la trésorerie qui l'en sort. Compte du budget et prévision suivent : rien ne passe pour une recette.
 function caisseDepart(){
  const ctx=typeof budgetTransfertsContexte==='function'?budgetTransfertsContexte():null,b=S.clubBudget,compte=b?.clubs?.[S.club];
  if(!ctx||!compte||!b.prevision)return;
  const d=R().depart,f=nativeSystems.domain('clubStrategy').project().finance,fin=f.previsionSaison?f.previsionSaison.fin:f.baseForecast;
  if(!(fin<ctx.matelas))return;
  const apport=Math.ceil((ctx.matelas*d.matelasVise-fin)/d.arrondiCaisse)*d.arrondiCaisse;
  S.clubs[S.club].cash+=apport;compte.depart+=apport;b.prevision.tresorerie+=apport;b.prevision.tresoreriePrevue+=apport;
 }
 // Objectifs du conseil jugés par CDBoardCalendar.review, avec le rang qui a servi au verdict.
 function jalons(revue,rang){
  if(!actif())return false;
  const r=R().objectifRate;
  return evenement(revue.events.filter(duConseil).reduce((n,e)=>{
   const o=revue.state.objectives.find(x=>x.id===e.id);
   return n+(e.status!=='missed'||o.type!=='rank'?e.delta:rang-o.target>=r.placesNettement?r.pointsNettement:r.points);
  },0));
 }
 const champion=()=>actif()&&S.phase==='ended'&&typeof CDWorldCareer!=='undefined'&&CDWorldCareer.active(S)&&S.worldMode.leagues[CDWorldCareer.leagueId(S)]?.champion===S.club;
 function validate(s){
  const e=s?.jaugeConseil;if(e===undefined)return true;
  const int=(x,a,b)=>Number.isSafeInteger(x)&&x>=a&&x<=b;
  if(!e||typeof e!=='object'||Array.isArray(e)||Object.keys(e).length!==4||e.version!==VERSION||!int(e.club,0,s.clubs.length-1)||!int(e.saison,1,s.season)||!int(e.acquis,-100,100))throw Error('Confiance du conseil : acquis invalide.');
  return true;
 }
 return {project(){return null;},validate,execute(){throw Error('Aucune commande de la confiance du conseil.');},installHooks(){return true;},bilan,depart,caisseDepart,evenement,jalons,champion,note,acquis:()=>acquis(S)};
}
module.exports={files,commands,factory,prelude};
