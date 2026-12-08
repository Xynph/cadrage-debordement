'use strict';
// Fiche d'arbitre du courrier « Désignation arbitrale » (maquette A choisie le 07/12/2026), servie dans
// `clubLife.arbitreFiche` : { <id du courrier> : fiche }. Lecture seule, sans tirage et sans rien écrire dans la
// partie. L'arbitre est celui du direct (dist/match-pilotage.js `arbitreDuMatch(fixtureId, competitionId)`) ; la
// rencontre est celle du club le lendemain du courrier ; le bilan avec nous relit les rencontres archivées
// (`S.history`) que le même arbitre a dirigées, avec les cartons que nous y avons pris. `S.history` est vidé à
// chaque nouvelle saison : le bilan est celui de la saison en cours, et l'écran le dit.
const files=Object.freeze([]),commands=Object.freeze([]);
function factory(){
 const AXES=['rucks','melee','horsJeu','cartons'];
 const DERNIERS=4;
 const lendemain=d=>{const t=new Date(d+'T00:00:00Z');if(Number.isNaN(t.getTime()))return null;t.setUTCDate(t.getUTCDate()+1);return t.toISOString().slice(0,10);};
 // Moyenne du vivier d'arbitres de la compétition, par axe : le repère « moyenne » des jauges.
 function moyennes(competitionId){
  const pays=ARBITRES_VIVIERS[competitionId];
  const vivier=ARBITRES.filter(a=>pays?pays.includes(a.pays):a.pays!=='FR');
  const groupe=vivier.length?vivier:ARBITRES;
  return Object.fromEntries(AXES.map(k=>[k,Math.round(groupe.reduce((n,a)=>n+a[k],0)/groupe.length*100)/100]));
 }
 const nombre=x=>Math.max(0,Number(x)||0);
 // Journée affichée comme partout dans le jeu (`round` compte depuis 0) ; aucune hors de la saison régulière.
 const journee=(round,phase)=>Number.isInteger(round)&&['league','pool',''].includes(String(phase||''))?round+1:null;
 function ligne(r,club){
  const i=r.pair.indexOf(club),pour=nombre(r.score[i]),contre=nombre(r.score[1-i]),x=r.stats?.[i]||{};
  return {fixtureId:String(r.fixtureId),date:r.date||null,saison:r.season??null,journee:journee(r.competitionRound,r.phase),adversaire:r.pair[1-i],pour,contre,
   issue:pour>contre?'V':pour<contre?'D':'N',jaunes:nombre(x.yellows),rouges:nombre(x.reds)};
 }
 function fiche(s,mail,joues){
  const jour=lendemain(String(mail.date||''));if(!jour)return null;
  const du=r=>r&&r.date===jour&&r.competitionId!=null;
  const aVenir=(s.worldMode.fixtures||[]).find(f=>du(f)&&(f.homeId===s.club||f.awayId===s.club));
  const jouee=aVenir?null:joues.find(du);
  const match=aVenir?{id:aVenir.id,competitionId:aVenir.competitionId,journee:journee(aVenir.round,aVenir.phase),domicile:aVenir.homeId===s.club,adversaire:aVenir.homeId===s.club?aVenir.awayId:aVenir.homeId}
   :jouee?{id:jouee.fixtureId,competitionId:jouee.competitionId,journee:journee(jouee.competitionRound,jouee.phase),domicile:jouee.pair[0]===s.club,adversaire:jouee.pair[0]===s.club?jouee.pair[1]:jouee.pair[0]}:null;
  if(!match)return null;
  const a=arbitreDuMatch(match.id,match.competitionId);if(!a)return null;
  // Seulement ce qu'on savait au moment de la désignation : les rencontres d'avant ce match.
  const avec=joues.filter(r=>r.date<jour&&arbitreDuMatch(r.fixtureId,r.competitionId)?.id===a.id).map(r=>ligne(r,s.club));
  // Rang parmi les arbitres du même genre : l'écran en tire un visage par arbitre.
  const genre=ARBITRES.filter(x=>!!x.f===!!a.f);
  return {arbitre:{id:a.id,nom:a.nom,pays:a.pays,femme:!!a.f,rang:genre.findIndex(x=>x.id===a.id),collegues:genre.length,...Object.fromEntries(AXES.map(k=>[k,a[k]]))},moyennes:moyennes(match.competitionId),
   match:{fixtureId:String(match.id),date:jour,journee:match.journee,domicile:match.domicile,adversaire:match.adversaire},
   bilan:{matchs:avec.length,gagnes:avec.filter(r=>r.issue==='V').length,nuls:avec.filter(r=>r.issue==='N').length,perdus:avec.filter(r=>r.issue==='D').length,
    jaunes:avec.reduce((n,r)=>n+r.jaunes,0),rouges:avec.reduce((n,r)=>n+r.rouges,0)},
   derniers:avec.slice(-DERNIERS).reverse()};
 }
 function project(){
  const s=typeof S==='undefined'?null:S;
  if(!s||!s.worldMode||typeof arbitreDuMatch!=='function'||typeof ARBITRES==='undefined')return {};
  const courriers=(s.clubMail?.mails||[]).filter(m=>m.type==='arbitre').slice(-6);
  if(!courriers.length)return {};
  const joues=(s.history||[]).filter(r=>r&&(r.season==null||r.season===s.season)&&r.fixtureId!=null&&r.competitionId!=null&&r.date&&Array.isArray(r.pair)&&r.pair.includes(s.club)&&Array.isArray(r.score))
   .slice().sort((x,y)=>String(x.date).localeCompare(String(y.date))||String(x.fixtureId).localeCompare(String(y.fixtureId)));
  const sortie={};
  for(const mail of courriers){const f=fiche(s,mail,joues);if(f)sortie[mail.id]=f;}
  return sortie;
 }
 function validate(){return true;}
 function execute(){throw Error('Fiche d\'arbitre : aucune commande.');}
 function installHooks(){return true;}
 return {project,validate,execute,installHooks};
}
module.exports={files,commands,factory};
