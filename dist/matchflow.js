'use strict';
function flowRules(l){return restartRules(l)&&l.flowVersion===1}
function initializeMatchFlow(l,fixee=null){l.advantageModel=2;l.flowVersion=1;l.flow={period:1,firstEnd:null,fullEnd:null,atBreak:false,ballDead:false,advantage:null,resolvingAward:false};if(QUICK_TAP_RULES)l.quickTapVersion=1;if(SET_PIECE_FATIGUE_RULES)l.setPieceFatigueVersion=1;if(CHRONO_RULES){l.chronoVersion=1;l.chrono={prochaine:15,debut:0,arret:0,relance:null,actions:0,arrets:{}}}if(WEATHER_RULES){l.weatherVersion=1;l.meteo=fixee?{pluie:fixee.pluie,vent:fixee.vent,chaleur:fixee.chaleur,terrain:fixee.terrain,sens:fixee.sens}:tirerMeteo(l);if(WIND_DIRECTION_RULES)l.windVersion=1}if(END_PERIOD_RULES)l.endPeriodVersion=1}
function periodBoundary(l){return l.flow.period===1?40:l.flow.fullEnd}
function atHalftime(l){return flowRules(l)?l.flow.atBreak:l.minute===40&&l.paused&&!l.finished}
function matchMinute(l){if(!flowRules(l)||l.flow.period===1)return l.minute;return 40+l.minute-l.flow.firstEnd}
// Prévision sur l'horloge de jeu, recalée dès que le début de la période suivante est connu.
function matchReturnMinute(l,until){
 if(!flowRules(l))return until;
 const k=l.knockout;
 if(k?.period===2)return 90+until-k.firstEnd;
 if(k?.period===1)return 80+until-k.regulationEnd;
 return 40+until-(l.flow.firstEnd??40);
}
function matchClock(l){const p=flowRules(l)&&l.flow.period===2?horlogeProlongation(l,l.minute,l.knockout?.period||0):null;if(p)return p;const n=matchMinute(l),limit=flowRules(l)&&l.flow.period===1?40:80;return n>limit?`${limit}+${n-limit}′`:`${n}′`}
function endFlowPeriod(l){
 if(l.finished||l.flow.atBreak)return;
 l.flow.advantage=null;l.flow.ballDead=true;
 if(l.flow.period===1){l.flow.firstEnd=l.minute;l.flow.atBreak=true;l.halftime=true;l.paused=true;addEvent(l,'Mi-temps : le ballon est mort après la fin du temps réglementaire.','break')}
 else finishRugbyMatch(l);
}
function resumeFlowHalf(l){
 if(!flowRules(l)||!l.flow.atBreak)return;
 l.flow.period=2;l.flow.atBreak=false;l.flow.fullEnd=l.minute+40;l.flow.ballDead=false;
 if(chronoRules(l)){const c=l.chrono;c.relance=null;c.arret=0;c.prochaine=l.minute*60+60-dureeAction(l)}
 performKickRestart(l,'kickoff',1-l.firstKickoff,'second-half',l.firstKickoff);
}
function clearAdvantage(l,message='Avantage terminé : bénéfice réel obtenu.'){
 if(!l.flow.advantage)return;l.flow.advantage=null;addEvent(l,message,'advantage');
}
// Referee policy for this simulation, not a prescribed number of metres/phases in law.
function advantageReal(l,at=l.territory){
 const a=l.flow.advantage;if(!a)return false;
 const gain=(a.team===0?1:-1)*(at-a.at);
 // A clear territorial gain after sustained possession can be a real benefit; the thresholds are simulation parameters.
 if(l.advantageModel===2&&a.phases>=2&&l.possession===a.team&&gain>=(a.kind==='penalty'?18:8))return true;
 return gain>=(a.kind==='penalty'?25:12)||a.kind==='scrum'&&a.phases>=2&&l.possession===a.team&&gain>0;
}
// `motif` : début de la ligne de retour (coup de pied en touche de l'équipe qui a l'avantage : c'est son choix, pas « aucun avantage »).
function returnAdvantage(l,silent=false,motif='Aucun avantage obtenu'){
 const a=l.flow.advantage;if(!a)return false;
 l.flow.advantage=null;if(!silent)addEvent(l,`${motif} : retour à ${a.kind==='penalty'?'la pénalité':'la mêlée'} pour ${S.clubs[l.pair[a.team]].abbr}.`,'advantage',{team:a.team,to:{x:a.at,y:35}});
 ballPossession(l,a.team,a.at);l.flow.resolvingAward=true;
 try{if(a.kind==='penalty')executePenaltyChoice(l,a.team);else grantSetPiece(l,'scrum',a.team,a.at,a.cause==='forward-pass'?'forward-pass':'knock-on',a.offender,a.at)}finally{l.flow.resolvingAward=false}
 return true;
}
// `narrate` : récit de la faute, écrit juste avant l'avantage (ou son retour) et seulement si l'arbitre laisse jouer,
// pour que le joueur lise d'abord la faute puis l'avantage. Aucun tirage.
// `passe` : passe en avant (loi 11), même avantage qu'un en-avant, nommé comme tel ; la mêlée rendue garde sa cause.
function offerAdvantage(l,kind,team,offender,at,{force=false,unsafe=false,narrate=null,silent=false,passe=false}={}){
 if(!flowRules(l)||l.flow.resolvingAward)return false;
 const prior=l.flow.advantage;
 if(prior){
  if(narrate)narrate();
  if(team!==prior.team){returnAdvantage(l,silent);return true}
  if(kind==='penalty'){
   const further=(team===0?1:-1)*(at-prior.at)>0;
   if(prior.kind==='scrum'||further){prior.kind='penalty';prior.at=at;prior.offender=offender}
   addEvent(l,'Nouvelle faute : le bénéfice de la sanction la plus favorable est conservé.','advantage');
  }
  // En-avant de l'adversaire pendant son propre avantage (chandelle relâchée…) : la faute racontée est suivie de l'avantage,
  // comme au premier en-avant. Aucun tirage, l'avantage en cours ne change pas.
  if(kind==='scrum'&&narrate&&!silent)addEvent(l,`Avantage sur ${passe?'passe en avant':'en-avant'} pour ${S.clubs[l.pair[team]].abbr}${prior.kind==='penalty'?' : la pénalité reste à jouer':''}.`,'advantage');
  if(unsafe)returnAdvantage(l);else ballPossession(l,team,at);
  return true;
 }
 if(unsafe||!force&&Math.random()>.55)return false;
 l.flow.advantage={kind,team,offender,at,started:l.minute,phases:0,...(passe?{cause:'forward-pass'}:{})};
 if(narrate)narrate();
 ballPossession(l,team,at);addEvent(l,`Avantage ${kind==='penalty'?'sur pénalité':passe?'sur passe en avant':'sur en-avant'} pour ${S.clubs[l.pair[team]].abbr}.`,'advantage');return true;
}
function settleAdvantage(l){
 const a=l.flow.advantage;if(!a||l.finished||l.flow.atBreak)return;
 a.phases++;
 if(l.possession!==a.team)return returnAdvantage(l);
 if(advantageReal(l))return clearAdvantage(l);
 if(a.phases>=3)return returnAdvantage(l);
}
function flowBeforeRestart(l,kind,cause,at,by=null){
 if(!flowRules(l))return !l.finished;if(l.finished||l.flow.atBreak)return false;
 if(l.flow.advantage&&!l.flow.resolvingAward){
  const tape=kind==='lineout'&&by===l.flow.advantage.team&&['direct-touch','indirect-touch'].includes(cause);
  if(advantageReal(l,at))clearAdvantage(l);else{returnAdvantage(l,false,tape?'Coup de pied en touche pendant l’avantage':undefined);return false}
 }
 if(l.minute>=periodBoundary(l)&&!(l.flow.resolvingAward&&kind==='scrum'&&(cause==='knock-on'||cause==='forward-pass'))&&cause!=='penalty-touch'&&cause!=='penalty-scrum'&&!['start','second-half'].includes(cause)){endFlowPeriod(l);return false}
 l.flow.ballDead=false;return true;
}
function flowScored(l,side){
 if(!flowRules(l))return false;
 const a=l.flow.advantage;
 if(a&&a.team===side)clearAdvantage(l,'Essai ou points obtenus : avantage terminé.');
 if(l.minute>=periodBoundary(l)){endFlowPeriod(l);return true}return false;
}
function beforeTryUnderAdvantage(l,side){if(flowRules(l)&&l.flow.advantage&&l.flow.advantage.team!==side){returnAdvantage(l);return false}return true}
function advanceFlowPlay(l){
 annonceSirene(l);
 if(l.flow.advantage&&l.possession!==l.flow.advantage.team){returnAdvantage(l);return}
 const expired=l.minute>=periodBoundary(l),margin=l.score[l.possession]-l.score[1-l.possession];
 // A coach may legally kick the ball out to close a period; this is a tactical
 // decision, not an automatic referee whistle while the ball remains in play.
 if(expired&&!l.flow.advantage&&(l.minute>=periodBoundary(l)+4||l.flow.period===2&&margin>=0&&l.minute>periodBoundary(l))){addEvent(l,`${S.clubs[l.pair[l.possession]].abbr} envoie le ballon en touche pour terminer la période.`,'play',{kind:'touch',team:l.possession,cause:'period-end',to:{x:l.territory,y:0}});endFlowPeriod(l);return}
 advanceCausalPlay(l);settleAdvantage(l);
}
function finishRugbyMatch(l){
 if(l.franceContext){if(CDFranceKnockout.finish(l))return;}
 else if(S.phase!=='league'&&l.score[0]===l.score[1]){const prob=clamp(.5+(unit(l,0,'mental')-unit(l,1,'mental'))*.008,.25,.75),side=Math.random()<prob?0:1;l.score[side]+=3;l.stats[side].goals++;l.stats[side].goalAttempts++;addEvent(l,`Prolongation simplifiée : ${S.clubs[l.pair[side]].abbr} passe la pénalité décisive.`,'goal',{kind:'goal',team:side,to:{x:attackingGoal(side),y:35}})}
 l.finished=true;l.paused=false;addEvent(l,'Coup de sifflet final.','end');
}

