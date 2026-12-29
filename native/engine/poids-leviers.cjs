'use strict';
// Poids des leviers d'argent (audit du 28/12/2026) : prix du billet, partenaire à la performance et projets du club pèsent
// chacun jusqu'à ±10 % des recettes annuelles du club ; sans choix du manager, rien ne change. Réglages : poids-leviers.json.
//  - billet : chaque saison a son prix juste, autour du prix d'usage du club. S'en approcher remplit les loges, s'en éloigner
//    les vide. Le conseil du staff vise ce prix, avec son erreur habituelle ;
//  - partenaire à la performance : prime ou malus selon les résultats, face à ceux qu'attend le président ;
//  - projet : économies s'il répond à un besoin de l'effectif (jeunes : vidéo, blessés : médical, groupe large : logistique),
//    surcoût sinon, la saison où il est lancé.
// Carrières créées avec la règle seulement (S.poidsLeviers posé à la création, marque de journal `poidsLeviers`).
// État : S.poidsLeviers = {version:1, sel, partenaire:null|{saison, clubId, joues, points, attendu, verse}}.
const REGLAGES = require('./poids-leviers.json');
const borne = (x, a, b) => Math.max(a, Math.min(b, x));

// Prix juste / prix d'usage du club pour une saison ; tirage et sens : 0 à 1.
function rapportJuste(tirage, sens, R = REGLAGES.billets) {
  return Math.exp((sens < 0.5 ? -1 : 1) * (R.decalage[0] + (R.decalage[1] - R.decalage[0]) * tirage));
}
// Note d'un prix (-1 à 1) : 1 au prix juste, 0 au prix d'usage, -1 loin. rapport : prix / prix d'usage.
function noteBillet(rapport, juste, R = REGLAGES.billets) {
  if (!(rapport > 0) || !(juste > 0)) return 0;
  const depart = Math.abs(Math.log(juste)), ecart = depart - Math.abs(Math.log(rapport / juste));
  return borne(ecart / (ecart > 0 ? depart : R.perte), -1, 1);
}
// Cumul dû au partenaire à la performance (part des recettes annuelles) ; points : victoires + nuls / 2 ; total : matchs de la saison.
function cumulPartenaire({ joues, points, attendu, total }, R = REGLAGES.partenaire) {
  return total > 0 ? R.effet * borne((points - attendu * joues) / (R.ecart * total), -1, 1) : 0;
}
const noteProjet = (cle, valeur, R = REGLAGES.projets) => Number.isFinite(valeur) ? borne((valeur - R[cle].milieu) / R[cle].ecart, -1, 1) : 0;
const arrondir = x => Math.round(x / REGLAGES.arrondi) * REGLAGES.arrondi;

// Code exécuté dans le moteur (après budget-salaires.cjs).
const BRANCHEMENT = `
const poidsLeviersActif=()=>!!S&&S.poidsLeviers?.version===1&&budgetActif()&&budgetMonde();
// Création d'une carrière (worker.cjs).
function poidsLeviersCreer(sel){if(budgetActif()&&budgetMonde())S.poidsLeviers={version:1,sel:String(sel),partenaire:null};}
function poidsLeviersJuste(c){
 const cle=S.poidsLeviers.sel+'|'+c.id+'|'+S.season,u=nativeLeagueEconomy.unite;
 return nativePoidsLeviers.rapportJuste(u('billet-juste|'+cle),u('billet-sens|'+cle));
}
// Le conseil du staff (et la billetterie qui lui est confiée) vise le prix juste de la saison.
const budgetPrixOptimauxSansPoids=budgetPrixOptimaux;
budgetPrixOptimaux=function(c){
 const o=budgetPrixOptimauxSansPoids(c);
 return poidsLeviersActif()&&c.id===S.club?{...o,base:Math.max(1,Math.round(budgetPrixReference(c).base*poidsLeviersJuste(c)))}:o;
};
const poidsLeviersBilan=c=>({joues:c.played||0,points:(c.won||0)+(c.drawn||0)/2});
const careerSponsorPickSansPoids=careerSponsorPick;
careerSponsorPick=function(key){
 const ok=careerSponsorPickSansPoids(key);
 if(ok&&key==='performance'&&poidsLeviersActif()){
  const o=(S.nativeBoardCalendar?.season===S.season?S.nativeBoardCalendar.objectives||[]:[]).find(x=>x.type==='rank'&&/^(pres|defi):/.test(String(x.id))),n=budgetRepere().classement[S.club]?.taille||2;
  const p=o?(o.target-1)/(n-1):.5,A=nativeJaugeConseilReglages.resultats.attendus;
  S.poidsLeviers.partenaire={saison:S.season,clubId:S.club,...poidsLeviersBilan(club()),attendu:(A.find(a=>p<=a.jusqua)??A.at(-1)).taux,verse:0};
 }
 return ok;
};
function poidsLeviersProjet(kind){
 const j=club().players,n=j.length||1;
 return nativePoidsLeviers.noteProjet(kind,kind==='video'?j.reduce((s,p)=>s+p.age,0)/n:kind==='medical'?j.filter(p=>p.injury>0).length/n:j.length);
}
// Écritures de la semaine : après celles du budget, hors du train de vie (une bonne décision reste en caisse).
function poidsLeviersSemaine(){
 if(!poidsLeviersActif())return;
 const R=nativePoidsLeviers.REGLAGES,c=club(),annuel=nativeClubBudget.recettes(budgetForces()).get(c.id),semaines=Math.max(1,wageForecastWeeks());
 if(!(annuel>0))return;
 const ecrire=(titre,montant)=>{const m=nativePoidsLeviers.arrondir(montant);if(m)ledgerEntry(label()+' · '+titre,m);return m;};
 if(budgetReceptions(c.id)){
  const ref=budgetPrixReference(c).base,prix=budgetPrixSaison(c).base;
  if(prix!==ref)ecrire('Loges et hospitalités',annuel*R.billets.effet*nativePoidsLeviers.noteBillet(prix/ref,poidsLeviersJuste(c))/semaines);
 }
 const p=S.poidsLeviers.partenaire;
 if(p&&p.saison===S.season&&p.clubId===c.id){
  const b=poidsLeviersBilan(c),total=(S.worldMode?.fixtures||[]).filter(f=>f.phase==='league'&&(f.homeId===c.id||f.awayId===c.id)).length;
  const du=annuel*nativePoidsLeviers.cumulPartenaire({joues:b.joues-p.joues,points:b.points-p.points,attendu:p.attendu,total});
  p.verse+=ecrire(du>=p.verse?'Prime de résultats du partenaire':'Malus de résultats du partenaire',du-p.verse);
 }
 const projets=(S.v105to110?.projects||[]).filter(x=>x.started===S.season).map(x=>[x.kind,poidsLeviersProjet(x.kind)*R.projets.effet]);
 const somme=projets.reduce((s,x)=>s+x[1],0),frein=Math.abs(somme)>R.projets.plafond?R.projets.plafond/Math.abs(somme):1;
 const noms={video:'Analyse vidéo',medical:'Organisation médicale',logistique:'Logistique'};
 for(const [kind,part] of projets)ecrire(noms[kind]+(part>=0?' · économies':' · surcoût'),annuel*part*frein/semaines);
}
const careerSponsorWeekSansPoids=careerSponsorWeek;
careerSponsorWeek=function(won){const r=careerSponsorWeekSansPoids(won);poidsLeviersSemaine();return r;};
`;

module.exports = Object.freeze({ REGLAGES, rapportJuste, noteBillet, cumulPartenaire, noteProjet, arrondir, BRANCHEMENT });
