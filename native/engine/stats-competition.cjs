'use strict';
// Compétitions › Statistiques (choix de Léo du 07/12/2026 : les trois maquettes, « Joueurs », « Clubs », « Saison ») :
// projection en LECTURE SEULE (commande `competition_stats`), rien n'est écrit ni tiré au hasard.
// Sources, toutes déjà mesurées par le jeu :
//  - joueurs : totaux de la saison `S.matchNotes.joueurs[id].s` (match-notes.cjs), toutes compétitions confondues,
//    rencontres jouées avec le moteur complet seulement (championnat suivi de loin : aucun total) ; vieilles
//    carrières : 7 ou 11 totaux, les champs absents valent null (affichés « — », jamais inventés) ;
//  - clubs : rencontres de la phase régulière du championnat dans `S.history` (score, essais, feuille `stats`) ;
//    possession et territoire ramenés à la part du club a/(a+b) (l'unité diffère selon le moteur) ; buts de pénalité
//    sans les drops ; transformations sans l'essai de pénalité (même règle que la fiche de rencontre) ;
//  - trajectoire : rang du club après chaque journée, recalculé par le classement officiel du championnat
//    (CDWorldCareer.rows : points, bonus, départages réels) sur les résultats des journées 1 à k.
// Non conservés par le jeu (donc absents) : cartons par joueur, passes décisives, plaquages réussis par club.

// Totaux de match-notes.cjs, dans l'ordre de S.matchNotes.joueurs[id].s.
const TOTAUX=Object.freeze(['matchs','notes','minutes','essais','plaquages','metres','hommeDuMatch','passes','franchissements','plaquagesManques','points','recuperations','buts','butsTentes']);

