'use strict';
// Jauges réglementaires du club du manager sur trois saisons (N, N+1, N+2) : plafond salarial de la ligue et quota de
// joueurs formés ou qualifiés localement (jiff.cjs : JIFF en France, EQP en Premiership). Lecture seule, sans tirage :
// ni l'état ni le hasard de la carrière ne bougent. Servi dans `clubLife.jauges` ; absent si le club n'a aucune des deux
// règles.
//  - wageBill / cap : euros PAR AN. Un salaire hebdomadaire (squad[].salary, market[].salary) compte × weeksPerYear.
//  - saison N : l'effectif du moment et le plafond du contrôle (chiffresMasse, budgetPlafondAnnuel) ; la jauge bouge
//    dès la signature, la vente ou la libération.
//  - avant la première clôture de semaine, statuts JIFF calculés sans être écrits (CDJiff.preview).
//  - saisons suivantes : contrats qui courent encore (contractEnd ≥ saison), retraites connues, départs et arrivées
//    déjà conclus (calJoueMouvements), prêts rendus, salaires promis par le directeur sportif.
//  - ajouter une signature : recrue immédiate de d saisons → décalages 0 à d−1 ; pré-contrat ou achat à la bascule de
//    d saisons → décalages 1 à d.
const files=Object.freeze([]),commands=Object.freeze([]);
function factory(){
 const SEASONS=3,WEEKS=52;
 const state=()=>typeof S==='undefined'?null:S;
 // Plafond salarial : seulement avec le budget de saison et dans un championnat qui en a un.
 const capLeague=()=>typeof budgetActif==='function'&&budgetActif()&&nativeClubBudget.PLAFOND_SALARIAL[budgetLigue(S.club)]?budgetLigue(S.club):null;
 // Arrivées et départs conclus, appliqués au changement de saison. end : dernière saison du contrat de l'arrivant.
 function movements(s){
  const out=new Set(),arrivals=[];
  for(const m of typeof calJoueMouvements==='function'?calJoueMouvements():[]){
   if(m.de===s.club)out.add(m.playerId);
   if(m.vers!==s.club)continue;
   const player=s.clubs[m.de]?.players.find(p=>p.id===m.playerId);if(!player)continue;
   const pre=s.calendrierMutations?.preContrats?.find(x=>x.playerId===m.playerId&&x.etat==='signe'&&x.saison===s.season&&(x.sens==='arrivee'?x.clubId:x.autreId)===s.club);
   const buy=pre?null:s.venteJoueurs?.accords?.find(a=>a.sens==='achat'&&a.playerId===m.playerId&&a.clubId===s.club);
   const end=pre?s.season+pre.annees:Number.isInteger(buy?.fin)?buy.fin:player.contractEnd;
   const wage=typeof CONTRACT_MAX_WEEKLY_WAGE==='number'?Math.min(m.salaire,CONTRACT_MAX_WEEKLY_WAGE):m.salaire;
   arrivals.push({player,wage,end});
  }
  return {out,arrivals};
 }
 // Effectif engagé pour la saison N + offset (offset ≥ 1) : [{player, wage, age}].
 function committed(s,offset,moves){
  const season=s.season+offset,aged=offset-Number(s.development?.rolledSeason===s.season);
  const loans=typeof dsContratsPrets==='function'?dsContratsPrets():{partants:new Set(),revenants:[]};
  const rows=[];
  const keep=(player,wage,end)=>{
   const age=player.age+aged;
   if(Number.isFinite(end)&&end>=season&&age<(player.dev?.retireAge??40))rows.push({player,wage,age});
  };
  for(const p of s.clubs[s.club].players.concat(loans.revenants)){
   if(moves.out.has(p.id)||loans.partants.has(p.id)||p.espoirLoan)continue;
   keep(p,typeof dsContratsSalaireSuivant==='function'?dsContratsSalaireSuivant(p):p.salary||0,p.contractEnd);
  }
  // Un joueur engagé ne prend pas sa retraite avant la fin de son nouveau contrat (calProlongerCarriere).
  for(const a of moves.arrivals)keep(a.player,a.wage,a.end);
  return rows;
 }
 // Ligue de la saison suivante quand les montées et descentes sont connues.
 function nextLeague(s,league){
  const leagues=typeof dsContratsLiguesJuillet==='function'&&s.worldMode?dsContratsLiguesJuillet():null;
  return leagues?leagues[s.club]:league;
 }
 function quotaView(s){
  const j=CDJiff.project(s),total=(s.jiff.counts[s.club]||[0,0])[1];
  return {kind:j.kind,label:j.label,target:j.target,sheets:j.sheets,total,average:j.average,sheet:j.currentSheet,doublon:j.doublon,
   effective:j.effective,averageAfter:Math.round((total+j.effective)/(j.sheets+1)*100)/100,remaining:j.remaining,
   nextIsLeague:!!CDJiff.standing(s,s.club)?.nextIsLeague};
 }
 // Formés localement parmi les joueurs d'autres clubs que l'on peut engager (achat en cours, fin de contrat ouverte au
 // pré-contrat) : {id: bool}. Même règle que leur compte une fois au club (aucun statut n'est créé à la signature).
 function targets(s,rule){
  const out={},day=typeof calJour==='function'?calJour():null;
  // Fins de contrat : seulement une fois la période des pré-contrats ouverte (2 000 joueurs, inutiles avant).
  if(day&&day>=calPreDates({contractEnd:s.season}).debut)for(const c of s.clubs)if(c.id!==s.club)for(const p of c.players)if(p.contractEnd===s.season)out[p.id]=rule.yes(p);
  for(const a of Object.values(s.affairesTransferts?.affaires||{})){
   if(a.sens!=='achat'||a.statut!=='a_traiter')continue;
   const p=(s.clubs[a.clubId]?.players||s.economy?.freeAgents||[]).find(x=>x.id===a.playerId);
   if(p)out[p.id]=rule.yes(p);
  }
  return out;
 }
 // Avant l'initialisation, l'effectif, le marché libre et le centre n'ont pas encore leur pastille : leur statut ici.
 function ownStatuses(s,rule){
  const players=[...s.clubs[s.club].players,...(s.market||[]),...(rule.kind==='jiff'?s.development?.academy||[]:[])];
  return Object.fromEntries(players.map(p=>[p.id,rule.yes(p)]));
 }
 function gauges(s){
  if(!s||!s.clubs?.[s.club])return undefined;
  const league=capLeague(),jiff=typeof CDJiff!=='undefined'&&CDJiff?CDJiff:null,view=jiff?jiff.preview(s):s,rule=jiff?jiff.qualifierFor(view,s.club):null;
  if(!league&&!rule)return undefined;
  const own=s.clubs[s.club],moves=movements(s),later=league?nextLeague(s,league):null;
  const seasons=[];
  for(let offset=0;offset<SEASONS;offset++){
   const rows=offset?committed(s,offset,moves):own.players.map(player=>({player,wage:player.salary,age:player.age}));
   const row={season:s.season+offset,offset,players:rows.length};
   if(league){
    let bill,cap;
    if(offset){
     bill=Math.round(rows.reduce((n,r)=>n+r.wage,0)*WEEKS);
     const base=nativeClubBudget.PLAFOND_SALARIAL[later];
     cap=base?base+nativeClubBudget.creditAcademie(later,rows.map(r=>({id:r.player.id,age:r.age,salary:r.wage})),s.club):null;
    }else{
     // Joker médical hors plafond : payé, mais jamais compté contre le plafond.
     bill=chiffresMasse().annuelle-(typeof jokerMedicalHorsPlafondHebdo==='function'?jokerMedicalHorsPlafondHebdo(s.club)*WEEKS:0);
     cap=budgetPlafondAnnuel(own);
    }
    Object.assign(row,{wageBill:bill,cap,margin:cap===null?null:cap-bill});
   }
   if(rule){
    const qualified=rows.filter(r=>rule.yes(r.player)).length;
    Object.assign(row,{qualified,nonQualified:rows.length-qualified});
   }
   seasons.push(row);
  }
  return {version:1,season:s.season,weeksPerYear:WEEKS,seasons,...(rule?{quota:quotaView(view),locaux:{...(view!==s?ownStatuses(s,rule):{}),...targets(s,rule)}}:{})};
 }
 function project(){return gauges(state())??undefined;}
 function validate(){return true;}
 function execute(){throw Error('Jauges réglementaires : aucune commande.');}
 function installHooks(){return true;}
 return {project,validate,execute,installHooks};
}
module.exports={files,commands,factory};