function eventClock(l,event){if(!flowRules(l)||event.period===undefined)return `${event.min}′`;const p=event.period===2?horlogeProlongation(l,event.min,partieProlongation(l,event)):null;if(p)return p;const n=event.period===1?event.min:40+event.min-l.flow.firstEnd,limit=event.period===1?40:80;return n>limit?`${limit}+${n-limit}′`:`${n}′`}
// Horloge des prolongations (phase finale) : 80′ à 90′ puis 90′ à 100′, arrêts de jeu en « 90+2′ ». `partie` vaut 1 ou 2
// (période de prolongation), 0 hors prolongation. Affichage seul.
function horlogeProlongation(l,minute,partie){
 const k=l.knockout;if(!k||![1,2].includes(partie))return null;
 const debut=partie===1?k.regulationEnd:k.firstEnd;if(!Number.isFinite(debut))return null;
 const base=partie===1?80:90,n=base+minute-debut,limit=base+10;
 return n>limit?`${limit}+${n-limit}′`:`${n}′`;
}
// Période de prolongation d'un fait du journal : après la dernière annonce (« break ») de la minute de reprise.
function partieProlongation(l,event){
 const k=l.knockout;if(!k)return 0;
 const i=l.events.indexOf(event),debut=m=>{for(let j=l.events.length-1;j>=0;j--)if(l.events[j].type==='break'&&l.events[j].min===m)return j;return -1};
 const avant=(m,d)=>i>=0&&d>=0?i>=d:event.min>m;
 if(k.period===2&&Number.isFinite(k.firstEnd)&&avant(k.firstEnd,debut(k.firstEnd)))return 2;
 return avant(k.regulationEnd,debut(k.regulationEnd))?1:0;
}
// Fin de période (lois 5.7 et 8 de World Rugby ; docs/rugby-rules-reference.md, « Fin de période »). Pour les rencontres
// créées avec `endPeriodVersion: 1` (les matchs commencés avant gardent leurs règles) :
// - la sirène est annoncée une fois par période (mi-temps, fin du match, fin de chaque prolongation) quand le temps
//   réglementaire est atteint ballon vivant ; `l.sirene` garde la limite (minute moteur) déjà annoncée ;
// - une pénalité à jouer après la sirène est annoncée, et le choix « auto » est rendu sensé au score dans la période
//   qui décide du résultat : pas de tir au but si trois points ne changent rien (sauf pour aller chercher le bonus
//   défensif), les poteaux si trois points égalisent ou font gagner et que le tir est à portée (moins de 40 m).
//   Le choix du manager (« points », « touche », « main ») est respecté. Aucun tirage ajouté ; le tir ou la pénaltouche
//   imposé change seulement la suite des tirages de ces nouveaux matchs.
let END_PERIOD_RULES=1;
function finPeriodeRules(l){return flowRules(l)&&l.endPeriodVersion===1}
function finPeriodeMoment(l){
 if(l.flow.period===1)return 'mi-temps';
 if(l.knockout?.period===1)return 'prol1';
 if(l.knockout?.period===2)return 'prol2';
 return l.srpExtra!==undefined||l.japanExtra!==undefined?'periode':'fin';
}
function annonceSirene(l){
 if(!finPeriodeRules(l)||l.finished||l.flow.atBreak)return false;
 const b=periodBoundary(l);if(!Number.isFinite(b)||l.minute<b||l.sirene===b)return false;
 l.sirene=b;
 const moment={'mi-temps':'la mi-temps','fin':'la fin du match','prol1':'la fin de la première prolongation','prol2':'la fin de la prolongation','periode':'la fin de la période'}[finPeriodeMoment(l)];
 const abbr=S.clubs[l.pair[l.possession]].abbr;
 const textes=[
  `La sirène a retenti pour ${moment} : le ballon est toujours vivant, on joue jusqu’à la prochaine faute ou sortie.`,
  `Sirène pour ${moment}, mais le ballon n’est pas mort : ${abbr} a la balle, l’arbitre sifflera au prochain arrêt de jeu.`,
  `Le temps est écoulé pour ${moment}, le jeu continue : la période s’arrêtera à la prochaine faute ou sortie du ballon.`
 ];
 addEvent(l,textes[(l.minute+l.score[0]+l.score[1]+l.flow.period)%textes.length],'play');
 return true;
}
function penaliteApresSirene(l){return finPeriodeRules(l)&&!l.finished&&!l.flow.atBreak&&l.minute>=periodBoundary(l)}
function periodeDecisive(l){return ['fin','prol2','periode'].includes(finPeriodeMoment(l))}
function phaseFinale(l){const p=l.worldContext?.phase??l.franceContext?.phase??S.phase;return !!p&&!['league','pool','promotion'].includes(p)}
// Choix imposé après la sirène : 'poteaux', 'touche' ou null (choix habituel). Sans tirage.
function choixPenaliteSirene(l,side,distance){
 if(!penaliteApresSirene(l)||!periodeDecisive(l)||(l.penaltyPolicies?.[side]||'auto')!=='auto')return null;
 const diff=l.score[side]-l.score[1-side];
 if(diff<=-4){
  const bd=typeof nativeMatchBonus!=='undefined'?nativeMatchBonus.regleDuMatch(l)?.defensif?.ecart:null;
  return Number.isFinite(bd)&&-diff>bd&&-diff<=bd+3&&distance<45?'poteaux':'touche';
 }
 return diff<=0&&distance<40?'poteaux':null;
}
function annoncePenaliteSirene(l,side,choix){
 if(!penaliteApresSirene(l))return;
 const abbr=S.clubs[l.pair[side]].abbr,diff=l.score[side]-l.score[1-side],moment=finPeriodeMoment(l),decisive=periodeDecisive(l);
 const pause=moment==='mi-temps'?'avant la pause':'avant le changement de camp';
 let suite;
 if(choix==='melee')suite=`${abbr} choisit la mêlée, dernière action${decisive?'':' '+pause}`;
 else if(choix==='main')suite=`${abbr} la joue vite à la main, dernière action${decisive?'':' '+pause}`;
 else if(choix==='touche')suite=`${abbr} joue la pénaltouche, dernière action${!decisive?' '+pause:diff<0?' : il faut un essai':''}`;
 else{
  const bd=typeof nativeMatchBonus!=='undefined'?nativeMatchBonus.regleDuMatch(l)?.defensif?.ecart:null;
  const but=!decisive?pause:diff>=0?(diff===0?'pour la gagne':'pour assurer la victoire'):diff>-3?'pour la gagne':diff===-3?(moment==='fin'&&phaseFinale(l)?'pour égaliser et arracher la prolongation':'pour égaliser'):Number.isFinite(bd)&&-diff-3<=bd?'pour aller chercher le bonus défensif':'pour réduire l’écart';
  suite=`${abbr} tente les poteaux ${but}`;
 }
 addEvent(l,`Pénalité après la sirène : ${suite}.`,'play');
}