// Calcul pur (aussi lancé tel quel par la suite de tests sur un état de synthèse) : `s` = état S de la carrière,
// `W` = CDWorldCareer (ou null), `payload` = {league}. Ne modifie rien.
function collecte(s,W,payload){
 const TOTAUX=['matchs','notes','minutes','essais','plaquages','metres','hommeDuMatch','passes','franchissements','plaquagesManques','points','recuperations','buts','butsTentes'];
 const id=String(payload&&payload.league||'');
 const vide={league:id,season:s?s.season:null,disponible:false,coupe:false,poules:null,journees:0,jouees:0,clubs:[],trajectoires:{},joueurs:[],notesSaison:false};
 if(!s||!s.worldMode)return vide;
 // Championnat (phase régulière) ou coupe d'Europe (clubs des poules ; journées = journées de poule, rang = rang dans la poule).
 const ligue=s.worldMode.leagues&&s.worldMode.leagues[id],coupe=!ligue&&s.worldMode.europe&&s.worldMode.europe[id]&&Array.isArray(s.worldMode.europe[id].pools)?s.worldMode.europe[id]:null;
 if(!ligue&&!coupe)return vide;
 const phaseJournees=ligue?'league':'pool';
 const membres=(ligue?ligue.members||[]:coupe.pools.flat()).filter(c=>Number.isSafeInteger(c));
 if(!membres.length)return vide;
 const dans=new Set(membres);
 const fini=x=>typeof x==='number'&&Number.isFinite(x);
 const positif=x=>fini(x)&&x>=0;
 // Journées du championnat (calendrier) et résultats joués de sa phase régulière, saison en cours.
 const journee=r=>fini(r.competitionRound)?r.competitionRound:fini(r.round)?r.round:null;
 const fixtures=(s.worldMode.fixtures||[]).filter(f=>f&&f.competitionId===id&&f.phase===phaseJournees);
 const tours=new Set(fixtures.map(journee).filter(x=>x!==null));
 const resultats=(s.history||[]).filter(r=>r&&r.season===s.season&&r.competitionId===id&&(ligue?r.phase==='league':true)&&Array.isArray(r.pair)&&r.pair.length===2&&Array.isArray(r.score)&&r.score.length===2&&dans.has(r.pair[0])&&dans.has(r.pair[1]));
 const deJournee=resultats.filter(r=>r.phase===phaseJournees);
 for(const r of deJournee){const k=journee(r);if(k!==null)tours.add(k);}
 const ordre=[...tours].sort((a,b)=>a-b);
 const joues=[...new Set(deJournee.map(journee).filter(x=>x!==null))].sort((a,b)=>a-b);
 // Clubs : sommes brutes ; « feuilles » = rencontres dont la feuille de statistiques est connue.
 const clubs=new Map(membres.map(c=>[c,{id:c,matchs:0,pour:0,contre:0,essais:0,essaisContre:0,matchsEssais:0,feuilles:0,
  possession:0,possessionN:0,territoire:0,territoireN:0,melees:0,meleesGagnees:0,touches:0,touchesGagnees:0,
  penalites:0,penalitesN:0,jaunes:0,jaunesN:0,rouges:0,rougesN:0,transformations:0,transformationsTentees:0,transformationsN:0,
  butsPenalite:0,butsPenaliteTentes:0,butsN:0,drops:0,victoires:0,nuls:0,defaites:0}]));
 const part=(a,b)=>positif(a)&&positif(b)&&a+b>0?[a/(a+b),b/(a+b)]:null;
 for(const r of resultats){
  const st=Array.isArray(r.stats)&&r.stats.length===2&&r.stats[0]&&r.stats[1]&&typeof r.stats[0]==='object'&&typeof r.stats[1]==='object'?r.stats:null;
  const possession=st?part(st[0].possession,st[1].possession):null,territoire=st?part(st[0].territory,st[1].territory):null;
  for(let side=0;side<2;side++){
   const c=clubs.get(r.pair[side]),pour=Number(r.score[side])||0,contre=Number(r.score[1-side])||0;
   c.matchs++;c.pour+=pour;c.contre+=contre;
   if(pour>contre)c.victoires++;else if(pour<contre)c.defaites++;else c.nuls++;
   if(Array.isArray(r.tries)&&r.tries.length===2&&positif(r.tries[side])&&positif(r.tries[1-side])){c.matchsEssais++;c.essais+=r.tries[side];c.essaisContre+=r.tries[1-side];}
   if(!st)continue;
   const x=st[side];c.feuilles++;
   if(possession){c.possession+=possession[side];c.possessionN++;}
   if(territoire){c.territoire+=territoire[side];c.territoireN++;}
   if(positif(x.scrums)&&positif(x.scrumsWon)&&x.scrumsWon<=x.scrums){c.melees+=x.scrums;c.meleesGagnees+=x.scrumsWon;}
   if(positif(x.lineouts)&&positif(x.lineoutsWon)&&x.lineoutsWon<=x.lineouts){c.touches+=x.lineouts;c.touchesGagnees+=x.lineoutsWon;}
   if(positif(x.penalties)){c.penalites+=x.penalties;c.penalitesN++;}
   if(positif(x.yellows)){c.jaunes+=x.yellows;c.jaunesN++;}
   if(positif(x.reds)){c.rouges+=x.reds;c.rougesN++;}
   if(positif(x.conversions)&&positif(x.conversionAttempts)){const pt=positif(x.penaltyTries)?x.penaltyTries:0;c.transformations+=Math.max(0,x.conversions-pt);c.transformationsTentees+=Math.max(0,x.conversionAttempts-pt);c.transformationsN++;}
   if(positif(x.goals)&&positif(x.goalAttempts)){const d=positif(x.drops)?x.drops:0,da=positif(x.dropAttempts)?x.dropAttempts:0;c.butsPenalite+=Math.max(0,x.goals-d);c.butsPenaliteTentes+=Math.max(0,x.goalAttempts-da);c.drops+=d;c.butsN++;}
  }
 }
 // Trajectoire : classement officiel après chaque journée jouée (résultats des journées suivantes retirés).
 const trajectoires=Object.fromEntries(membres.map(c=>[c,[]]));
 if(W&&typeof (ligue?W.rows:W.cupTables)==='function'){
  for(const k of joues){
   const retires=new Set(deJournee.filter(r=>journee(r)>k));
   const vue=Object.create(s);vue.history=(s.history||[]).filter(r=>!retires.has(r)&&!(r&&r.season===s.season&&r.competitionId===id&&r.phase!==phaseJournees));
   let tables=null;
   try{tables=ligue?[W.rows(vue,id,s.season,{localizedForm:false})]:typeof W.cupTables==='function'?W.cupTables(vue,id):null;}catch(e){tables=null;}
   if(!Array.isArray(tables))continue;
   for(const table of tables){if(!Array.isArray(table))continue;table.forEach((row,i)=>{const c=row&&row.clubId;if(trajectoires[c])trajectoires[c].push(fini(row.rank)?row.rank:i+1);});}
  }
 }
 // Joueurs des clubs du championnat : totaux de la saison en cours (toutes compétitions).
 const st=s.matchNotes,courant=!!st&&st.saison===s.season&&st.joueurs&&typeof st.joueurs==='object';
 const joueurs=[];
 if(courant){
  for(const c of membres){
   const club=s.clubs&&s.clubs[c];if(!club||!Array.isArray(club.players))continue;
   for(const p of club.players){
    const j=st.joueurs[p.id];if(!j||!Array.isArray(j.s)||!(j.s[0]>0))continue;
    const natif=/^p\d+-(\d+)-\d+$/.exec(String(p.id));let h=2166136261;for(const ch of String(p.id)){h^=ch.charCodeAt(0);h=Math.imul(h,16777619);}
    const o={id:String(p.id),name:p.name,pos:p.pos||'',age:p.age,club:c,portraitIndex:natif?Number(natif[1])%32:(h>>>0)%32,
     forme:Array.isArray(j.f)?j.f.map(x=>x/10):[]};
    for(const k of ['appearanceBankVersion','appearanceId','appearanceAge','appearanceBuild','sourcePlayerId','portraitPath'])if(p[k]!==undefined&&p[k]!==null)o[k]=p[k];
    TOTAUX.forEach((cle,i)=>{o[cle]=i<j.s.length&&fini(j.s[i])?j.s[i]:null;});
    joueurs.push(o);
   }
  }
 }
 return {league:id,season:s.season,disponible:true,coupe:!!coupe,poules:coupe?coupe.pools.map(p=>p.filter(c=>Number.isSafeInteger(c))):null,journees:ordre.length,jouees:joues.length,
  clubs:[...clubs.values()],trajectoires,joueurs,notesSaison:courant};
}

// Calcul dans la machine du moteur : `nativePayload` = {league}.
const VM_SOURCE='JSON.stringify(('+collecte.toString()+')(typeof S==="undefined"?null:S,typeof CDWorldCareer!=="undefined"?CDWorldCareer:null,nativePayload))';

function valider(payload){
 if(!payload||typeof payload!=='object'||Array.isArray(payload)||Object.keys(payload).some(k=>k!=='league')||typeof payload.league!=='string'||!/^[a-z0-9-]{1,40}$/.test(payload.league))
  throw Error('Paramètres des statistiques de compétition invalides : indique seulement le championnat (league).');
 return {league:payload.league};
}

module.exports={TOTAUX,collecte,VM_SOURCE,valider};
