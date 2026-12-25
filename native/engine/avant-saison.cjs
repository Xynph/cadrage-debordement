'use strict';
// Début de carrière Monde au lundi 13 juillet 2026 (décision de Léo, 13/11/2026) : la carrière
// commence avec la reprise des premiers clubs, cinq semaines avant l'ouverture du calendrier du
// moteur (lundi 17 août 2026, semaine 0). Entre les deux, une avant-saison vécue jour par jour :
// la date affichée avance, rien d'autre ne change (aucun tirage, aucun effet sportif). Toute
// commande qui fait avancer le calendrier du moteur (finir une semaine, jouer, s'entraîner,
// préparation sans match) ouvre d'abord le calendrier : les séquences du moteur sont identiques
// à celles d'une carrière ouverte le 17 août. Détail : docs/debut-13-juillet-20261113.md.
// Calendrier des sélections (06/12/2026) : le marqueur `calendrierInternational`, écrit seulement à la création
// d'une carrière (new_career), dit comment les sélections vivent l'avant-saison. « avant-saison » (sélectionneur seul) :
// elles suivent le jour du jeu, la sélection dirigée joue ses matchs d'été ; absent (club, carrières d'avant) : elles restent
// datées du 17 août jusqu'à l'ouverture, comme avant, rien ne change. « ouverture » (lot B, 07/12/2026) : carrière de club
// neuve, sélections au 17 août comme avant ; si le manager prend une sélection seule avant l'ouverture, la carrière
// internationale est retirée au jour du jeu et le marqueur passe à « avant-saison » (international-native.cjs, follow).
const files=Object.freeze([]),commands=Object.freeze(['preseason_advance']);
const FIRST_DAY='2026-07-13';
function factory(){
 const g=globalThis,DAY=86400000,FIRST_DAY='2026-07-13',MARKERS=['avant-saison','ouverture'];
 const object=x=>!!x&&typeof x==='object'&&!Array.isArray(x);
 const dayOf=iso=>Math.floor(Date.parse(iso+'T00:00:00Z')/DAY);
 const iso=day=>new Date(day*DAY).toISOString().slice(0,10);
 const valid=x=>typeof x==='string'&&/^\d{4}-\d{2}-\d{2}$/.test(x)&&iso(dayOf(x))===x;
 const W=()=>typeof CDWorldCareer!=='undefined'?CDWorldCareer:null;
 const world=s=>!!s&&!!W()&&W().active(s)&&W().edition(s)?.mode==='world-champ';
 // Ouverture du calendrier du moteur : premier jour de la semaine 0 de la saison en cours.
 const opening=s=>W().calendarToday({...s,round:0,worldMode:{...s.worldMode,day:0}});
 function pending(s){return world(s)&&object(s.preseason)&&s.round===0&&!(s.worldMode.day>0)?s.preseason:null;}
 // `marker` : écrit seulement par new_career (« avant-saison » ou « ouverture ») ; absent, l'état garde ses 2 clés.
 function create(s,marker){
  if(!world(s)||s.season!==1||s.round!==0)return null;
  if(dayOf(FIRST_DAY)>=dayOf(opening(s)))return null;
  if(marker!==undefined&&!MARKERS.includes(marker))throw Error('Calendrier des sélections inconnu.');
  s.preseason={version:1,today:FIRST_DAY,...(marker===undefined?{}:{calendrierInternational:marker})};
  return s.preseason;
 }
 // Été des saisons suivantes (reprise.cjs, `ete`) : mêmes journées vécues, à partir de la reprise du club.
 // `suit` (14/12/2026) : les sélections vivent leur été en parallèle, au même jour que le club (marqueur « avant-saison »,
 // comme le sélectionneur seul de la saison 1) ; sans lui, elles restent datées de l'ouverture, comme avant.
 function summer(s,today,suit=false){
  if(!world(s)||s.round!==0||!valid(today)||dayOf(today)>=dayOf(opening(s)))return null;
  s.preseason={version:1,today,...(suit?{calendrierInternational:'avant-saison'}:{})};
  return s.preseason;
 }
 // Les sélections suivent le jour de l'avant-saison (sélectionneur seul, partie créée avec le marqueur).
 const follows=s=>pending(s)?.calendrierInternational==='avant-saison';
 // Jour des sélections quand elles suivent l'avant-saison, sinon null.
 const followDay=s=>follows(s)?s.preseason.today:null;
 // Lot B : club créé avec « ouverture » ; une nomination de sélectionneur seul y fait suivre les sélections (jour rendu).
 const rebuildable=s=>pending(s)?.calendrierInternational==='ouverture';
 function follow(s){
  if(!rebuildable(s))throw Error('Les sélections ne peuvent pas suivre l’avant-saison.');
  s.preseason.calendrierInternational='avant-saison';
  return s.preseason.today;
 }
 // Les sélections rejoignent `date` (international-native.cjs, advanceTo) ; refusé, sans rien changer, si un match de leur
 // sélection dirigée tombe avant.
 function followTo(date){
  if(typeof nativeNationalTo!=='function')throw Error('Les sélections ne suivent pas l’avant-saison.');
  nativeNationalTo(date);
 }
 // Séances de l'été (22/12/2026) : pendant un été vécu jour après jour (carrière avec sa reprise, S.reprise : toute carrière
 // créée par l'écran, et l'été des saisons suivantes), aucune séance ne se joue avant l'ouverture du calendrier. La commande
 // « train » y est refusée au lieu d'ouvrir le calendrier (un clic sur « Effectuer la séance » faisait sauter l'été entier :
 // décisions de la préparation et amicaux confiés au staff) ; l'écran n'y propose plus la séance. Ligne « train » de journal
 // sans la marque `seanceEte`, et carrière sans reprise (outils, tests hérités) : la commande ouvre le calendrier, comme avant.
 // Carrière à programme de pré-saison (25/12/2026) : le groupe s'entraîne dès sa reprise ; avant elle, il est en congés.
 const seancesSuspendues=s=>g.nativeAncienSeanceEte!==true&&!!pending(s)&&object(s.reprise)&&!repriseFaite(s);
 const PS=s=>g.CDPreSaison&&g.CDPreSaison.actif(s)?g.CDPreSaison:null;
 const repriseFaite=s=>{const c=PS(s)?.contexte(s,s.club);return !!c&&s.preseason.today>=c.rep;};
 // Jour de la première séance pendant l'été vécu : reprise du club, ou ouverture du calendrier (carrière d'avant).
 const premiereSeance=s=>PS(s)?.contexte(s,s.club)?.rep??opening(s);
 function open(s){
  if(s&&s.preseason!==undefined){
   if(follows(s))followTo(opening(s));
   if(pending(s))PS(s)?.vivre(s,dayOf(s.preseason.today),dayOf(opening(s)));
   delete s.preseason;
  }
  return true;
 }
 function advanceDay(s,from){
  const st=pending(s);if(!st)throw Error('Aucune avant-saison en cours.');
  if(s.live)throw Error('Termine le match amical avant de changer de jour.');
  if(from!==st.today)throw Error('La date de carrière a changé.');
  const next=dayOf(st.today)+1,avant=dayOf(st.today),fin=dayOf(opening(s));
  // Sélections d'abord : un match de la sélection dirigée refuse le jour suivant, la date du jeu ne bouge pas.
  if(follows(s))followTo(iso(Math.min(next,dayOf(opening(s)))));
  if(next>=dayOf(opening(s)))open(s);else{PS(s)?.vivre(s,avant,next);st.today=iso(next);}
  semainesRecruteur(s,avant,Math.min(next,fin));
  reponsesSelections();
  feuilleAmical(s);
  return true;
 }
 // Missions et observations du recrutement (16/12/2026) : chaque lundi franchi avant l'ouverture compte pour une semaine de
 // travail du recruteur, comme une journée close en saison (même traitement, managerWeek) ; sans cela une observation payée
 // attendait la première journée jouée. Sans travail en attente : rien ne bouge.
 function semainesRecruteur(s,avant,apres){
  if(g.nativeAncienRapportsAvantSaison===true||!s.manager||typeof managerWeek!=='function')return;
  const lundi=d=>Math.floor((d+3)/7);
  for(let n=lundi(apres)-lundi(avant);n>0;n--){
   if(![...s.manager.missions,...(s.playerKnowledge?.jobs||[])].some(j=>j.status!=='done'))return;
   s.manager.lastWeek=s.economy.week-1;managerWeek();
  }
 }
 // Jour d'un amical : les internationaux encore en tournée quittent la feuille du manager dès le passage du jour (comme
 // aux jours du calendrier, world-career.cjs prepareDailySheet), pas seulement au coup d'envoi (défaut du 12/12/2026).
 function feuilleAmical(s){
  if(g.nativeAncienFeuilleAmicale!==true&&pending(s)&&typeof CDReprise!=='undefined'&&CDReprise.rencontre(s))W()?.prepareDailySheet?.(s);
 }
 // Candidatures aux postes de sélectionneur (international-native.cjs, avantSaison, 07/12/2026) : les réponses suivent le
 // jour de l'avant-saison même quand les sélections restent datées de l'ouverture.
 function reponsesSelections(){if(typeof nativeNationalAvantSaison==='function')nativeNationalAvantSaison();}
 function advance(s,payload){
  const st=pending(s);if(!st)throw Error('Aucune avant-saison en cours.');
  if(s.live)throw Error('Termine le match amical avant de changer de jour.');
  if(!object(payload)||payload.fromDate!==st.today||!['semaine','saison'].includes(payload.until))throw Error('Avance d’avant-saison invalide.');
  goTo(s,payload.until==='saison'?dayOf(opening(s)):dayOf(st.today)+7);
  return {preseasonAdvance:{today:pending(s)?.today??null}};
 }
 // Avance jusqu'au jour `goal`, sélections comprises quand elles suivent l'avant-saison (« reprise_advance » de reprise.cjs
 // passe aussi par là, 14/12/2026) : l'avance s'arrête au jour du match de la sélection dirigée, qu'il faut jouer.
 function goTo(s,goal){
  const st=pending(s);
  if(follows(s)){
   if(typeof nativeNationalToward!=='function')throw Error('Les sélections ne suivent pas l’avant-saison.');
   goal=dayOf(nativeNationalToward(iso(Math.min(goal,dayOf(opening(s))))));
   if(goal===dayOf(st.today))throw Error('Joue ton match international avant de changer de jour.');
  }
  const avant=dayOf(st.today),fin=dayOf(opening(s));
  if(goal>=fin)open(s);else{PS(s)?.vivre(s,avant,goal);st.today=iso(goal);}
  semainesRecruteur(s,avant,Math.min(goal,fin));
  reponsesSelections();
  feuilleAmical(s);
 }
 function execute(command,payload){
  if(command==='preseason_advance')return advance(S,payload);
  throw Error('Commande d’avant-saison inconnue.');
 }
 function project(){
  const s=typeof S==='undefined'?null:S,st=pending(s);
  return st?{active:true,today:st.today,opening:opening(s)}:{active:false};
 }
 // Projection : la date du jour de l'avant-saison remplace celle de la semaine 0.
 function decorate(s,m){
  const st=pending(s);if(!st||!m?.meta)return m;
  m.meta.calendarToday=st.today;
  // Cadence jour par jour seulement si la carrière l'utilise (Godot) ; en cadence hebdomadaire,
  // finir la semaine ouvre directement le calendrier.
  if(s.worldMode.day!==undefined){
   const jour=W().dailyStatus(s),match=!!jour.matchReady;
   m.meta.calendarCadence={day:(new Date(st.today+'T00:00:00Z').getUTCDay()+6)%7,matchReady:match,canAdvance:!s.live,preseason:true,...(match&&jour.feuille?{feuille:jour.feuille}:{})};
  }
  m.meta.preseason={today:st.today,opening:opening(s)};
  return m;
 }
 function validate(s){
  const st=s?.preseason;if(st===undefined)return true;
  const marked=object(st)&&Object.hasOwn(st,'calendrierInternational');
  if(!(object(st)&&Object.keys(st).length===(marked?3:2)&&(!marked||MARKERS.includes(st.calendrierInternational))&&st.version===1&&valid(st.today)&&s.round===0&&(!s.live||s.live.worldContext?.competitionId==='amical')&&st.today>=FIRST_DAY&&dayOf(st.today)<dayOf(opening(s))))throw Error('Avant-saison : état invalide.');
  return true;
 }
 // Toute avance du calendrier du moteur (entraînement de la semaine, fin de semaine), y compris
 // par un outil interne, ouvre d'abord le calendrier.
 let installed=false;
 function installHooks(){
  if(installed)return true;installed=true;
  for(const name of ['trainWeek','finishRound']){const original=g[name];if(typeof original!=='function')continue;
   const wrapped=function(){const s=typeof S==='undefined'?null:S;if(s&&s.preseason!==undefined)open(s);return original.apply(this,arguments);};
   Object.assign(wrapped,original);g[name]=wrapped;}
  return true;
 }
 const api=Object.freeze({goTo,summer,FIRST_DAY,create,pending,seancesSuspendues,premiereSeance,open,advanceDay,decorate,opening,follows,followDay,rebuildable,follow});
 g.CDPreseason=api;
 return {project,validate,execute,installHooks};
}
module.exports={files,commands,factory,FIRST_DAY};