// Pénalité jouée vite à la main (loi 20 : l'équipe qui bénéficie de la pénalité peut la
// jouer d'un coup de pied au point de la faute, puis courir ou passer). Troisième choix à côté
// du tir au but et de la pénaltouche, pour les rencontres créées avec `quickTapVersion` (les
// matchs commencés avant gardent leurs règles). La décision ne consomme aucun tirage : sans
// pénalité jouée à la main, la suite des tirages est celle d'avant. Coefficients choisis pour
// le jeu (ordres de grandeur : minorité des pénalités, surtout près de la ligne quand on est
// mené), non mesurés.
// Temps réel des arrêts de jeu (docs/chrono-arrets-de-jeu-20261118.md). Avant : une action du moteur valait une minute
// de chrono quoi qu'il arrive ; un essai transformé ou une pénalité tentée au but ne coûtaient qu'une minute avant
// l'action suivante, si bien que prendre les points en fin de match ne mangeait pas de temps. Pour les rencontres créées
// avec `chronoVersion: 1` (les matchs commencés avant gardent leurs règles), le chrono compte en secondes : chaque
// action de jeu dure CHRONO.action secondes de match (45 s en Top 14, 43 s ailleurs : le délai de tir y est plus long) et les arrêts y ajoutent leur temps (tir au but dans le délai de
// la loi 8 — 60 s, 45 s en Top 14 depuis 2026-2027 —, mise en place du renvoi, coup de pied en touche et alignement de
// la pénaltouche). Le renvoi après des points (et le renvoi aux 22 après un tir manqué) est joué au début de l'action
// suivante, au bon moment du chrono : s'il tombe après la fin du temps réglementaire, la période s'arrête (loi 5).
// Une minute compte ainsi zéro, une ou deux actions ; la durée d'une action est calée pour garder en moyenne le même
// nombre d'actions par match qu'avant (les scores ne chutent pas). Aucun tirage ajouté. Réglages de jeu.
var CHRONO={
 action:{base:43,elite:45},        // secondes de match par action, calées par délai de tir : même nombre d'actions par match qu'avant
 buteur:{base:60,elite:45},        // délai pour buter, pénalité et transformation (loi 8 ; LNR, Top 14 2026-2027)
 essai:{avant:15,renvoi:25},       // essai accordé et buteur en place ; mise en place du renvoi au centre
 penalite:{avant:10,renvoi:25},    // annonce du tir et ballon posé ; renvoi (centre, 22) ou remise en jeu après le tir
 penaltouche:30                    // coup de pied en touche et alignement formé (loi 18 : 30 s)
};
let CHRONO_RULES=1;
function chronoRules(l){return flowRules(l)&&l.chronoVersion===1&&!!l.chrono}
function dureeAction(l){return l.worldContext?.competitionId==='elite'?CHRONO.action.elite:CHRONO.action.base}
function delaiButeur(l){return l.worldContext?.competitionId==='elite'?CHRONO.buteur.elite:CHRONO.buteur.base}
function chronoArret(l,quoi){
 if(!chronoRules(l))return 0;const b=delaiButeur(l);
 const s=quoi==='essai'?CHRONO.essai.avant+b+CHRONO.essai.renvoi:quoi==='penalite'?CHRONO.penalite.avant+b+CHRONO.penalite.renvoi:quoi==='penaltouche'?CHRONO.penaltouche:0;
 l.chrono.arret+=s;l.chrono.arrets[quoi]=(l.chrono.arrets[quoi]||0)+s;return s;
}
// Renvoi après des points ou un tir manqué : différé à l'action suivante quand le chrono compte les arrêts (temps
// réglementaire déjà écoulé : joué tout de suite, ce qui termine la période). Seulement pendant une action jouée par
// chronoMinute : un appel direct (outil, test, autre module) garde le renvoi immédiat d'avant.
function relancer(l,kind,team,cause,by){if(chronoRules(l)&&l.chrono.enCours&&l.minute<periodBoundary(l)){l.chrono.relance=[kind,team,cause,by];return true}return performKickRestart(l,kind,team,cause,by)}
// Une minute de chrono : les actions dont le départ tombe dans la minute (0, 1 ou 2), chacune précédée du renvoi en
// attente. Un renvoi dû après la fin du temps réglementaire termine la période dès que la minute y arrive.
function chronoMinute(l){
 const c=l.chrono,fin=l.minute*60;
 if(c.relance&&l.minute>=periodBoundary(l)){const r=c.relance;c.relance=null;performKickRestart(l,...r);if(l.finished||l.flow.atBreak)return}
 while(c.prochaine<fin&&!l.finished&&!l.flow.atBreak){
  c.debut=c.prochaine;
  if(c.relance){const r=c.relance;c.relance=null;performKickRestart(l,...r);if(l.finished||l.flow.atBreak)break}
  const observation=beginPlanObservation(l),side=l.possession;
  l.stats[side].possession++;l.stats[0].territory+=l.territory;l.stats[1].territory+=100-l.territory;
  c.enCours=true;try{advanceFlowPlay(l)}finally{delete c.enCours}finishPlanObservation(l,observation);compterEntree22(l);
  c.actions++;c.prochaine=c.debut+dureeAction(l)+c.arret+(l.pilotage&&typeof pilotageDuree==='function'?pilotageDuree(l,side):0);c.arret=0;
 }
}
let QUICK_TAP_RULES=1;
// Fatigue des phases arrêtées (docs/fatigue-phases-arretees-20261116.md). Avant : la fatigue retirait jusqu'à la moitié
// de la compétence, quel que soit le geste (skill(p,k,true) = n × (0,5 + condition × 0,005)). Un coup de pied au but
// se prépare sans effort au moment du tir : un buteur d'élite (97) tombait à 54 à condition 11. Désormais, pour les
// rencontres créées avec `setPieceFatigueVersion` (les matchs commencés avant gardent leurs règles), la perte est
// multipliée par FATIGUE_ARRETE[compétence] : 0,2 au but (97 → 88 à condition 11, 94 à condition 73), 0,5 en touche
// (lancer sans effort, mais sauteurs et lifteurs dans l'effort). Réglages de jeu, ordres de grandeur : réussite au but
// d'élite presque stable sur le match. Jeu courant (plaquage, vitesse, puissance, mêlée, passe, pied d'occupation) inchangé.
var FATIGUE_ARRETE={goal:.2,lineout:.5};
let SET_PIECE_FATIGUE_RULES=1;
// La météo pèse sur le match (docs/meteo-match-20261116.md). Les rencontres créées avec `weatherVersion` portent
// `l.meteo` = {pluie 0-2, vent 0-2, chaleur 0-1, terrain 'souple'|'lourd'}, tiré sans aléa à partir de l'étiquette
// (Sec/Pluie/Vent, tirage inchangé), de l'affiche et de la date : aucun tirage ajouté. Les rencontres commencées avant
// gardent les forfaits d'origine (but −16 points par vent, −6 sous la pluie ; pied −9 m par vent ; ballon perdu au
// plaquage 0,55 sous la pluie). Réglages de jeu : effets par niveau d'intensité, mêmes règles pour tous les clubs.
var METEO_MATCH={
 tirage:{pluieForte:.4,ventFort:.4,chaleurSec:1/6},
 but:{pluie:.03,vent:.055},             // réussite au but retirée par niveau
 enAvant:{pluie:.022},                  // probabilité d'en-avant dans le jeu courant, par niveau
 ballonPerdu:{base:.3,pluie:.07},       // part des plaquages subis qui finissent en en-avant
 piedJeu:{pluie:.25},                   // jeu au pied d'occupation : ×(1+0,25 par niveau)
 piedMetres:{vent:4},                   // longueur perdue par niveau de vent (moyenne, vent de face ou de dos)
 piedAlea:{vent:4},                     // dispersion ajoutée par niveau de vent
 piedVentSens:{face:10,dos:-2},         // vent par période (windVersion 1) : mètres perdus par niveau, vent de face / de dos (moyenne ≈ −4 m)
 butVentSens:{face:.09,dos:.02},        // vent par période : réussite au but retirée par niveau, vent de face / de dos (moyenne ≈ −5,5 points)
 ballonPorte:{pluie:.04},               // finition sur ballon porté et mêlée près de la ligne, par niveau
 terrainLourd:{gain:.85},               // mètres gagnés par avancée sur terrain lourd
 chaleur:{fatigue:1.12}                 // fatigue par minute sous forte chaleur
};
let WEATHER_RULES=1;
// Vent de face / de dos par période (docs/meteo-match-20261116.md, « Vent par période »). Les rencontres créées avec
// `windVersion: 1` portent `l.meteo.sens` (0 ou 1) : le camp dont l'équipe a le vent dans le dos en première période ;
// les équipes changent de côté à la mi-temps, le vent change donc de camp. Sens tiré de la même empreinte que la météo
// (aucun tirage ajouté). Les rencontres sans `windVersion` gardent la moyenne et la dispersion d'origine.
let WIND_DIRECTION_RULES=1;
function ventSensActif(l){return meteoActive(l)&&l.windVersion===1&&[0,1].includes(l.meteo.sens)&&l.meteo.vent>0}
function periodeVent(l){return flowRules(l)?l.flow.period:l.minute>=40?2:1}
// +1 : vent dans le dos de l'équipe `side` ; −1 : vent de face ; 0 : pas de vent ou sens non géré.
function ventPour(l,side){if(!ventSensActif(l))return 0;const favorise=periodeVent(l)===1?l.meteo.sens:1-l.meteo.sens;return side===favorise?1:-1}
// Mètres perdus au jeu au pied et points de réussite au but retirés par le vent, pour l'équipe `side` (moyenne d'origine sans sens).
function ventMetres(l,side){const s=ventPour(l,side);return s===0?METEO_MATCH.piedMetres.vent*l.meteo.vent:(s>0?METEO_MATCH.piedVentSens.dos:METEO_MATCH.piedVentSens.face)*l.meteo.vent}
function ventBut(l,side){const s=ventPour(l,side);return s===0?METEO_MATCH.but.vent*l.meteo.vent:(s>0?METEO_MATCH.butVentSens.dos:METEO_MATCH.butVentSens.face)*l.meteo.vent}
function ventNomCamp(l){const side=periodeVent(l)===1?l.meteo.sens:1-l.meteo.sens;return S.clubs[l.pair[side]].abbr}
function meteoActive(l){return l?.weatherVersion===1&&!!l.meteo}
function meteoNiveau(l,k){return meteoActive(l)?l.meteo[k]||0:0}
// Météo annoncée la veille du match du club (carrière Monde, world-career.cjs `meteoMatch`) : {weather, pluie, vent,
// chaleur, terrain, sens} ou null (rencontre non annoncée : tirage du coup d'envoi).
function meteoAnnonceePour(pair){try{return typeof CDWorldCareer!=='undefined'&&typeof CDWorldCareer.meteoMatch==='function'&&typeof S!=='undefined'&&S?CDWorldCareer.meteoMatch(S,pair):null}catch(e){return null}}
function tirerMeteo(l){const t=METEO_MATCH.tirage,cle=[...l.pair,S.season??'',S.round??'',S.week??'',l.weather].join('|');let h=2166136261;for(let i=0;i<cle.length;i++)h=Math.imul(h^cle.charCodeAt(i),16777619)>>>0;
 const u=(h%10007)/10007,v=((h>>>14)%10007)/10007,pluie=l.weather==='Pluie'?(u<t.pluieForte?2:1):0;
 return{pluie,vent:l.weather==='Vent'?(u<t.ventFort?2:1):0,chaleur:l.weather==='Sec'&&v<t.chaleurSec?1:0,terrain:pluie===2?'lourd':'souple',sens:(h>>>9)&1}}
function meteoLibelle(l){if(!meteoActive(l))return l.weather.toLowerCase();const m=l.meteo;return m.pluie===2?'forte pluie, terrain lourd':m.pluie?'pluie, terrain glissant':m.vent===2?'grand vent':m.vent?'vent':m.chaleur?'forte chaleur':'sec'}
function meteoConseil(l){if(!meteoActive(l))return null;const m=l.meteo;const base=meteoConseilBase(l,m);return ventSensActif(l)?base+` Le vent souffle dans le dos de ${ventNomCamp(l)} ${periodeVent(l)===1?'en première période ; il changera de camp à la mi-temps.':'en seconde période.'}`:base}
function meteoConseilBase(l,m){return m.pluie===2?'Terrain lourd et ballon glissant : le staff conseille le jeu au pied, le ballon porté et la conquête plutôt que le large.':m.pluie?'Ballon glissant : le staff conseille de limiter les passes à risque et d’occuper au pied.':m.vent===2?'Grand vent : le staff prévient que les tirs au but et le jeu au pied long deviennent aléatoires ; prenez les points faciles et jouez la touche.':m.vent?'Du vent : tirs au but un peu moins sûrs, jeu au pied plus court.':m.chaleur?'Forte chaleur : les organismes vont souffrir, le staff conseille d’anticiper les remplacements.':'Terrain sec : les qualités techniques peuvent s’exprimer.'}
function fitArrete(l){return l?.setPieceFatigueVersion===1?'arrete':true}
// Fraîcheur en match (lot K3, 26/11/2026, docs/remplacants-20261126.md) : un joueur frais qui remplace un joueur fatigué
// change la suite du match. Rencontres créées avec `remplacantsVersion` (un match commencé avant garde ses règles).
// Fatigue d'un joueur : seulement celle DU MATCH, minutes jouées / echelle, de 0 (frais) à max. Ni la forme
// d'avant-match ni l'endurance n'y entrent (elles pèsent déjà par la condition dans les compétences) : compter la
// baisse de condition favorisait les équipes les plus endurantes (favori +4 points, matchs serrés −3). Un entrant apporte en plus un impact qui
// s'éteint en `impact.duree` minutes ; s'il est nettement moins bon au poste que le sortant (note au poste hors
// condition, au-delà de `niveau.tolere` points), l'impact baisse et il garde un décalage (un remplaçant bien plus
// faible coûte). Chaque camp : moyenne pondérée sur les joueurs en jeu (poids par maillot selon la phase). Effets
// relatifs, un camp contre l'autre, sans tirage ajouté : porteur qui passe le plaquage (`jeu`, ajouté à l'avantage
// d'attaque), fautes de main (`main`), pénalités concédées (`faute`, multiplicateur), pénalité de mêlée (`melee`).
var FRAICHEUR={echelle:25,max:1.6,impact:{valeur:.6,duree:15},niveau:{tolere:3,echelle:15,poids:.8},
 jeu:.09,main:.03,faute:.08,melee:.1,
 poids:{jeu:null,main:[1,1,1,1,1,1,1,1,1.5,1.5,1.5,1.5,1.5,1.5,1.5],faute:[1.5,1.5,1.5,1.5,1.5,1.5,1.5,1.5,1,1,1,1,1,1,1],melee:[2,2,2,2,2,1,1,1,0,0,0,0,0,0,0]}};
function fraicheurRules(l){return l?.remplacantsVersion===1}
// Note au poste du maillot, sans la condition (fitScore la multiplie par .5 + condition × .005).
function noteAuPoste(p,slot){return fitScore(p,FAMILIES[slot])/(.5+(Number(p.condition)||0)*.005)}
// Apport d'un entrant, mémorisé jusqu'à une éventuelle révision du remplacement par le manager.
const ENTREES_FRAICHEUR=new WeakMap();
function entreeFraicheur(l,sub){let e=ENTREES_FRAICHEUR.get(sub);if(e)return e;const N=FRAICHEUR.niveau,sh=l.sheets[sub.side],slot=sh.on.indexOf(sub.in),p=matchPlayer(l,sub.side,sub.in),o=matchPlayer(l,sub.side,sub.out);const d=p&&o&&slot>=0&&slot<15?Math.max(0,noteAuPoste(o,slot)-noteAuPoste(p,slot)-N.tolere):0;e={apport:clamp(1-d/N.echelle,0,1),decalage:d/N.echelle*N.poids};ENTREES_FRAICHEUR.set(sub,e);return e}
function fraicheurCamp(l,side,phase){
 const F=FRAICHEUR,sh=l.sheets[side],w=F.poids[phase],entrees=new Map();
 for(const s of l.subs||[])if(s.side===side&&!s.returning)entrees.set(s.in,s);
 let t=0,n=0;
 for(let slot=0;slot<15;slot++){const id=sh.on[slot];if(id==null)continue;const k=w?w[slot]:1;if(!k)continue;const p=matchPlayer(l,side,id);if(!p||sh.cards.some(c=>c.id===id&&c.until>l.minute))continue;
  let f=clamp((Number(sh.minutes?.[id])||0)/F.echelle,0,F.max);const s=entrees.get(id);
  if(s){const e=entreeFraicheur(l,s),age=l.minute-s.minute;if(age<F.impact.duree)f-=F.impact.valeur*(1-age/F.impact.duree)*e.apport;f+=e.decalage}
  t+=k*f;n+=k}
 return n?t/n:0;
}
// Écart de fraîcheur (> 0 : `side` plus frais que l'adversaire).
function fraicheurEcart(l,side,phase){return fraicheurRules(l)?fraicheurCamp(l,1-side,phase)-fraicheurCamp(l,side,phase):0}
function fraicheurJeu(l,side){return FRAICHEUR.jeu*fraicheurEcart(l,side,'jeu')}
function fraicheurMain(l,side){return -FRAICHEUR.main*fraicheurEcart(l,side,'main')}
function fraicheurFaute(l,fautif){return clamp(1-FRAICHEUR.faute*fraicheurEcart(l,fautif,'faute'),.7,1.3)}
function fraicheurMelee(l,side){return FRAICHEUR.melee*fraicheurEcart(l,side,'melee')}
function quickTapRules(l){return flowRules(l)&&l.quickTapVersion===1}
// Le demi de mêlée joue la pénalité ; à défaut, le premier troisième ligne en jeu.
function quickTapper(l,side){const on=activePlayers(l,side),id=l.sheets[side].on[8];return on.find(p=>p.id===id)||on.find(p=>p.fam===4)||on.find(p=>p.fam===3)||on[0]||null}
// Porteur après la pénalité jouée : un avant près de la ligne, sinon un joueur lancé (troisième ligne, centre, ailier).
function quickTapCarrier(l,side,near){const on=activePlayers(l,side).filter(p=>p.id!==quickTapper(l,side)?.id),pool=on.filter(p=>near?p.fam>=1&&p.fam<=3:p.fam===3||p.fam===6||p.fam===7);const list=pool.length?pool:on;return list.length?list[(l.minute+side*3)%list.length]:null}
// Probabilité de jouer vite selon le contexte. Repère déterministe (minute, pénalités) : aucun tirage.
function quickTapWeight(l,side,distance){
 if(distance<=0||distance>=97)return 0;
 const tapper=quickTapper(l,side);if(!tapper)return 0;
 const minute=matchMinute(l),diff=l.score[side]-l.score[1-side];
 let w=distance<=6?.3:distance<=12?.22:distance<=22?.12:distance<=50?.1:.05;
 // Mené : plus souvent, surtout en fin de match près de la ligne quand trois points ne suffisent pas.
 if(diff<0)w*=minute>=60?(diff<-3?(distance<=12?2.6:1.9):1.4):1.25;
 else if(diff>0&&minute>=60)w*=diff>7?.3:.5;
 // Une pénalité facile à trois points, à score serré : on prend les points le plus souvent.
 if(distance<=30&&diff>=-3&&wantsPosts(l,side,distance))w*=distance<=12&&diff<0?.7:.4;
 const plan=effectiveAttack(l,side);w*=plan==='large'?1.45:plan==='conquete'?.65:plan==='occupation'?.5:1;
 // Profil de ceux qui décident : vivacité du demi, sang-froid de l'ouvreur.
 const ouvreur=activePlayers(l,side).find(p=>p.id===l.sheets[side].on[9]);
 w*=clamp(.6+((skill(tapper,'speed',true)+skill(tapper,'mental',true))/2-55)*.012+((ouvreur?skill(ouvreur,'mental',true):60)-60)*.006,.55,1.5);
 if(l.weather==='Pluie')w*=.75;
 // Supériorité numérique : on accélère le jeu.
 w*=1+clamp((activePlayers(l,side).length-activePlayers(l,1-side).length)*.15,-.3,.45);
 return clamp(w,0,.6);
}
function wantsQuickTap(l,side,distance){
 const policy=l.penaltyPolicies?.[side]||'auto';
 // Un carton arrête le jeu : la pénalité ne peut pas être jouée vite (choix de simulation).
 if(l.events.at(-1)?.type==='card')return false;
 if(policy==='main')return distance>0&&!!quickTapper(l,side);
 if(policy!=='auto')return false;
 const repere=((l.minute*37+l.stats[1-side].penalties*53+side*11+l.score[side]*7)%100)/100;
 return repere<quickTapWeight(l,side,distance);
}
// La pénalité jouée à la main : jeu courant rapide contre une défense pas encore replacée à
// dix mètres. Issues : percée (parfois l'essai), gain ordinaire, ou ballon perdu (gratté,
// tenu dans l'en-but, en-avant).
function playQuickTap(l,side){
 const opp=1-side,dir=side===0?1:-1,origin=l.territory,distance=side===0?100-origin:origin,near=distance<=12;
 const tapper=quickTapper(l,side),abbr=S.clubs[l.pair[side]].abbr,y=l.events.at(-1)?.scene?.to?.y??35;
 l.quickTaps=l.quickTaps||[0,0];l.quickTaps[side]++;
 addEvent(l,`${tapper?.name||abbr} (${abbr}) joue vite la pénalité à la main.`,'play',{kind:'quick-tap',team:side,actor:tapper?.id||null,from:{x:origin,y},to:{x:origin,y},possession:side});
 tacticalCount(l,side,'carries');
 const edge=teamEdge(l,side,'attack')+fraicheurJeu(l,side),defence=effectiveDefence(l,opp);
 // Défense mal replacée : l'écart entre la vivacité du demi et l'organisation adverse.
 const surprise=clamp(((tapper?skill(tapper,'speed',true):60)-unit(l,opp,'mental'))*.004,-.06,.08)+(defence==='pression'?.02:defence==='prudente'?-.03:0)+(typeof combiSurpriseJeuVite==='function'?combiSurpriseJeuVite(l,side):0);
 const lose=(why)=>{
  l.quickTapLog?.push({side,minute:l.minute,issue:why});
  if(why==='en-avant')return handFault(l,side);
  if(why==='tenu')return resolveInGoal(l,side,'held-up');
  tacticalCount(l,opp,'recoveries');noterContre(l,side);ballPossession(l,opp);
  // Le joueur lancé par le demi est pris et perd le ballon : même porteur que sur un gain (quickTapCarrier), aucun tirage.
  const pris=perteRules(l)?quickTapCarrier(l,side,near):null;
  if(pris)addEvent(l,`${pris.name} (${abbr}) est pris sur la pénalité jouée vite : ${actionName(l,opp,'defender')} récupère le ballon pour ${S.clubs[l.pair[opp]].abbr}.`,'turnover',{kind:'turnover',team:opp,actor:actionPlayer(l,opp,'defender')?.id||null,offender:pris.id});
  else addEvent(l,`${actionName(l,opp,'defender')} récupère le ballon sur la pénalité jouée vite pour ${S.clubs[l.pair[opp]].abbr}.`,'turnover',{kind:'turnover',team:opp,actor:actionPlayer(l,opp,'defender')?.id||null});
 };
 const roll=Math.random();
 if(near){
  const pTry=clamp(.32+edge+surprise+(unit(l,side,'power',p=>p.fam<=3)-unit(l,opp,'tackle'))*.003,.16,.55),pLoss=clamp(.27-edge*.5-surprise,.14,.4);
  if(roll<pTry){l.quickTapLog?.push({side,minute:l.minute,issue:'essai'});return scoreTry(l,side,'open',origin)}
  if(roll<pTry+pLoss){const r=Math.random();return lose(r<.3?'tenu':r<.75?'gratte':'en-avant')}
  const carrier=quickTapCarrier(l,side,true),gain=clamp(rand(1,4),1,Math.max(1,distance-1));
  l.territory=clamp(origin+dir*gain,1,99);
  l.quickTapLog?.push({side,minute:l.minute,issue:'gain'});
 }else{
  const pBreak=clamp(.15+edge+surprise,.07,.32),pLoss=clamp(.2-edge*.5-surprise+(l.weather==='Pluie'?.04:0),.1,.33);
  if(roll<pBreak+pLoss&&roll>=pBreak){const r=Math.random();return lose(r<.55?'gratte':'en-avant')}
  const breakthrough=roll<pBreak,gain=breakthrough?rand(22,38):rand(5,14);
  l.territory=clamp(origin+dir*gain,1,99);
  const danger=side===0?l.territory>74:l.territory<26;
  if(breakthrough&&danger&&Math.random()<clamp(.36+edge,.16,.75)){l.quickTapLog?.push({side,minute:l.minute,issue:'essai'});return scoreTry(l,side,'open',origin)}
  l.quickTapLog?.push({side,minute:l.minute,issue:breakthrough?'percee':'gain'});
 }
 const metres=Math.abs(l.territory-origin);tacticalCount(l,side,'advances');tacticalCount(l,side,'metres',metres);if(metres>=22)tacticalCount(l,side,'longGains');
 l.kickContext={team:side,halfEligible:ownHalf(side,l.territory),twentyTwoEligible:own22(side,l.territory)};
 const carrier=quickTapCarrier(l,side,near),gain=Math.round(metres),danger=side===0?l.territory>74:l.territory<26;
 addEvent(l,`${carrier?.name||abbr} prend la défense de vitesse et gagne ${gain} mètre${gain>1?'s':''}${danger?' dans les 22 adverses':''}.`,'play',{kind:'carry',team:side,actor:carrier?.id||null,tackler:carrier?carryTackler(l,side,carrier.id,gain):null,from:{x:origin,y},to:{x:l.territory,y},possession:side});
}
