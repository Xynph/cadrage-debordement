'use strict';
// Reprise de l'entraînement (décisions de Léo, 13/11/2026, 14h42-14h45).
// 1. Départ de la partie choisi à la création : « Reprise des premiers clubs » (lundi 13 juillet
//    2026, défaut), « Reprise de ton club » (date du club) ou « Veille de la 1re journée »
//    (préparation gérée par le staff, simulée).
// 2. Date de reprise du club : décision du manager parmi les lundis proposés, avec des effets
//    modérés branchés sur les systèmes existants : fraîcheur (charge physique), condition de match,
//    automatismes collectifs (puissance de la préparation collective, cohésion du vestiaire),
//    moral, blessures, matchs amicaux et temps de jeu des jeunes du centre.
//    Les internationaux de la tournée d'été rejoignent le groupe plus tard (fin de tournée et
//    congés), quel que soit le lundi choisi ; le groupe est complété par des jeunes du centre.
//    Les clubs de l'ordinateur ont leur date (décalée par un parcours jusqu'en finale ou leur
//    habitude de club) et subissent les mêmes effets.
// 3. Décisions de la préparation (décision de Léo, 16/11/2026) : programme des matchs amicaux (dû le
//    jour de la reprise) et orientation du stage (dû une semaine après). « Continuer » s'arrête le
//    jour dû ; sans réponse, une avance qui dépasse ce jour les confie au staff (choix prudent :
//    « équilibré », sans effet). Club du manager seulement. Barème : docs/pre-saison-decisions-20261116.md.
// 4. Amicaux confiés au staff (07/12/2026, lot 1 « jouer les amicaux ») : adversaire et date figés dans S.reprise.amicaux,
//    résultat calculé comme les matchs simulés (league-detail.cjs, amical), fatigue, blessures et commotion
//    (effets-simules.cjs), récupération semaine par semaine jusqu'à l'ouverture du calendrier, courrier avec les blessés.
//    Une ligne de journal sans la marque `amicauxJouables` (worker.cjs) se rejoue comme avant : score au courrier seul.
// 6. Jouer un amical (10/12/2026, lots 4 et 5) : le jour venu, l'amical devient LA rencontre du jour (avant-match,
//    « Qui mène le match ? », direct, après-match) ; « Continuer » s'y arrête, « Jour suivant » le laisse au staff comme
//    au lot 1. Clôture à part (`clore`) : ni résultat officiel, ni classement, ni statistiques, ni moral. Dès la saison 2,
//    l'été est vécu jour par jour à partir de la reprise du club. Marque de journal : `amicalDirect`.
// 5. Adversaires choisis par le manager (08/12/2026, maquette B) : quatre propositions par date, « Gabi choisit » (les
//    adversaires que le jeu retient de lui-même). Sans choix, rien ne change. Une date choisie porte `choisi` : adversaire
//    habituel, écart de recette (ajouté au barème du programme) et intensité (fatigue et risque) ; en intersaison, les
//    choix attendent dans S.reprise.amicauxPrevus. Les « ≈ » de l'écran sont des estimations à erreur stable.
// Tout est déterministe (aucun Math.random). Provenance et barème : docs/reprise-choisie-20261113.md.
const files=Object.freeze([]),commands=Object.freeze(['reprise_choose','reprise_youth','reprise_advance','reprise_decide','reprise_amical']);
const STARTS=Object.freeze(['premiers-clubs','club','veille']);
function factory(){
 const g=globalThis,DAY=86400000,WEEK=7,HISTORY=20,YOUTH_MAX=8,WINDOW=4,LATE_FROM=30;
 const STARTS=['premiers-clubs','club','veille'];
 // Top 14 2026-27 : dates de reprise publiées par la LNR (« Les infos sur la pré-saison des clubs
 // du Top 14 »), rattachées aux identifiants de club du registre Monde (noms réels : pack privé).
 const ELITE_2026={0:'2026-07-27',1:'2026-07-22',2:'2026-07-23',3:'2026-07-15',4:'2026-07-20',5:'2026-07-13',6:'2026-07-16',
  7:'2026-07-13',8:'2026-08-03',9:'2026-07-13',10:'2026-07-28',11:'2026-07-27',12:'2026-07-15',13:'2026-07-15'};
 // Autres championnats : semaines de préparation habituelles avant la 1re journée (estimées,
 // cohérentes avec leur calendrier) ; ref = préparation de référence, effets nuls.
 const LEAGUES={elite:{ref:6,min:5,max:8},accession:{ref:7,min:6,max:8},nationale:{ref:5,min:5,max:6},
  prem:{ref:9,min:9,max:10},champ:{ref:8,min:8,max:9},urc:{ref:9,min:8,max:10},
  'jlo-d1':{ref:12,min:11,max:13},'jlo-d2':{ref:12,min:11,max:13},srp:{ref:13,min:12,max:14}};
 // Tournée d'été 2026 (Nations Championship, 4-18 juillet) : dernier test le 18/07, puis trois
 // semaines de congés ; retour le lundi suivant. Autres nations : tests jusqu'au 11/07.
 const NC=new Set(['ENG','FRA','IRE','ITA','SCO','WAL','ARG','AUS','FIJ','JPN','NZL','RSA']);
 const TOUR_END={nc:'07-18',other:'07-11'},REST_DAYS=21,SQUAD=32;
 // Décisions de la préparation (club du manager). Écarts ajoutés au barème de la date de reprise :
 // gap = retard de condition aux 4 premiers matchs (points), risk = risque de blessure par match (%),
 // fatigue = charge physique de départ, auto = automatismes (%), morale = moral de départ,
 // cohesion = cohésion du vestiaire, youth = facteur des minutes des jeunes en amical,
 // receipts = part de la recette d'un amical à domicile, par match (négatif : frais de déplacement).
 const ZERO={gap:0,risk:0,fatigue:0,auto:0,morale:0,cohesion:0,youth:1,receipts:0};
 const DECISIONS={
  amicaux:{field:'program',title:'Programme des matchs amicaux',options:{
   rodage:{...ZERO,label:'Rodage à domicile',detail:'Clubs de division inférieure, à domicile',gap:1,risk:-.2,auto:-1,morale:2,youth:1.35,receipts:.5},
   equilibre:{...ZERO,label:'Programme équilibré',detail:'Clubs de même niveau, en aller-retour : recettes et déplacements s’équilibrent'},
   releve:{...ZERO,label:'Opposition relevée',detail:'Clubs de l’élite et tournoi à l’étranger, à l’extérieur',gap:-2,risk:.3,auto:3,morale:-1,youth:.6,receipts:-.25}}},
  stage:{field:'camp',title:'Orientation du stage de préparation',options:{
   physique:{...ZERO,label:'Stage foncier',detail:'Travail physique en altitude : volume et intensité',gap:-4,risk:-.3,fatigue:6,auto:-2,morale:-1},
   cohesion:{...ZERO,label:'Stage de cohésion',detail:'Vie de groupe, défis collectifs et récupération',gap:1,auto:2,morale:4,cohesion:6},
   technique:{...ZERO,label:'Stage technico-tactique',detail:'Plan de jeu, lancements, défense : beaucoup d’opposition',gap:2,risk:.2,auto:5,cohesion:2},
   equilibre:{...ZERO,label:'Stage équilibré',detail:'Programme habituel du staff, un peu de tout'}}},
 };
 const DECISION_KEYS=Object.keys(DECISIONS),PRUDENT='equilibre';
 // Recette d'un amical à domicile selon le championnat (affluence d'avant-saison, ordre de grandeur).
 const RECEIPT={elite:60000,accession:25000,nationale:8000,prem:60000,champ:20000,urc:45000,'jlo-d1':35000,'jlo-d2':15000,srp:40000};
 const object=x=>!!x&&typeof x==='object'&&!Array.isArray(x);
 const int=(x,a,b)=>Number.isSafeInteger(x)&&x>=a&&x<=b;
 const clamp=(n,a,b)=>Math.max(a,Math.min(b,n));
 const round1=n=>Math.round(n*10)/10;
 const hash=text=>{let h=2166136261;for(const c of String(text))h=Math.imul(h^c.charCodeAt(0),16777619);h^=h>>>15;return h>>>0;};
 const unit=text=>hash(text)/4294967296;
 const dayOf=iso=>Math.floor(Date.parse(iso+'T00:00:00Z')/DAY);
 const iso=day=>new Date(day*DAY).toISOString().slice(0,10);
 const monday=day=>day-((new Date(day*DAY).getUTCDay()+6)%7);
 const nextMonday=day=>{const m=monday(day);return m===day?day:m+7;};
 const W=()=>typeof CDWorldCareer!=='undefined'?CDWorldCareer:null;
 const active=s=>!!s&&!!W()&&W().active(s)&&W().edition(s)?.mode==='world-champ';
 // Sélectionneur seul (aucun mandat en club, 01/12/2026) : pas de préparation de club, donc ni décision due, ni élément « À noter », ni écran « La reprise ».
 const hasClub=s=>s?.national?.role?.club!==false;
 const year=season=>2025+season;
 const engineStart=s=>dayOf(W().calendarToday({...s,round:0,worldMode:{...s.worldMode,day:0}}));
 const leagueOf=(s,id)=>W().leagueId(s,id);
 const profileFor=league=>LEAGUES[league]||{ref:7,min:6,max:8};
 const profile=(s,id)=>profileFor(leagueOf(s,id));
 const weekOfDay=(s,day)=>Math.floor((day-engineStart(s))/WEEK);

 // ------------------------------------------------------------ calendrier par club
 const fmMemo=new WeakMap();
 function firstMatches(s){
  let m=fmMemo.get(s.worldMode.fixtures);
  if(!m){m=new Map();for(const f of s.worldMode.fixtures)for(const id of [f.homeId,f.awayId]){const d=dayOf(f.date);if(!m.has(id)||d<m.get(id))m.set(id,d);}fmMemo.set(s.worldMode.fixtures,m);}
  return m;
 }
 // Lundi de la semaine de la 1re rencontre officielle (championnat ou coupe d'Europe).
 function fmDay(s,id){const d=firstMatches(s).get(id);return d===undefined?null:d;}
 function fmMonday(s,id){const d=fmDay(s,id);return d===null?null:monday(d);}
 function finalist(s,id){
  const y=s.worldMode.yearbook.at(-1);if(!y||y.season!==s.season-1)return false;
  const inLeague=Object.values(y.champions||{}).includes(id)||Object.values(y.finalists||{}).includes(id);
  const europe=Object.values(y.europe||{}).some(e=>object(e)&&(e.champion===id||e.finalist===id));
  return inLeague||europe;
 }
 // Date habituelle du club : réelle pour l'Élite 2026, sinon semaines habituelles de préparation
 // (habitude de club, déterministe), plus une semaine après un parcours jusqu'en finale.
 function clubDefault(s,id){
  const fm=fmMonday(s,id);if(fm===null)return null;
  return habitualDay(id,leagueOf(s,id),fm,s.season,finalist(s,id));
 }
 // Formule de clubDefault, sans carrière : club, championnat, lundi de la 1re rencontre (jour), saison, finaliste.
 function habitualDay(id,league,fm,season,wasFinalist){
  const p=profileFor(league);
  const real=season===1&&league==='elite'&&ELITE_2026[id];
  if(real)return {day:dayOf(real),real:true,finalShift:false};
  // Habitude du club, fixée sur l'Élite 2026 quand elle existe (même écart à la 1re journée).
  const habit=ELITE_2026[id]?Math.round((dayOf(ELITE_2026[id])-dayOf('2026-08-31'))/WEEK)*-1:p.min+hash('reprise:'+id)%(p.max-p.min+1);
  const shift=wasFinalist?1:0;
  const weeks=clamp(habit-shift,p.min-1,p.max);
  return {day:fm-weeks*WEEK,real:false,finalShift:!!shift};
 }
 function upcomingCalendar(s){
  const match=W().nextClubCalendar(s);
  if(!match)return null;
  const {league}=match,first=dayOf(match.date),fm=monday(first),ref=profileFor(league).ref;
  const finalists=[...Object.values(s.worldMode.leagues),...Object.values(s.worldMode.europe)];
  const def=habitualDay(s.club,league,fm,s.season+1,finalists.some(x=>x.champion===s.club||x.finalist===s.club));
  return {league,first,fm,ref,def};
 }
 // Aperçu de création (club_preview, aucune carrière) : date habituelle de reprise du club, veille de la 1re
 // rencontre officielle et matchs amicaux de la préparation, mêmes formules que la carrière (saison 1).
 function preview(id,league,firstIso){
  const first=dayOf(firstIso),def=habitualDay(id,league,monday(first),1,false),rep=def.day;
  const n=friendliesFor((first-rep)/WEEK),dates=friendlyDates({fx:{friendlies:n},first,rep});
  return {firstClubs:'2026-07-13',club:iso(rep),real:def.real,eve:iso(first-1),friendlies:{count:n,dates:dates.map(iso)}};
 }
 // Lundis proposés au manager : de ref+3 à ref-3 semaines avant la 1re journée, jamais avant le
 // départ de la partie ni avant aujourd'hui, et la date habituelle du club.
 function options(s,id,today){
  const fm=fmMonday(s,id);if(fm===null)return [];
  const p=profile(s,id),floor=Math.max(today,s.season===1?dayOf('2026-07-13'):today),out=new Set();
  for(let w=p.ref+3;w>=Math.max(2,p.ref-3);w--){const d=fm-w*WEEK;if(d>=floor)out.add(d);}
  const def=clubDefault(s,id);if(def&&def.day>=today)out.add(def.day);
  return [...out].sort((a,b)=>a-b);
 }

 // ------------------------------------------------------------ internationaux de la tournée d'été
 const factsOf=id=>typeof nativeFacts!=='undefined'?nativeFacts.source(id):null;
 let tourMemo=null;
 function tourists(s,season=s.season){
  const key=season+':'+s.round+':'+(s.preseason?.today||'')+':'+(s.national?.career?.callups||[]).map(c=>c.nation+c.through+(c.playerIds?.length||0)).join(',');
  if(tourMemo&&tourMemo.s===s&&tourMemo.key===key)return tourMemo.map;
  const map=touristsNow(s,year(season));tourMemo={s,key,map};return map;
 }
 // Groupe de sélection retouché (international-native.cjs, national_set_groupe) : même nombre de convoqués, joueurs changés.
 function oublierTournee(){tourMemo=null;}
 function touristsNow(s,summer){
  const byNation=new Map();
  for(const c of s.clubs)for(const p of c.players){
   const f=factsOf(p.id),nation=f?.seniorNation;
   if(!nation||!(f.seniorCaps>0)||p.age>34||p.injury>4)continue;
   if(!byNation.has(nation))byNation.set(nation,[]);
   byNation.get(nation).push(p);
  }
  // Une fenêtre de tests déjà convoquée (carrière internationale, « Absences internationales ») qui se
  // termine après la date de retour des congés repousse le retour au lendemain de la fenêtre : un
  // international ne rejoint pas son club tant que sa sélection joue. Source unique des dates de retour.
  const lo=dayOf(summer+'-07-01'),hi=dayOf(summer+'-09-15'),campBack=new Map(),campNation=new Map();
  for(const camp of s.national?.career?.callups||[]){
   const through=typeof camp.through==='string'?dayOf(camp.through):NaN;
   if(!(through>=lo&&through<=hi)||!Array.isArray(camp.playerIds))continue;
   for(const id of camp.playerIds)if(!(campBack.get(id)>through+1)){campBack.set(id,through+1);campNation.set(id,camp.nation);}
  }
  const out=new Map();
  for(const [nation,players]of byNation){
   players.sort((a,b)=>b.rating-a.rating||(a.id<b.id?-1:a.id>b.id?1:0));
   const back=nextMonday(dayOf(summer+'-'+(NC.has(nation)?TOUR_END.nc:TOUR_END.other))+REST_DAYS);
   for(const p of players.slice(0,SQUAD))out.set(p.id,{nation,back:Math.max(back,campBack.has(p.id)?nextMonday(campBack.get(p.id)):0)});
  }
  // Convoqués hors des 32 retenus par nation : ils reviennent aussi au lendemain de leur fenêtre.
  if(campBack.size){const known=new Set();for(const c of s.clubs)for(const p of c.players)known.add(p.id);for(const [id,day]of campBack)if(!out.has(id)&&known.has(id))out.set(id,{nation:campNation.get(id)||factsOf(id)?.seniorNation||'',back:nextMonday(day)});}
  return out;
 }

 // ------------------------------------------------------------ jeunes du centre
 const academyOf=(s,id)=>id===s.club?s.development?.academy||[]:(s.aiRoster?.academies||[]).find(a=>a.clubId===id)?.players||[];
 // Espoirs (18-21 ans) d'abord, puis -18 surclassés (17 ans), les plus prometteurs en tête.
 function youthCandidates(s,id){
  return academyOf(s,id).filter(p=>!p.injury&&p.age>=17&&p.age<=21)
   .map(p=>({p,score:(p.dev?.potential??p.rating)+(p.age>=18?4:0)+p.rating*.2}))
   .sort((a,b)=>b.score-a.score||(a.p.id<b.p.id?-1:1)).map(x=>x.p);
 }

 // ------------------------------------------------------------ barème (modéré, documenté)
 // e = semaines de préparation - référence du championnat (positif : reprise tôt).
 function effectsFor(e,absentShare){
  const early=Math.max(0,e),late=Math.max(0,-e);
  return {
   fatigue:Math.round(clamp(5*early,0,15)),                    // charge résiduelle : joueurs moins reposés
   conditionGap:Math.round(clamp(3*late,0,12)),                // retard de condition de match (4 semaines)
   injuryRisk:round1(clamp(.4*late,0,1.6)),                    // % de risque de blessure en plus par match (4 semaines)
   automatismes:Math.round(clamp(2*early,0,6)-clamp(4*late,0,12)-Math.round(10*absentShare)), // % puissance collective (4 semaines)
   morale:Math.round(clamp(2*late,0,6)-clamp(early,0,3)),     // moral de départ (75 = neutre)
   lateCondition:Math.round(clamp(2*early,0,6)),               // plafond de condition en fin de saison
   friendlies:0,
  };
 }
 const friendliesFor=weeks=>clamp(Math.floor(weeks/2),1,4);
 // Écarts dus aux décisions de la préparation : club du manager, saison du plan ; une décision non
 // prise compte comme le choix prudent (aucun écart).
 function mods(s,id,st=s.reprise){
  const out={...ZERO};if(!st||id!==s.club||st.season!==s.season)return out;
  // Programme de pré-saison composé par le manager : trop de travail ou pas assez, face à celui du staff.
  const plus=s.preSaison===1&&g.CDPreSaison?g.CDPreSaison.ecart(st):null;
  if(plus)for(const x of ['gap','risk','fatigue','auto'])out[x]=round1(plus[x]);
  for(const k of DECISION_KEYS){const d=DECISIONS[k],v=st[d.field],o=v&&Object.hasOwn(d.options,v.id)?d.options[v.id]:null;if(!o)continue;
   for(const x of ['gap','risk','fatigue','auto','morale','cohesion','receipts'])out[x]=round1(out[x]+o[x]);out.youth*=o.youth;}
  return out;
 }
 function adjust(fx,m){
  return {...fx,fatigue:Math.round(clamp(fx.fatigue+m.fatigue,0,25)),conditionGap:Math.round(clamp(fx.conditionGap+m.gap,0,12)),
   injuryRisk:round1(clamp(fx.injuryRisk+m.risk,0,2)),automatismes:Math.round(fx.automatismes+m.auto),morale:Math.round(fx.morale+m.morale)};
 }
 const gapWith=(gap,m)=>Math.round(clamp(gap+m.gap,0,12));

 // ------------------------------------------------------------ plan de saison
 function decide(s,id,st){
  const own=id===s.club&&st&&st.season===s.season;
  const def=clubDefault(s,id);if(!def)return null;
  return own&&st.choice!==null?fmMonday(s,id)-st.choice*WEEK:def.day;
 }
 function buildClub(s,id,tour,st,calendar=null){
  const first=calendar?.first??fmDay(s,id),fm=calendar?.fm??fmMonday(s,id);
  const rep=calendar?(st.choice===null?calendar.def.day:fm-st.choice*WEEK):decide(s,id,st);
  if(fm===null||rep===null)return null;
  const ref=calendar?.ref??profile(s,id).ref,weeks=(first-rep)/WEEK,e=clamp((fm-rep)/WEEK-ref,-4,3);
  const players=s.clubs[id].players,away=players.filter(x=>tour.get(x.id)&&tour.get(x.id).back>rep);
  const top=[...players].sort((a,b)=>b.rating-a.rating).slice(0,15),absentTop=top.filter(x=>{const t=tour.get(x.id);return t&&(fm-Math.max(rep,t.back))/WEEK<ref-2;}).length;
  const fx=adjust(effectsFor(round1(e),absentTop/15),mods(s,id,st));fx.friendlies=friendliesFor(weeks);
  return {id,rep,fm,first,weeks:round1(weeks),e:round1(e),away:away.length,absentTop,fx};
 }
 function build(s,st){
  const tour=tourists(s),clubs=[],players={};
  for(const c of s.clubs){
   const row=buildClub(s,c.id,tour,st);if(!row)continue;
   const ref=profile(s,c.id).ref;
   clubs.push([c.id,row.rep,weekOfDay(s,row.fm),Math.round(row.e*10),0]);
   for(const p of c.players){
    const t=tour.get(p.id);if(!t)continue;
    const join=Math.max(row.rep,t.back),e=clamp((row.fm-join)/WEEK-ref,-4,3);
    const gap=Math.round(clamp(3*Math.max(0,-e),0,12));
    players[p.id]=[join,gap];
   }
  }
  return {clubs,players};
 }
 const planClub=(st,id)=>st?.plan?.clubs.find(r=>r[0]===id)||null;

 // ------------------------------------------------------------ état
 function blank(s,start){return {version:1,start,season:s.season,choice:null,youth:null,auto:start==='veille',plan:null,report:null,history:[],program:null,camp:null,notes:[]};}
 // Nouvelle saison visée (choix d'intersaison) : les décisions de la préparation repartent de zéro.
 function retarget(st,t){upgrade(st);st.season=t;st.auto=false;st.program=null;st.camp=null;}
 // Programme de pré-saison (25/12/2026, programme-presaison.cjs) ; null : carrière sans lui.
 const PS=()=>g.CDPreSaison&&g.CDPreSaison.actif(typeof S==='undefined'?null:S)?g.CDPreSaison:null;
 // État d'avant le 16/11/2026 (9 clés) : décisions et éléments « À noter » ajoutés au premier passage.
 function upgrade(st){if(st&&st.notes===undefined){st.program??=null;st.camp??=null;st.notes=[];}return st;}
 // L'avant-saison (avant-saison.cjs, S.preseason) porte la date de juillet-août ; la reprise en
 // choisit seulement le point de départ.
 const P=()=>typeof CDPreseason!=='undefined'?CDPreseason:null;
 function create(s,start='premiers-clubs'){
  if(!active(s))return null;
  if(!STARTS.includes(start))throw Error('Départ de partie inconnu.');
  const st=s.reprise=blank(s,start),opening=engineStart(s),own=clubDefault(s,s.club),premier=P()?.pending(s)?dayOf(s.preseason.today):null;
  if(start==='club'&&P()?.pending(s)){
   if(own&&own.day<opening){if(own.day>dayOf(s.preseason.today))s.preseason.today=iso(own.day);}
   // Clubs déjà au travail avant le nôtre : leurs semaines de pré-saison (programme-presaison.cjs).
   PS()?.ouvrirEte(s,premier,dayOf(s.preseason.today));
   if(!own||own.day>=opening)P().open(s);
  }else if(premier!==null)PS()?.ouvrirEte(s,premier,premier);
  if(start==='veille'&&P()?.pending(s))P().open(s);
  sync(s);
  return st;
 }
 // Ouverture du calendrier constatée (commande, entraînement de la semaine) : plan figé.
 function sync(s){
  const st=s?.reprise;if(!active(s)||!st)return false;
  upgrade(st);
  settle(s);
  const joue=jouerAmicaux(s);
  deliver(s);
  if(pending(s))return false;
  const last=weekSeen.get(s);weekSeen.set(s,s.round);
  if(st.plan===null||st.plan&&st.season!==s.season&&s.phase!=='ended'){handover(s);return true;}
  if(joue)applyDue(s);
  // Calendrier journalier : la semaine se clôt par CDWorldCareer.advanceDay (finishWeek), sans passer par
  // finishRound. Les effets de début de saison tombent donc au changement de semaine constaté ici (une
  // fois par semaine ; rien au premier passage après un import, la semaine ayant été traitée avant).
  if(last!==undefined&&last!==s.round&&s.phase!=='ended'){applyDue(s);capConditions(s);}
  return false;
 }
 const weekSeen=new WeakMap();
 function suggestYouth(s,id,tour,def=decide(s,id,s.reprise)){
  const away=s.clubs[id].players.filter(p=>tour.get(p.id)&&tour.get(p.id).back>(def??0)).length;
  return youthCandidates(s,id).slice(0,clamp(away,2,YOUTH_MAX));
 }
 // Passage de la préparation au calendrier du moteur (17 août en 2026) : le plan de toute la
 // planète est figé ; les effets tombent à la semaine de la 1re rencontre de chaque club.
 function handover(s){
  const st=s.reprise;st.season=s.season;st.plan=build(s,st);st.report=null;
  applyDue(s);
 }
 function pending(s){return active(s)&&s.reprise&&P()?.pending(s)?s.preseason:null;}
 function today(s){
  const p=pending(s);if(p)return dayOf(p.today);
  const club=dayOf(W().calendarToday(s)),off=s.phase==='ended'&&s.national?.career?.date;
  return off?Math.max(club,dayOf(off)):club;
 }

 // ------------------------------------------------------------ décisions de la préparation
 const ARRIVEE=dayOf('2026-07-13'); // premier jour d'une carrière
 // Jours dus de la saison en cours (club du manager) : programme des amicaux le jour de la reprise,
 // orientation du stage une semaine plus tard (au plus tard la veille de la 1re rencontre). Aucune
 // décision quand le staff gère la préparation (départ « veille ») ou une fois les effets appliqués.
 function dueDays(s){
  const st=s.reprise;if(!active(s)||!hasClub(s)||!st||st.auto||st.season!==s.season||s.phase==='ended')return null;
  const r=planClub(st,s.club);if(r&&r[4])return null;
  const rep=decide(s,s.club,st),first=fmDay(s,s.club);if(rep===null||first===null)return null;
  const jours={amicaux:rep,stage:Math.min(rep+WEEK,first-1)};
  // Première saison : un club déjà au travail avant l'arrivée du manager (Pro D2 : reprise le 6 juillet, arrivée le 13) lui laisse
  // ces choix le jour de son arrivée (marque repriseArrivee) ; avant, le programme était arrêté « à ta place » dès la création.
  if(s.season===1&&g.nativeAncienneRepriseArrivee!==true)for(const k of DECISION_KEYS)jours[k]=Math.min(first-1,Math.max(jours[k],ARRIVEE));
  return jours;
 }
 // Décisions attendues aujourd'hui (jour dû, pas encore prises) : arrêt de « Continuer ». Un jour déjà passé (manager arrivé
 // en cours de préparation, après un renvoi) n'est plus demandé : le moteur le refuserait, `settle` le confie au staff.
 function due(s){
  const d=dueDays(s);if(!d)return [];
  const now=today(s);return DECISION_KEYS.filter(k=>s.reprise[DECISIONS[k].field]==null&&now===d[k]);
 }
 // Prochaine décision prévisible (info-bulle de « Continuer ») : {date, detail} ou null.
 function nextDecision(s){
  const d=dueDays(s);if(!d)return null;const now=today(s);
  const open=DECISION_KEYS.filter(k=>s.reprise[DECISIONS[k].field]==null&&d[k]>now).sort((a,b)=>d[a]-d[b]);
  return open.length?{date:iso(d[open[0]]),detail:DECISIONS[open[0]].title}:null;
 }
 // Avance au-delà du jour dû sans réponse : le staff applique le choix prudent et le dit.
 function record(s,key,id,staff){
  upgrade(s.reprise);s.reprise[DECISIONS[key].field]={id,staff};
  // Seule la délégation est annoncée : le choix du manager est visible dans « La reprise ».
  if(staff&&typeof news==='function')news(`Gabi a arrêté ${key==='amicaux'?'le programme des matchs amicaux':'l’orientation du stage'} à ta place : ${DECISIONS[key].options[id].label.toLowerCase()}.`);
 }
 // ------------------------------------------------------------ éléments « À noter » (courrier de pré-saison)
 // Façon FM : des éléments informatifs arrivent en Réception le jour où ils se produisent ; « Continuer » s'arrête
 // dessus selon son flux (continuer.cjs, FLUX), sans réponse attendue. Plusieurs éléments le même jour sont
 // normaux : ils sont tous dans la Réception à l'arrêt. Identifiant « type:date[:n] », gardé dans S.reprise.notes
 // pour n'envoyer chaque élément qu'une fois. Club du manager, préparation non confiée au staff.
 const NOTE_MAX=32;
 function schedule(s){
  const st=s.reprise;if(!active(s)||!hasClub(s)||!st||st.auto||st.season!==s.season||s.phase==='ended')return [];
  const rep=decide(s,s.club,st),first=fmDay(s,s.club);if(rep===null||first===null||today(s)>first)return [];
  const out=[],tour=tourists(s),row=buildClub(s,s.club,tour,st),eve=first-1;
  const backs=new Map();
  for(const p of s.clubs[s.club].players){const t=tour.get(p.id);if(t&&t.back>rep&&t.back<first){if(!backs.has(t.back))backs.set(t.back,[]);backs.get(t.back).push(p);}}
  for(const [day,players]of backs)out.push({id:'retour:'+iso(day),kind:'retour',day,players});
  const fige=bloc(s),dates=fige?fige.matchs.map(m=>dayOf(m.date)):row?friendlyDates(row):[];
  dates.forEach((day,i)=>{if(day<eve)out.push({id:'amical:'+iso(day),kind:'amical',day,index:i,count:dates.length,row});});
  const due=dueDays(s),end=due?due.stage+4:rep+WEEK+4;
  if(end<eve)out.push({id:'stage:'+iso(end),kind:'stage',day:end});
  if(eve>rep){out.push({id:'recrutement:'+iso(eve),kind:'recrutement',day:eve});out.push({id:'veille:'+iso(eve),kind:'veille',day:eve,first});}
  return out.sort((a,b)=>a.day-b.day||a.id.localeCompare(b.id));
 }
 // Force d'un club : moyenne des 23 meilleures notes (adversaire d'amical selon le programme).
 const strength=c=>{const r=c.players.map(p=>p.rating).sort((a,b)=>b-a).slice(0,23);return r.length?r.reduce((n,x)=>n+x,0)/r.length:0;};
 function friendlyOpponent(s,note,program,season=s.season){
  const own=strength(s.clubs[s.club]),pool=s.clubs.filter(c=>c.id!==s.club&&c.players.length>=23).map(c=>({c,d:strength(c)-own}));
  const fit=program==='rodage'?pool.filter(x=>x.d<=-3):program==='releve'?pool.filter(x=>x.d>=2):pool.filter(x=>Math.abs(x.d)<3);
  const list=(fit.length?fit:pool).sort((a,b)=>Math.abs(a.d)-Math.abs(b.d)||a.c.id-b.c.id).slice(0,10);
  // Un adversaire différent à chaque amical (rang dans le programme), point de départ tiré de la saison.
  return list.length?list[(hash('amical-adversaire:'+season+':'+s.club)+note.index)%list.length]:null;
 }
 // Score d'un amical (déterministe : graine de la saison et de l'élément), partagé par le courrier et le résumé.
 function amicalScore(s,note){
  const joue=bloc(s)?.matchs.find(m=>m.date===iso(note.day));
  if(joue?.r)return feuilleScore(s,joue.dom,joue.r.nous,joue.r.eux,s.clubs[joue.adv].name,joue.r);
  return amicalScoreAncien(s,note);
 }
 function amicalScoreAncien(s,note){
  const st=s.reprise,name=s.clubs[s.club].name,program=st.program?.id||PRUDENT,opp=friendlyOpponent(s,note,program),home=program==='rodage'||program===PRUDENT&&note.index%2===0;
  const gap=opp?opp.d:0,h=k=>hash('amical-score:'+s.season+':'+note.id+':'+k);
  let us=10+h(0)%24,them=10+h(1)%24;const edge=Math.round(clamp(-gap*1.5+(home?3:-3),-18,18));if(edge>0)us+=edge;else them-=edge;
  return feuilleScore(s,home,us,them,opp?opp.c.name:'un club invité',null);
 }
 function feuilleScore(s,home,us,them,other,r){
  const name=s.clubs[s.club].name;
  return {home,us,them,other,r,score:home?`${name} ${us}-${them} ${other}`:`${other} ${them}-${us} ${name}`};
 }
 // Résumé d'un élément en quelques mots, pour l'arrêt hebdomadaire de « Continuer » (une ligne par élément).
 function noteBrief(s,note){
  if(note.kind==='retour'){const n=note.players.length,names=[...note.players].sort((a,b)=>b.rating-a.rating).slice(0,2).map(p=>p.name).join(', ');return `${n} ${n>1?'internationaux de retour':'international de retour'} (${names}${n>2?'…':''})`;}
  if(note.kind==='amical'){const r=amicalScore(s,note),n=r.r?.blesses.length||0;return `amical ${note.index+1}/${note.count} ${r.us>r.them?'gagné':r.us<r.them?'perdu':'nul'} ${r.us}-${r.them} ${r.home?'contre':'chez'} ${r.other}${n?`, ${n} blessé${n>1?'s':''}`:''}`;}
  if(note.kind==='stage')return `${DECISIONS.stage.options[s.reprise.camp?.id||PRUDENT].label.toLowerCase()} terminé`;
  if(note.kind==='recrutement'){let needs=[];try{needs=typeof recruitmentNeeds==='function'?recruitmentNeeds(JSON.parse(JSON.stringify(s.clubs[s.club]))).filter(x=>x.need).slice(0,3):[];}catch(e){needs=[];}return needs.length?'à renforcer : '+needs.map(x=>x.pos).join(', '):'effectif complet, rien d’urgent au recrutement';}
  const f=s.worldMode.fixtures.find(x=>(x.homeId===s.club||x.awayId===s.club)&&x.date===iso(note.first)),opp=f?s.clubs[f.homeId===s.club?f.awayId:f.homeId]?.name:null;
  return '1re journée demain'+(opp?(f.homeId===s.club?' : réception de ':' : déplacement à ')+opp:'');
 }
 // Résumés des éléments déjà envoyés dont la date est dans [from, to] (ISO) : {id: résumé}.
 function notesBrief(s,from,to){
  const st=s?.reprise;if(!active(s)||!st||!Array.isArray(st.notes))return {};
  const out={};for(const note of schedule(s)){const d=iso(note.day);if(d>=from&&d<=to&&st.notes.includes(note.id))out[note.id]=noteBrief(s,note);}
  return out;
 }
 function noteText(s,note){
  const st=s.reprise,club=s.clubs[s.club],name=club.name,day=d=>iso(d).slice(8,10)+'/'+iso(d).slice(5,7);
  if(note.kind==='retour'){
   const n=note.players.length,names=note.players.sort((a,b)=>b.rating-a.rating).slice(0,4).map(p=>p.name).join(', ');
   return `Retour de tournée : ${n} ${n>1?'internationaux':'international'} rejoi${n>1?'gnent':'nt'} le groupe (${names}${n>4?'…':''}). Le staff ${globalThis.nativeAnciennesGenes!==true&&n===1?'le':'les'} remet en route progressivement.`;
  }
  if(note.kind==='amical'){
   const {home,score,r}=amicalScore(s,note);
   let youths;
   if(r?.jeunes)youths=Object.entries(r.jeunes).map(([x,minutes])=>({p:academyOf(s,s.club).find(p=>p.id===x),minutes})).filter(y=>y.p);
   else{
    const m=mods(s,s.club),ids=st.youth!==null?st.youth:suggestYouth(s,s.club,tourists(s)).map(p=>p.id);
    youths=ids.map(x=>academyOf(s,s.club).find(p=>p.id===x)).filter(p=>p&&!p.injury).map(p=>({p,minutes:youthMinutes(s,p,note.day,m.youth)}));
   }
   let infirmerie;
   if(r?.jeunes){
    const blesses=r.blesses.map(b=>{const p=club.players.find(x=>x.id===b.id)||academyOf(s,s.club).find(x=>x.id===b.id);return p?`${p.name} (${b.commotion?'commotion':b.semaines+' semaine'+(b.semaines>1?'s':'')})`:null;}).filter(Boolean);
    infirmerie=blesses.length?`Blessé${blesses.length>1?'s':''} : ${blesses.join(', ')}.`:'Aucun blessé.';
   }else{
    const hurt=club.players.filter(p=>p.injury>0).length;
    infirmerie=`Infirmerie : ${hurt?hurt+' joueur'+(hurt>1?'s':'')+' indisponible'+(hurt>1?'s':''):'aucun indisponible'}.`;
   }
   return `Match amical ${note.index+1}/${note.count} : ${score}${home?' (à domicile)':' (à l’extérieur)'}. `+
    (youths.length?`Jeunes du centre : ${youths.slice(0,5).map(y=>y.p.name+' '+y.minutes+' min').join(', ')}${youths.length>5?` et ${youths.length-5} autre${youths.length>6?'s':''}`:''}. `:'')+
    infirmerie;
  }
  if(note.kind==='stage'){
   const o=DECISIONS.stage.options[st.camp?.id||PRUDENT];
   return `Fin du stage de préparation (${o.label.toLowerCase()}) : ${summary(o,0).replace(/^./,c=>c.toLowerCase())}`;
  }
  if(note.kind==='recrutement'){
   let needs=[];try{needs=typeof recruitmentNeeds==='function'?recruitmentNeeds(JSON.parse(JSON.stringify(club))).filter(x=>x.need).slice(0,3):[];}catch(e){needs=[];}
   return needs.length?`Dernier point recrutement avant la 1re journée : postes à renforcer, ${needs.map(x=>x.pos+' ('+x.reasons[0]+')').join(', ')}. Le marché reste ouvert dans Recrutement.`
    :'Dernier point recrutement avant la 1re journée : l’effectif couvre tous les postes, rien d’urgent dans Recrutement.';
  }
  const f=s.worldMode.fixtures.find(x=>(x.homeId===s.club||x.awayId===s.club)&&x.date===iso(note.first));
  const opp=f?s.clubs[f.homeId===s.club?f.awayId:f.homeId]?.name:null,top=[...club.players].sort((a,b)=>b.rating-a.rating).slice(0,23);
  const cond=Math.round(top.reduce((n,p)=>n+(p.condition??100),0)/Math.max(1,top.length)),hurt=club.players.filter(p=>p.injury>0).length;
  return `Veille de la 1re journée${opp?` : ${f.homeId===s.club?'réception de':'déplacement à'} ${opp} demain`:''}. Condition moyenne du groupe ${cond} %, ${hurt?hurt+' blessé'+(hurt>1?'s':''):'aucun blessé'}.`;
 }
 // ------------------------------------------------------------ amicaux disputés (confiés au staff)
 // Ligne d'un journal écrit avant ce lot (sans la marque amicauxJouables) : rien n'est figé, joué ni soigné.
 const jouable=s=>{const st=s?.reprise;return g.nativeAncienAmicaux!==true&&active(s)&&hasClub(s)&&!!st&&!st.auto&&st.season===s.season&&s.phase!=='ended'&&Array.isArray(st.notes)&&typeof CDEffetsSimules!=='undefined'&&typeof CDLeagueDetail!=='undefined';};
 // Amicaux figés de la saison en cours pour le club dirigé, ou null.
 const bloc=s=>{const b=jouable(s)?s.reprise.amicaux:null;return b&&b.season===s.season&&b.club===s.club?b:null;};
 // Lecture seule pour le calendrier, le Bureau et « Traitement » : amicaux figés disputés ou encore à venir, jamais
 // mêlés aux rencontres officielles (ni classement, ni statistiques, ni préparation).
 function amicauxVus(s){
  const b=active(s)&&hasClub(s)?s.reprise?.amicaux:null;
  if(!b||b.season!==s.season||b.club!==s.club)return [];
  const now=today(s);
  return b.matchs.map((m,i)=>({date:m.date,numero:i+1,total:b.matchs.length,adv:m.adv,dom:m.dom,score:m.r?[m.r.nous,m.r.eux]:null})).filter(m=>m.score||dayOf(m.date)>=now);
 }
 const youthMinutes=(s,p,day,factor)=>{const base=25+hash('amical:'+s.season+':'+p.id+':'+day)%31;return factor===1?base:Math.round(clamp(base*factor,10,80));};
 // Dates qui se disputent : celles qui ont leur courrier (jamais la veille de la 1re rencontre).
 function datesAmicaux(s){
  const first=fmDay(s,s.club);if(first===null)return [];
  const row=buildClub(s,s.club,tourists(s),s.reprise);
  return row?friendlyDates(row).filter(d=>d<first-1):[];
 }
 // Adversaire et date figés dès que le programme est arrêté. Un changement de programme ou de date de reprise ne
 // touche que les amicaux pas encore disputés. Un amical dont le courrier est déjà parti (partie en cours) garde son
 // score d'alors, sans effet sur les joueurs.
 function figer(s){
  if(!jouable(s))return null;
  const st=s.reprise,now=today(s),first=fmDay(s,s.club),old=bloc(s);
  if(first===null||now>first)return old;
  const dates=datesAmicaux(s),programme=st.program?.id||(dates.some(d=>d<=now)?PRUDENT:null);
  if(!programme)return old;
  const joues=old?old.matchs.filter(m=>m.r):[],dernier=joues.length?dayOf(joues[joues.length-1].date):-Infinity;
  const prevues=dates.filter(d=>d>dernier).slice(0,Math.max(0,4-joues.length)).map(iso);
  if(old&&old.programme===programme&&old.matchs.filter(m=>!m.r).map(m=>m.date).join()===prevues.join())return old;
  // Choix du manager repris : ceux du bloc (même programme), à leur date si elle existe encore, sinon à la date libre
  // la plus proche ; à défaut de bloc, ceux faits à l'intersaison, au même rang.
  const prevus=st.amicauxPrevus,choix={};
  if(old){if(old.programme===programme)reporter(old.matchs.filter(m=>!m.r&&m.choisi),prevues,joues.length,choix);}
  else if(prevus?.season===s.season&&prevus.programme===programme)Object.assign(choix,prevus.choix);
  const matchs=joues.slice(),pris=new Set([...Object.values(choix),...joues.filter(m=>m.choisi)].map(c=>c.adv));
  for(const date of prevues){
   const index=matchs.length,c=choix[index],libre=c?null:adversaireLibre(s,index,programme,s.season,pris);if(!c&&libre===null)continue;
   const day=dayOf(date),note={id:'amical:'+date,day,index},dom=c?c.dom:domHabituel(programme,index);
   let r=null;
   if(st.notes.includes(note.id)){const x=amicalScoreAncien(s,note);r={nous:x.us,eux:x.them,blesses:[],jeunes:null};}
   matchs.push({date,adv:c?c.adv:libre,dom,r,...(c&&!r?{choisi:{def:c.def.slice(),ecart:c.ecart,charge:c.charge}}:{})});
  }
  if(!matchs.length)return old;
  if(prevus&&prevus.season<=s.season)delete st.amicauxPrevus;
  st.amicaux={season:s.season,club:s.club,programme,matchs,joueurs:old?old.joueurs:[],soin:old?old.soin:null};
  return st.amicaux;
 }
 function reporter(anciens,dates,debut,choix){
  const poser=(m,i)=>{choix[debut+i]={adv:m.adv,dom:m.dom,...m.choisi};};
  const restants=anciens.filter(m=>{const i=dates.indexOf(m.date);if(i>=0)poser(m,i);return i<0;});
  for(const m of restants){
   const ecart=i=>Math.abs(dayOf(dates[i])-dayOf(m.date)),libres=dates.map((d,i)=>i).filter(i=>!choix[debut+i]).sort((a,b)=>ecart(a)-ecart(b));
   if(libres.length)poser(m,libres[0]);
  }
 }
 const domHabituel=(programme,index)=>programme==='rodage'||programme===PRUDENT&&index%2===0;
 // Adversaire que le jeu retient au rang donné ; `pris` (choix du manager) : jamais deux amicaux contre le même club.
 function adversaireLibre(s,index,programme,season,pris){
  let opp=null;
  for(let k=0;k<12;k++){opp=friendlyOpponent(s,{index:index+k},programme,season);if(!opp||!pris.size||!pris.has(opp.c.id))break;}
  return opp?opp.c.id:null;
 }
 // Jeunes alignés en amical : leur charge de jeunes récupère avec la semaine de pré-saison.
 function soignerJeunes(s,day){
  const b=bloc(s);if(!b||b.soin===null)return;
  semaineEte(s,{joueurs:b.joueurs.filter(id=>!s.clubs[s.club].players.some(p=>p.id===id))},day);b.soin=iso(day);
 }
 // Décisions dues puis amicaux arrivés à leur date (avance de plusieurs jours pendant l'avant-saison).
 function passerAmicaux(s){if(!jouable(s))return;upgrade(s.reprise);settle(s);jouerAmicaux(s);}
 // Reprise, lundi de la 1re journée, amicaux et stage d'un club, pour son programme de pré-saison ; null sans rencontre.
 function contextePreSaison(s,id){
  const st=s.reprise,own=id===s.club,first=fmDay(s,id),rep=decide(s,id,st);
  if(first===null||rep===null||rep>=monday(first))return null;
  const b=own?bloc(s):null;
  const amicaux=b?b.matchs.map(m=>m.date):friendlyDates({fx:{friendlies:friendliesFor((first-rep)/WEEK)},first,rep}).filter(d=>d<first-1).map(iso);
  return {rep:iso(rep),fm:iso(monday(first)),amicaux,stage:own?{date:iso(Math.min(rep+WEEK,first-1)),id:st.season===s.season&&st.camp?.id||PRUDENT}:null};
 }
 // Une semaine de récupération avant l'ouverture du calendrier (après, la séance hebdomadaire s'en charge), pour les
 // seuls joueurs alignés en amical : blessure qui se décompte, condition et charge comme une séance normale.
 function semaineEte(s,b,day){
  const club=s.clubs[s.club],centre=academyOf(s,s.club),commotion=typeof nativeSystems!=='undefined'?nativeSystems.domain('clubSupport')?.commotion:null;
  for(const id of b.joueurs){
   let p=club.players.find(x=>x.id===id);const jeune=!p;
   if(jeune)p=centre.find(x=>x.id===id);if(!p)continue;
   const blesse=p.injury>0;
   if(p.commotion?.protocole&&commotion)commotion.syncPlayer(p,iso(day));else if(blesse)p.injury-=1;
   if(jeune){const y=p.youthLoad;if(Array.isArray(y)){y[4]=Math.max(0,y[4]-18);y[5]=(p.injury|0)*7;y[9]=day;}}
   else if(s.physicalLoadVersion===1&&typeof applyPhysicalTraining==='function')applyPhysicalTraining(p,blesse?'repos':'normal');
   else p.condition=Math.min(100,(Number(p.condition)||80)+20);
  }
 }
 // Carrière à programme de pré-saison : la semaine de tout le groupe s'en charge (programme-presaison.cjs).
 function convalescence(s,jusqua){
  const b=bloc(s);if(!b||b.soin===null||s.preSaison===1)return;
  const limite=Math.min(jusqua,engineStart(s));
  while(dayOf(b.soin)+WEEK<=limite){const day=dayOf(b.soin)+WEEK;semaineEte(s,b,day);b.soin=iso(day);}
 }
 // Le match : feuille du staff (internationaux absents), score du résultat rapide, jeunes convoqués en jeu à la place
 // de titulaires, remplaçants ensuite ; puis effets communs des matchs simulés et progression des minutes jouées.
 function disputer(s,b,match){
  const st=s.reprise,club=s.clubs[s.club],day=dayOf(match.date),tour=tourists(s),home=match.dom;
  const f={id:'amical-'+match.date,date:match.date,competitionId:'amical',homeId:home?s.club:match.adv,awayId:home?match.adv:s.club};
  const res=CDLeagueDetail.amical(s,f,pid=>{const t=tour.get(pid);return !!t&&t.back>day;}),side=home?0:1,team=res.teams[side];
  const us=res.score[side],them=res.score[1-side],factor=mods(s,s.club).youth;
  const ids=st.youth!==null?st.youth:suggestYouth(s,s.club,tour).map(p=>p.id);
  const jeunes=ids.map(x=>academyOf(s,s.club).find(p=>p.id===x)).filter(p=>p&&!p.injury).slice(0,YOUTH_MAX);
  const minutes=new Map(team.starters.map(p=>[p.id,80])),libres=team.starters.slice(),feuille={};
  for(const p of jeunes){
   if(!libres.length)break;
   const i=Math.max(0,libres.findIndex(x=>x.fam===p.fam)),[sorti]=libres.splice(i,1),m=youthMinutes(s,p,day,factor);
   minutes.set(sorti.id,80-m);feuille[p.id]=m;
  }
  team.bench.slice(0,libres.length).forEach((p,i)=>{const m=20+hash('amical-banc:'+s.season+':'+p.id+':'+day)%21;minutes.set(libres[i].id,80-m);minutes.set(p.id,m);});
  const seniors=[...team.starters,...team.bench].map(p=>({p,minutes:minutes.get(p.id)||0})).filter(x=>x.minutes>0);
  const alignes=jeunes.filter(p=>feuille[p.id]).map(p=>({p,minutes:feuille[p.id]}));
  for(const {p,minutes:m} of seniors){
   if(typeof ensureDevelopment!=='function'||typeof growPlayer!=='function')break;
   ensureDevelopment(p);p.dev.minutes+=m;p.dev.careerMinutes=(p.dev.careerMinutes||0)+m;
   growPlayer(p,m/80*.12*.55*(typeof ageGrowth==='function'?ageGrowth(p):1),true);
  }
  // Jeunes du centre : aucune séance hebdomadaire ne leur rend condition et charge ; leur fatigue va dans leur charge
  // de jeunes, qui récupère jour après jour.
  const avant=alignes.map(({p})=>[p,p.condition,p.physicalLoad===undefined?undefined:{...p.physicalLoad}]);
  const blesses=CDEffetsSimules.appliquer(s,{cle:'amical|'+(s.careerVariation?.seed??s.leagueDetail?.salt??'cd')+'|'+s.season+'|'+match.date+'|'+s.club,
   clubId:s.club,rencontre:f,joueurs:[...seniors,...alignes],...(match.choisi?{intensite:match.choisi.charge}:{}),
   origine:{type:'match',fixtureId:null,opp:match.adv,oppName:s.clubs[match.adv].name,home,neutral:false,us,them,date:match.date,season:s.season,round:s.round}});
  for(const [p,condition,load] of avant){
   p.condition=condition;if(load===undefined)delete p.physicalLoad;else p.physicalLoad=load;delete p.injuryOrigin;
   const fatigue=Math.round(feuille[p.id]*18/80);
   if(!Array.isArray(p.youthLoad)||p.youthLoad.length!==10)p.youthLoad=[s.season,0,0,0,0,0,0,0,0,day];
   const y=p.youthLoad;y[4]=Math.min(100,y[4]+fatigue);y[5]=(p.injury|0)*7;y[9]=day;
  }
  match.r={nous:us,eux:them,jeunes:feuille,blesses:blesses.map(x=>{const p=club.players.find(q=>q.id===x.id);return {id:x.id,semaines:x.semaines,commotion:p?.commotion?.protocole?.date===match.date};})};
  b.joueurs=[...new Set([...b.joueurs,...seniors.map(x=>x.p.id),...alignes.map(x=>x.p.id)])];
  if(b.soin===null)b.soin=match.date;
 }
 // ------------------------------------------------------------ amical joué par le manager (lots 4 et 5)
 // Calendrier au jour le jour seulement : en cadence hebdomadaire, aucun jour ne se prête à jouer.
 const direct=s=>g.nativeAncienAmicalDirect!==true&&jouable(s)&&s.worldMode?.day!==undefined;
 // Amical du jour, pas encore disputé, qui attend le choix du manager.
 function amicalDuJour(s){
  if(!direct(s))return null;
  const b=bloc(s),first=fmDay(s,s.club);if(!b||first===null)return null;
  const now=today(s);
  return now>first?null:b.matchs.find(m=>!m.r&&dayOf(m.date)===now)||null;
 }
 // La rencontre que le moteur de match joue : celle du direct en cours, sinon celle du jour.
 function rencontre(s){
  if(!s?.reprise)return null;
  if(s.live)return s.live.worldContext?.competitionId==='amical'?s.live.worldContext:null;
  const m=amicalDuJour(s);return m?affiche(s,m):null;
 }
 // Amical de demain, pas encore disputé : sa météo est décidée et annoncée la veille (world-career.cjs fixerMeteo),
 // sur la même rencontre que celle du jour (même tirage sans aléa, même identifiant).
 function amicalVeille(s){
  if(!s?.reprise||s.live||!direct(s))return null;
  const b=bloc(s),first=fmDay(s,s.club);if(!b||first===null)return null;
  const demain=today(s)+1;if(demain>first)return null;
  const m=b.matchs.find(x=>!x.r&&dayOf(x.date)===demain);
  return m?affiche(s,m):null;
 }
 function affiche(s,m){
  const id='amical-'+m.date;
  return {id,fixtureId:id,date:m.date,competitionId:'amical',phase:'league',round:s.reprise.amicaux.matchs.indexOf(m),
   homeId:m.dom?s.club:m.adv,awayId:m.dom?m.adv:s.club,season:s.season,week:s.round,neutral:false,renvoiScoreVersion:1,
   ...(typeof bancRegime==='function'&&bancRegime()===BANC_VERSION?{bancVersion:BANC_VERSION}:{})};
 }
 // Internationaux de la tournée d'été pas encore rentrés à la date de l'amical : indisponibles pour les deux clubs.
 function absentsAmical(s,date){
  const f=rencontre(s);if(!f||f.date!==date)return [];
  const day=dayOf(date),tour=tourists(s),out=new Map();
  for(const id of [f.homeId,f.awayId])for(const p of s.clubs[id].players){
   const t=tour.get(p.id);if(!t||t.back<=day)continue;
   if(!out.has(t.nation))out.set(t.nation,{nation:t.nation,from:date,through:date,playerIds:[]});
   out.get(t.nation).playerIds.push(p.id);
  }
  return [...out.values()];
 }
 // Direct d'amical d'une sauvegarde : il doit être celui d'un amical figé, pas encore disputé, daté d'aujourd'hui.
 function liveValide(s){
  const f=s.live?.worldContext,b=s.reprise?.amicaux;
  if(f?.competitionId!=='amical'||!b||b.season!==s.season||b.club!==s.club)return false;
  const m=b.matchs.find(x=>x.date===f.date&&!x.r);
  return !!m&&f.id==='amical-'+m.date&&f.homeId===(m.dom?s.club:m.adv)&&f.awayId===(m.dom?m.adv:s.club)&&today(s)===dayOf(m.date)&&!s.worldMode.resultConfirmed;
 }
 // Clôture d'un amical joué : les effets d'un vrai match (blessures, commotion, fatigue, minutes, progression) pour le
 // club dirigé seul ; ni résultat officiel, ni sélections, ni moral, ni statistiques. Les jeunes du centre ne comptent
 // que les minutes réellement jouées.
 function clore(s){
  const l=s.live;if(!l||!liveValide(s))throw Error('Aucun match amical à valider.');
  if(!l.finished)throw Error('Termine le match avant de valider le résultat.');
  const f=l.worldContext,b=s.reprise.amicaux,match=b.matchs.find(m=>m.date===f.date&&!m.r),side=l.userSide,club=s.clubs[s.club];
  const sheet=l.sheets[side],joue=id=>Math.round(clamp(sheet.minutes[id]||0,0,80));
  const alignes=sheet.used.map(id=>club.players.find(p=>p.id===id)).filter(p=>p&&joue(p.id)>0);
  const jeunes={};for(const p of alignes)if(p.espoirLoan&&Object.keys(jeunes).length<YOUTH_MAX)jeunes[p.id]=joue(p.id);
  const avant=new Map(club.players.map(p=>[p.id,p.injury||0]));
  const matchsComptes=alignes.map(p=>[p,p.dev?.appearances??0]);
  const adverse=s.clubs[match.adv].players.map(p=>[p,JSON.stringify(p)]);
  const audits=s.v39?.audits?.slice();
  applyMatchInjuries(l);
  for(const [p,n] of matchsComptes)if(p.dev)p.dev.appearances=n;
  for(const [p,texte] of adverse){const x=JSON.parse(texte);for(const k of Object.keys(p))if(!Object.hasOwn(x,k))delete p[k];Object.assign(p,x);}
  if(audits)s.v39.audits=audits;
  const us=l.score[side],them=l.score[1-side],partis=[...alignes,...academyOf(s,s.club).filter(p=>jeunes[p.id]!==undefined)];
  const blesses=[];
  for(const p of partis){
   if(!((p.injury||0)>(avant.get(p.id)||0))||blesses.some(x=>x.id===p.id))continue;
   blesses.push({id:p.id,semaines:Math.round(clamp(p.injury,1,104)),commotion:p.commotion?.protocole?.date===match.date});
   p.injuryOrigin={type:'match',fixtureId:null,opp:match.adv,oppName:s.clubs[match.adv].name,home:match.dom,neutral:false,us,them,date:match.date,season:s.season,round:s.round};
  }
  match.r={nous:us,eux:them,jeunes,blesses:blesses.slice(0,40)};
  b.joueurs=[...new Set([...b.joueurs,...alignes.map(p=>p.id)])];
  if(b.soin===null)b.soin=match.date;
  s.lineup=[...sheet.initial];
  s.live=null;
  deliver(s);
  applyDue(s);
  return match.r;
 }

 // Amicaux arrivés à leur date (un à un, récupération entre deux), puis récupération jusqu'à aujourd'hui. Celui du jour
 // attend le manager (amicalDuJour) tant que la date n'est pas passée.
 function jouerAmicaux(s){
  const b=figer(s);if(!b||s.live&&!s.live.finished)return false;
  const now=today(s),first=fmDay(s,s.club);let joue=false;
  if(first!==null&&now<=first)for(const m of b.matchs){
   if(m.r||dayOf(m.date)>now||dayOf(m.date)===now&&direct(s))continue;
   convalescence(s,dayOf(m.date));disputer(s,b,m);joue=true;
  }
  convalescence(s,now);
  return joue;
 }
 // Amical arrivé à sa date et pas encore disputé (nouvelle saison d'un bond) : l'état de départ du club du manager,
 // dont les minutes des jeunes, attend qu'il le soit.
 function amicalAttendu(s){
  if(!jouable(s))return false;
  const now=today(s),first=fmDay(s,s.club);if(first===null||now>first)return false;
  const b=bloc(s);
  return datesAmicaux(s).some(d=>d<=now&&!s.reprise.notes.includes('amical:'+iso(d))&&!b?.matchs.some(m=>m.date===iso(d)&&m.r));
 }
 // Envoi des éléments du jour (et de ceux d'un jour passé d'un bond) : une seule fois chacun.
 function deliver(s){
  const st=s.reprise;if(!st||!Array.isArray(st.notes))return 0;
  const now=today(s);let n=0;
  for(const note of schedule(s)){
   // Amical figé pas encore disputé (match en direct en cours) : son courrier attend le résultat.
   if(note.day>now||st.notes.includes(note.id)||note.kind==='amical'&&bloc(s)?.matchs.some(m=>!m.r&&m.date===iso(note.day)))continue;
   if(typeof news==='function')news(noteText(s,note));
   st.notes.push(note.id);st.notes=st.notes.slice(-NOTE_MAX);n++;
  }
  return n;
 }
 // Lecture pour « Continuer » : éléments déjà envoyés, et prochains éléments prévus ({date, kind}).
 // Joueurs dont « Retour de tournée » annonce le retour à cette date : la fin de leur mise à disposition n'est pas redite.
 const retoursAnnonces=(s,date)=>schedule(s).filter(n=>n.kind==='retour'&&iso(n.day)===date).flatMap(n=>n.players.map(p=>p.id));
 const notesSeen=s=>active(s)&&Array.isArray(s.reprise?.notes)?s.reprise.notes.slice():[];
 function nextNotes(s){const st=s?.reprise;if(!st||!Array.isArray(st.notes))return [];const now=today(s);return schedule(s).filter(n=>n.day>now&&!st.notes.includes(n.id)).map(n=>({date:iso(n.day),kind:n.kind}));}
 function settle(s){
  const d=dueDays(s);if(!d)return false;const now=today(s);let changed=false;
  for(const k of DECISION_KEYS)if(s.reprise[DECISIONS[k].field]==null&&now>d[k]){record(s,k,PRUDENT,true);changed=true;}
  return changed;
 }

 // ------------------------------------------------------------ application des effets
 function friendlyDates(row){
  const out=[],n=row.fx.friendlies,span=row.first-row.rep;
  for(let i=0;i<n;i++){const d=row.rep+Math.round(span*(i+1)/(n+1));out.push(d+((6-new Date(d*DAY).getUTCDay()+7)%7));}
  return [...new Set(out.filter(d=>d<row.first))];
 }
 // Recette nette des amicaux du club du manager (arrondie au millier ; 0 pour le programme équilibré).
 function receiptsFor(league,friendlies,m){
  const base=RECEIPT[league]??20000;
  return Math.round(friendlies*base*m.receipts/1000)*1000;
 }
 // `reels` : minutes jouées dans les amicaux disputés (jour -> {jeune: minutes}) ; elles remplacent les minutes
 // estimées de ces dates, jamais en plus.
 function playYouth(s,id,row,ids,factor=1,reels=null){
  const joue=x=>!!reels&&[...reels.values()].some(m=>m[x]>0);
  const tous=reels?[...new Set([...[...reels.values()].flatMap(m=>Object.keys(m)),...ids])]:ids;
  let youths=tous.map(x=>academyOf(s,id).find(p=>p.id===x)).filter(p=>p&&(!p.injury||joue(p.id)));
  if(youths.length>YOUTH_MAX){const total=p=>[...reels.values()].reduce((n,m)=>n+(m[p.id]||0),0);youths=youths.slice().sort((a,b)=>total(b)-total(a)).slice(0,YOUTH_MAX);}
  const rows=[],dates=reels?[...new Set([...friendlyDates(row),...reels.keys()])]:friendlyDates(row);
  for(const p of youths){
   let minutes=0;
   for(const d of dates)minutes+=reels?.has(d)?reels.get(d)[p.id]||0:p.injury?0:youthMinutes(s,p,d,factor);
   const before=p.rating;
   if(minutes&&typeof growPlayer==='function'&&p.dev){
    p.dev.minutes+=minutes;p.dev.careerMinutes=(p.dev.careerMinutes||0)+minutes;
    const age=typeof ageGrowth==='function'?ageGrowth(p):1;
    growPlayer(p,minutes/80*.12*.55*age,true);
   }
   rows.push({id:p.id,name:p.name,pos:p.pos,age:p.age,minutes,friendlies:dates.length,gain:p.rating-before});
  }
  return rows;
 }
 // Clôture de la préparation (Léo, 29/12/2026 ; marque `moralPreparation`) : le manager garde la moitié du moral gagné ou
 // perdu depuis le début de saison (75, carrière neuve comme saison suivante) autour du niveau de reprise ; la montée reste
 // freinée près de 100. Avant la marque : le seul niveau de reprise.
 function moralGarde(avant,reprise){
  if(g.nativeAncienMoralPreparation===true||!Number.isFinite(avant))return reprise;
  return clamp(nativeSystems.domain('moralVestiaire').freine(reprise,Math.round(reprise+(avant-75)/2)),25,98);
 }
 function startState(s,r){
  const [id,,fmWeek,e10]=r,c=s.clubs[id],st=s.reprise,row=buildFromPlan(s,r);
  const fx=row.fx,m=mods(s,id);
  for(const p of c.players){
   const own=st.plan.players[p.id];
   if(!own){const load=typeof ensurePhysicalLoad==='function'?ensurePhysicalLoad(p):null;if(load)load.fatigue=clamp(Math.max(load.fatigue,fx.fatigue),0,100);}
   const gap=own?gapWith(own[1],m):fx.conditionGap;
   if(gap>0)p.condition=Math.min(p.condition,100-gap);
  }
  const morale=clamp(75+fx.morale,40,90);
  if(id===s.club){s.morale=moralGarde(s.morale,morale);if(s.v39?.version===1)s.v39.cohesion=clamp(65+Math.round(fx.automatismes/2)+m.cohesion,40,85);}
  else c.morale=morale;
  const auto=id!==s.club||st.auto;
  const ids=id===s.club&&st.youth!==null?st.youth:suggestYouth(s,id,tourists(s)).map(p=>p.id);
  const fige=id===s.club?bloc(s):null,reels=fige?new Map(fige.matchs.filter(x=>x.r?.jeunes).map(x=>[dayOf(x.date),x.r.jeunes])):null;
  const youth=playYouth(s,id,row,ids,m.youth,reels?.size?reels:null);
  if(id===s.club){
   const receipts=receiptsFor(leagueOf(s,s.club),fx.friendlies,m)+(fige?fige.matchs.reduce((n,x)=>n+(x.choisi?.ecart||0),0):0);
   if(receipts&&typeof ledgerEntry==='function')ledgerEntry(receipts>0?'Recettes des matchs amicaux':'Frais de déplacement des matchs amicaux',receipts);
   const choices=Object.fromEntries(DECISION_KEYS.map(k=>{const v=st[DECISIONS[k].field];return [k,v?{id:v.id,staff:v.staff}:null];}));
   st.report={season:s.season,date:iso(row.rep),weeks:row.weeks,friendlies:fx.friendlies,effects:fx,youth,auto,choices,receipts};
   st.history.push({season:s.season,date:iso(row.rep),weeks:row.weeks,friendlies:fx.friendlies,youth:youth.length,minutes:youth.reduce((n,y)=>n+y.minutes,0)});
   st.history=st.history.slice(-HISTORY);
   if(typeof news==='function')news(`Fin de la préparation : ${fx.friendlies} match${fx.friendlies>1?'s':''} amica${fx.friendlies>1?'ux':'l'}, ${youth.length} jeune${youth.length>1?'s':''} du centre lancé${youth.length>1?'s':''}.`);
  }
  return auto;
 }
 function buildFromPlan(s,r){
  const [id,rep]=r,first=fmDay(s,id),p=profile(s,id),weeks=(first-rep)/WEEK,e=r[3]/10;
  const tour=new Map(Object.entries(s.reprise.plan.players).map(([pid,[join]])=>[pid,{back:join}]));
  const top=[...s.clubs[id].players].sort((a,b)=>b.rating-a.rating).slice(0,15);
  const absentTop=top.filter(x=>{const t=s.reprise.plan.players[x.id];return t&&(monday(first)-t[0])/WEEK<p.ref-2;}).length;
  const fx=adjust(effectsFor(e,absentTop/15),mods(s,id));fx.friendlies=friendliesFor(weeks);
  return {id,rep,first,weeks:round1(weeks),e,fx};
 }
 function applyDue(s){
  const st=s.reprise;if(!st?.plan||st.season!==s.season)return;
  for(const r of st.plan.clubs)if(!r[4]&&r[2]<=s.round&&!(r[0]===s.club&&amicalAttendu(s))){startState(s,r);r[4]=1;}
 }
 // Condition plafonnée pendant les quatre premières semaines officielles (retard de condition,
 // décroissant), et en fin de saison pour les reprises très tôt (fraîcheur entamée).
 function capConditions(s){
  const st=s.reprise;if(!st?.plan||st.season!==s.season)return;
  for(const r of st.plan.clubs){
   if(!r[4])continue;const k=s.round-r[2];
   const c=s.clubs[r[0]],m=mods(s,r[0]),fx=adjust(effectsFor(r[3]/10,0),m);
   if(k>=0&&k<WINDOW)for(const p of c.players){
    const own=st.plan.players[p.id],gap=own?gapWith(own[1],m):fx.conditionGap;
    if(gap>0)p.condition=Math.min(p.condition,100-Math.round(gap*(1-k/WINDOW)));
   }
   // Fin de saison : à partir de la semaine 30, et au moins 24 semaines après la 1re journée du club.
   if(s.round>=Math.max(LATE_FROM,r[2]+24)&&fx.lateCondition>0)for(const p of c.players)p.condition=Math.min(p.condition,100-fx.lateCondition);
  }
 }
 function windowFactor(s,id){const r=planClub(s.reprise,id);if(!r||!r[4])return null;const k=s.round-r[2];return k>=0&&k<WINDOW?{r,k,f:1-k/WINDOW}:null;}
 function extraInjuries(l){
  const s=typeof S==='undefined'?null:S,st=s?.reprise;if(!active(s)||!st?.plan||st.season!==s.season||!l?.finished||!l.sheets)return;
  for(let side=0;side<2;side++){
   const id=l.pair[side],w=windowFactor(s,id);if(!w)continue;
   const m=mods(s,id),base=adjust(effectsFor(w.r[3]/10,0),m).injuryRisk;
   for(const pid of l.sheets[side].used||[]){
    const p=s.clubs[id].players.find(x=>x.id===pid),minutes=l.sheets[side].minutes?.[pid]||0;
    if(!p||p.injury||!minutes)continue;
    const own=st.plan.players[pid],risk=(own?clamp(own[1]/3*.4+m.risk,0,2):base)/100*w.f*minutes/80;
    if(risk>0&&unit('reprise-blessure:'+s.season+':'+s.round+':'+l.pair.join('-')+':'+pid)<risk){
     p.injury=1+hash('reprise-duree:'+s.season+':'+pid)%3;
     // Origine enregistrée sur la blessure, comme pour les autres rencontres (club-mail.cjs, installHooks).
     if(id===s.club){const fx=(s.worldMode?.fixtures||[]).find(f=>f.homeId===l.pair[0]&&f.awayId===l.pair[1]&&f.week===s.round)||null,opp=l.pair[1-side];p.injuryOrigin={type:'match',fixtureId:fx?.id??null,opp,oppName:s.clubs?.[opp]?.name||null,home:side===0,neutral:!!fx?.neutral,us:Number(l.score?.[side])||0,them:Number(l.score?.[1-side])||0,date:/^\d{4}-\d{2}-\d{2}$/.test(fx?.date||'')?fx.date:null,season:s.season??null,round:s.round??null};}
     if(id===s.club&&typeof news==='function')news(`${p.name} se blesse en début de saison, encore court physiquement : ${p.injury} semaine(s) d’indisponibilité.`);
    }
   }
  }
 }
 function scaleCollective(l){
  const s=typeof S==='undefined'?null:S;if(!active(s)||!l?.collectivePreparation?.power)return;
  l.collectivePreparation.power=l.collectivePreparation.power.map((v,side)=>{
   const w=windowFactor(s,l.pair[side]);if(!w)return v;
   const row=buildFromPlan(s,w.r);return Math.round(clamp(v*(1+row.fx.automatismes/100*w.f),.55,1)*100)/100; // bornes de la sauvegarde
  });
 }

 // ------------------------------------------------------------ commandes
 function context(s){return {season:s.season,today:iso(today(s))};}
 // Décision ouverte : pendant la préparation, puis tant que la date retenue n'est pas passée ;
 // en fin de saison, pour la saison suivante (stockée en semaines avant la 1re journée).
 function target(s){
  const st=s.reprise;if(!st||st.auto&&st.season===s.season&&s.phase!=='ended')return null;
  if(pending(s))return s.season;
  if(s.phase==='ended')return s.season+1;
  if(st.season===s.season&&st.plan){const r=planClub(st,s.club);if(r&&!r[4]&&r[1]>today(s))return s.season;}
  return null;
 }
 // Programme de pré-saison : une fois le groupe à l'entraînement, la date de reprise ne se choisit plus.
 function reprisFaite(s,t){
  if(!PS()||t!==s.season)return false;
  const rep=decide(s,s.club,s.reprise);return rep!==null&&today(s)>rep;
 }
 // Lundis proposés pour la saison visée, selon la première journée de sa division.
 function targetOptions(s,t=target(s),calendar=null,floor=today(s)){
  if(t===null)return [];
  if(t===s.season)return options(s,s.club,floor).map(d=>({day:d,weeks:(fmMonday(s,s.club)-d)/WEEK}));
  calendar??=upcomingCalendar(s);
  if(!calendar)return [];
  const {ref,fm}=calendar,out=[];
  for(let w=ref+3;w>=Math.max(2,ref-3);w--){const day=fm-w*WEEK;if(day>=floor)out.push({day,weeks:w});}
  return out;
 }
 // Si la date habituelle est déjà passée, retenir le premier lundi encore possible.
 // Une décision de la saison visée, déjà sauvegardée, garde toujours sa durée.
 function nextDefault(s,calendar){
  if(!calendar)return undefined;
  if(calendar.def.day>=today(s))return null;
  return targetOptions(s,s.season+1,calendar)[0]?.weeks;
 }
 // En quittant le jour de la reprise, ou à la bascule, le défaut devient une décision acquise.
 function retainNextDefault(s,leavingDay=false){
  const st=s?.reprise;if(!active(s)||!hasClub(s)||!st||s.phase!=='ended'||st.season===s.season+1)return;
  // Ligne d'un journal de la base (worker, rejeu) : ni date figée en quittant le jour, ni défaut acquis ;
  // une décision de la saison suivante la visait avec la date habituelle, comme dans la base.
  if(g.nativeRepriseHistorique===true){if(leavingDay)return;retarget(st,s.season+1);st.choice=null;st.youth=null;return true;}
  const calendar=upcomingCalendar(s);if(!calendar)return;
  // Une ancienne partie peut avoir déjà vécu tous les lundis sans décision explicite :
  // sa préparation suivait alors l'habitude du club. Aucun nouveau choix n'est offert.
  const choice=nextDefault(s,calendar)??null;
  const day=choice===null?calendar.def.day:calendar.fm-choice*WEEK;
  if(leavingDay&&day>today(s))return;
  retarget(st,s.season+1);st.choice=choice;st.youth=null;
  return true;
 }
 function habitualWeeks(s){
  const def=clubDefault(s,s.club);
  return def?(fmMonday(s,s.club)-def.day)/WEEK:null;
 }
 function journalChoice(s){
  if(s.reprise.choice!==null)return {repriseWeeks:s.reprise.choice};
  // En saison 1 le club peut reprendre en milieu de semaine. Garder à la fois
  // la durée exacte et le choix de l'habitude (null dans les sauvegardes).
  return {repriseWeeks:habitualWeeks(s),repriseHabitual:true};
 }
 function choose(s,payload,replay){
  const st=s.reprise;if(!active(s)||!st)throw Error('Reprise indisponible.');
  const t=target(s);if(t===null||reprisFaite(s,t))throw Error('La date de reprise ne peut plus être modifiée.');
  const habitual=payload?.habitual===true&&Object.keys(payload).length===1;
  let choice=null;
  if(replay&&Object.hasOwn(replay,'repriseWeeks')){
   const weeks=replay.repriseWeeks;
   const automatic=replay.repriseHabitual===true;
   const valid=automatic?t===s.season&&weeks===habitualWeeks(s):weeks===null||int(weeks,1,18);
   if(!valid||(!habitual&&!date(payload?.date)))throw Error('Date de reprise non proposée.');
   choice=automatic?null:weeks;
  }else if(habitual){
   if(!replay&&t!==s.season){
    const calendar=upcomingCalendar(s);
    choice=nextDefault(s,calendar);
    if(choice===undefined)throw Error('Date de reprise non proposée.');
    choice??=(calendar.fm-calendar.def.day)/WEEK;
   }else if(!replay&&clubDefault(s,s.club)?.day<today(s))throw Error('Date de reprise non proposée.');
  }else{
   const day=typeof payload?.date==='string'&&date(payload.date)?dayOf(payload.date):NaN;
   // Deux versions ont écrit la date seule. Le calcul historique est prioritaire pour
   // les dates communes. Un lundi propre au calendrier suivant l'identifie sans ambiguïté.
   let pick;
   if(replay&&t!==s.season){
    const ancien={ref:profile(s,s.club).ref,fm:fmMonday(s,s.club)+364};
    pick=targetOptions(s,t,ancien,-Infinity).find(o=>o.day===day);
   }
   pick??=targetOptions(s,t,null,replay?-Infinity:today(s)).find(o=>o.day===day);
   if(!pick)throw Error('Date de reprise non proposée.');
   const def=t===s.season?clubDefault(s,s.club):null;
   choice=def&&def.day===day?null:Number.isInteger(pick.weeks)?pick.weeks:null;
  }
  if(t!==st.season){retarget(st,t);st.youth=null;}
  st.choice=choice;
  if(t===s.season&&st.plan)replan(s);
  return {reprise:{choice:st.choice}};
 }
 function replan(s){
  const st=s.reprise,tour=tourists(s),row=buildClub(s,s.club,tour,st),i=st.plan.clubs.findIndex(r=>r[0]===s.club);
  st.plan.clubs[i]=[s.club,row.rep,weekOfDay(s,row.fm),Math.round(row.e*10),0];
  const ref=profile(s,s.club).ref;
  for(const p of s.clubs[s.club].players){const t=tour.get(p.id);if(!t)continue;const join=Math.max(row.rep,t.back),e=clamp((row.fm-join)/WEEK-ref,-4,3);st.plan.players[p.id]=[join,Math.round(clamp(3*Math.max(0,-e),0,12))];}
 }
 function youth(s,payload){
  const st=s.reprise;if(!active(s)||!st)throw Error('Reprise indisponible.');
  const t=target(s);if(t===null)throw Error('Le groupe de préparation est déjà constitué.');
  const ids=payload?.playerIds;
  if(!Array.isArray(ids)||ids.length>YOUTH_MAX||new Set(ids).size!==ids.length)throw Error(`Convoque au plus ${YOUTH_MAX} jeunes.`);
  const allowed=new Set(youthCandidates(s,s.club).map(p=>p.id));
  if(!ids.every(id=>allowed.has(id)))throw Error('Jeune non convocable (Espoirs et -18 de 17 ans, valides).');
  if(t!==st.season&&!retainNextDefault(s))throw Error('Le groupe de préparation est déjà constitué.');
  st.youth=ids.slice();return {reprise:{youth:st.youth.length}};
 }
 function advanceTo(s,payload){
  const st=pending(s);if(!st)throw Error('Aucune avant-saison en cours.');
  if(payload?.fromDate!==st.today||!['semaine','reprise','saison'].includes(payload?.until))throw Error('La date de carrière a changé.');
  const opening=engineStart(s),goal=payload.until==='saison'?opening:payload.until==='reprise'?decide(s,s.club,s.reprise):dayOf(st.today)+7;
  if(!(goal>dayOf(st.today)))throw Error('Date déjà atteinte.');
  if(P().follows(s)){P().goTo(s,goal);if(!pending(s))sync(s);}
  else if(goal>=opening){P().open(s);sync(s);}else{PS()?.vivre(s,dayOf(st.today),goal);st.today=iso(goal);}
  return {repriseAdvance:{today:pending(s)?.today??null}};
 }
 // Décision de la préparation : {decision:'amicaux'|'stage', option:<id>|'staff'} ; « staff » confie la
 // décision à Gabi (choix prudent). Modifiable jusqu'au jour dû ; en intersaison, pour la saison suivante.
 function decideCommand(s,payload){
  const st=s.reprise;if(!active(s)||!st)throw Error('Reprise indisponible.');
  if(!object(payload)||Object.keys(payload).length!==2||!Object.hasOwn(DECISIONS,payload.decision)||typeof payload.option!=='string')throw Error('Décision de préparation invalide.');
  const d=DECISIONS[payload.decision],staff=payload.option==='staff',id=staff?PRUDENT:payload.option;
  if(!Object.hasOwn(d.options,id))throw Error('Option de préparation inconnue.');
  const t=target(s),next=t!==null&&t!==s.season;
  if(next){
   if(t!==st.season&&!retainNextDefault(s))throw Error('Cette décision de préparation est déjà arrêtée.');
   st[d.field]={id,staff};return {reprise:{[payload.decision]:id}};
  }
  const days=dueDays(s);
  if(!days||today(s)>days[payload.decision])throw Error('Cette décision de préparation est déjà arrêtée.');
  record(s,payload.decision,id,staff);
  return {reprise:{[payload.decision]:id}};
 }
 // ------------------------------------------------------------ choix des adversaires amicaux
 // Ville de chaque club (latitude, longitude), dans l'ordre des identifiants du registre : trajet des amicaux.
 const LIEUX=[43.6,1.4,44.8,-0.6,46.2,-1.2,43.1,5.9,43.3,-0.4,43.5,-1.5,45.8,3.1,45.8,4.8,43.6,3.9,43.6,2.2,48.9,2.2,48.9,2.35,42.7,2.9,47.7,-2.8,
  43.3,3.2,43.5,-1.6,45.2,1.5,43.6,1.3,45.2,5.7,43.7,7.3,46.3,5.7,43.5,5.4,43.2,3.0,44.2,0.6,45.6,0.2,44.9,2.4,43.7,-1.1,44.0,1.4,47.0,3.2,44.9,4.9,
  51.4,-2.4,51.5,-2.6,50.7,-3.5,51.9,-2.2,51.45,-0.34,52.6,-1.1,55.0,-1.6,52.2,-0.9,53.5,-2.3,51.64,-0.23,
  53.3,-6.3,52.7,-8.6,54.6,-5.9,53.3,-9.0,55.9,-4.3,55.95,-3.2,51.5,-3.2,51.6,-3.0,51.6,-3.9,51.7,-4.2,45.7,12.2,44.8,10.3,
  -33.9,18.4,-25.75,28.2,-29.85,31.0,-26.2,28.05,-29.1,26.2,41.7,44.8,
  -36.85,174.76,-35.3,149.1,-37.8,175.3,-43.5,172.6,-18.1,178.4,-45.9,170.5,-41.3,174.8,-27.5,153.0,-33.9,151.2,-31.95,115.86,
  35.64,139.65,36.55,139.9,34.7,135.2,35.55,139.8,35.4,139.3,35.9,139.6,34.7,137.7,35.7,139.7,35.7,139.5,34.95,137.2,35.65,139.9,35.45,139.6,
  42.9,143.2,34.68,135.6,35.67,139.82,33.6,130.4,34.69,135.5,35.86,139.4,35.2,136.9,34.65,135.4,
  45.2,0.7,45.6,5.3,45.5,4.9,50.7,3.1,47.9,1.9,48.1,-1.7,49.4,1.1,48.9,2.23,48.7,2.3,43.9,2.15,43.9,-0.5,45.6,5.9,46.2,5.2,43.2,2.35,
  52.5,0.1,54.5,-1.2,53.8,-2.4,54.0,-0.4,53.4,-1.5,50.4,-4.1,52.4,-1.5,52.0,-0.8,52.1,-2.7,51.3,-0.8,52.95,-1.15,51.75,-1.25,53.6,-1.8,51.8,-2.3];
 const terre=id=>id>=40&&id<=43?'irlande':id>=30&&id<=49||id>=102?'bretagne':id>=52&&id<=56?'afrique':id>=68&&id<=87?'japon':
  id===62?'fidji':[59,65,66,67].includes(id)?'australie':[58,60,61,63,64].includes(id)?'zelande':'continent';
 const trajets=new Map();
 function trajet(a,b){
  const cle=a*1000+b;let t=trajets.get(cle);if(t)return t;
  const rad=x=>x*Math.PI/180,p=i=>[rad(LIEUX[2*i]??48),rad(LIEUX[2*i+1]??2)],[x,y]=p(a),[u,v]=p(b);
  const km=12742*Math.asin(Math.min(1,Math.sqrt(Math.sin((u-x)/2)**2+Math.cos(x)*Math.cos(u)*Math.sin((v-y)/2)**2))),mer=terre(a)!==terre(b);
  const mode=!mer&&km<=320?'bus':!mer&&km<=900?'train':'avion',heures=mode==='bus'?km*1.25/75:mode==='train'?km*1.2/170+.3:km/750+.6;
  t={km,mode,minutes:Math.max(15,Math.round(heures*60/(heures<1?15:5))*(heures<1?15:5))};trajets.set(cle,t);return t;
 }
 const mille=n=>Math.round(n/1000)*1000||0;
 // Barème d'un adversaire (vérité du moteur) : recette nette d'un amical et intensité pour les joueurs.
 function bareme(s,adv,dom,season,force){
  const base=RECEIPT[leagueOf(s,s.club)]??20000,d=force(adv)-force(s.club),t=trajet(s.club,adv),heures=t.minutes/60;
  const chance=.9+.2*unit('amical-affluence:'+season+':'+s.club+':'+adv);
  const recette=dom?base*.5*clamp(1+d/12,.4,1.8)*chance:-base*clamp(.06+.04*heures+(t.mode==='avion'?.1:0),.08,.8)*chance;
  const charge=1+clamp(d/8,-1,1)*.1+(dom?0:.05+.02*Math.min(8,heures));
  return {d,t,recette,charge};
 }
 const forces=s=>{const memo=new Map();return id=>{let v=memo.get(id);if(v===undefined)memo.set(id,v=strength(s.clubs[id]));return v;};};
 // Amicaux que l'écran montre et que la commande modifie : ceux de la préparation en cours, sinon (fin de saison) de
 // la suivante. Chaque ligne : {date, adv, dom, def:[adv,dom], choisi, r}.
 function planAmicaux(s){
  const st=s?.reprise;if(!active(s)||!hasClub(s)||!st)return null;
  const ligne=(date,m)=>({date,adv:m.adv,dom:m.dom,def:m.choisi?m.choisi.def:[m.adv,m.dom],choisi:!!m.choisi,r:m.r??null});
  const prevoir=(season,programme,dates,choix)=>{
   const pris=new Set(Object.values(choix).map(c=>c.adv)),out=[];
   dates.forEach((date,i)=>{const c=choix[i];
    if(c){out.push({date,adv:c.adv,dom:c.dom,def:c.def,choisi:true,r:null});return;}
    const adv=adversaireLibre(s,i,programme,season,pris);if(adv!==null)out.push(ligne(date,{adv,dom:domHabituel(programme,i)}));});
   return out.length?{season,programme,matchs:out}:null;
  };
  const t=target(s);
  if(t!==null&&t!==s.season){
   const calendar=upcomingCalendar(s);if(!calendar)return null;
   const choice=st.season===t?st.choice:nextDefault(s,calendar);if(choice===undefined)return null;
   const row=buildClub(s,s.club,tourists(s,t),{...st,season:s.season,choice,program:null,camp:null},calendar);if(!row)return null;
   const programme=st.season===t&&st.program?.id||PRUDENT,prevus=st.amicauxPrevus;
   return prevoir(t,programme,friendlyDates(row).filter(d=>d<calendar.first-1).map(iso),prevus?.season===t&&prevus.programme===programme?prevus.choix:{});
  }
  if(!jouable(s))return null;
  const b=bloc(s);
  if(b)return {season:s.season,programme:b.programme,matchs:b.matchs.map(m=>ligne(m.date,m))};
  const first=fmDay(s,s.club);if(first===null||today(s)>first)return null;
  return prevoir(s.season,st.program?.id||PRUDENT,datesAmicaux(s).map(iso),{});
 }
 // Un club est disponible s'il a repris l'entraînement et n'a pas commencé sa saison à la date de l'amical.
 function disponible(s,id,date,season){
  const reprise=clubDefault(s,id);if(!reprise||s.clubs[id].players.length<23)return false;
  const decale=(season-s.season)*364;return reprise.day+decale<=dayOf(date)-10&&fmDay(s,id)+decale>dayOf(date);
 }
 // Trois autres propositions par date, selon le programme : écart de niveau visé et terrain.
 const PLACES={rodage:[[-10,true],[-5,true],[-1,false]],equilibre:[[-6,true],[0,false],[4,false]],releve:[[1,true],[4,false],[9,false]]};
 // Quatre propositions par date : l'adversaire habituel d'abord, jamais le même club sur deux dates, et jamais un club
 // déjà joué ou choisi à une autre date (la commande le refuserait).
 function propositions(s,plan,force){
  const own=force(s.club),pris=new Set([s.club,...plan.matchs.map(m=>m.def[0])]);
  return plan.matchs.map((m,rang)=>{
   const ailleurs=new Set(plan.matchs.filter((x,i)=>i!==rang&&(x.choisi||x.r)).map(x=>x.adv));
   const out=ailleurs.has(m.def[0])?[]:[{adv:m.def[0],dom:m.def[1]}],places=PLACES[plan.programme].map(([ecart,dom],k)=>[ecart,plan.programme===PRUDENT&&k===1?!m.def[1]:dom]);
   // Adversaire habituel pris ailleurs : un quatrième club de notre niveau prend sa place.
   if(!out.length)places.unshift([0,m.def[1]]);
   if(!m.r)places.forEach(([ecart,dom])=>{
    let best=null,note=Infinity;
    for(const c of s.clubs){
     if(pris.has(c.id)||ailleurs.has(c.id)||!disponible(s,c.id,m.date,plan.season))continue;
     const n=Math.abs(force(c.id)-own-ecart)/2+trajet(s.club,c.id).km/600+2*unit('amical-proposition:'+plan.season+':'+s.club+':'+m.date+':'+c.id);
     if(n<note){note=n;best=c.id;}
    }
    if(best!==null){pris.add(best);out.push({adv:best,dom});}
   });
   if(!out.some(p=>p.adv===m.adv&&p.dom===m.dom)){if(out.length<4)out.push({adv:m.adv,dom:m.dom});else out[3]={adv:m.adv,dom:m.dom};}
   return out;
  });
 }
 // Lecture pour l'écran : estimations du staff (arrondies, erreur stable par adversaire), jamais les vraies valeurs.
 function compteRendu(s,r){
  const club=s.clubs[s.club].players,centre=academyOf(s,s.club),de=id=>club.find(p=>String(p.id)===String(id))||centre.find(p=>String(p.id)===String(id));
  const ligne=(id,plus)=>{const p=de(id);return p?[{id:p.id,name:p.name,academy:!club.includes(p),...plus}]:[];};
  return {blesses:(r.blesses||[]).flatMap(x=>ligne(x.id,{semaines:x.semaines})),jeunes:Object.entries(r.jeunes||{}).flatMap(([id,minutes])=>ligne(id,{minutes}))};
 }
 function projeterAmicaux(s){
  const plan=planAmicaux(s);if(!plan)return null;
  const force=forces(s),listes=propositions(s,plan,force),now=today(s),base=RECEIPT[leagueOf(s,s.club)]??20000;
  const option=DECISIONS.amicaux.options[plan.programme],habituel=plan.matchs.reduce((n,m)=>n+bareme(s,m.def[0],m.def[1],plan.season,force).recette,0)/plan.matchs.length;
  const erreur=(quoi,adv)=>unit('amical-estimation:'+quoi+':'+plan.season+':'+s.club+':'+adv)-.5;
  const voir=(adv,dom)=>{
   const x=bareme(s,adv,dom,plan.season,force),c=s.clubs[adv],d=x.d+2.4*erreur('niveau',adv),charge=x.charge+.06*erreur('charge',adv);
   return {adv,dom,name:c.name,league:leagueOf(s,adv),stadium:s.clubs[dom?s.club:adv].stadium??null,trip:dom?null:{mode:x.t.mode,minutes:x.t.minutes},
    level:d<=-6?-2:d<=-2.5?-1:d<2.5?0:d<6?1:2,receipts:mille(base*option.receipts+x.recette-habituel+.12*base*erreur('recette',adv+':'+dom)),fatigue:charge<1.04?0:charge<1.14?1:2};
  };
  return {season:plan.season,programme:plan.programme,matches:plan.matchs.map((m,i)=>({date:m.date,numero:i+1,total:plan.matchs.length,
   editable:!m.r&&(plan.season!==s.season||dayOf(m.date)>now),chosen:m.choisi,score:m.r?[m.r.nous,m.r.eux]:null,report:m.r?compteRendu(s,m.r):null,adv:m.adv,dom:m.dom,
   selected:voir(m.adv,m.dom),proposals:m.r?[]:listes[i].map(p=>voir(p.adv,p.dom))}))};
 }
 // {date, adv} : choisir une proposition ; {date, gabi:true} ou {gabi:true} : rendre la date (ou toutes) à Gabi.
 function amicalCommand(s,payload){
  const st=s.reprise;if(!active(s)||!st)throw Error('Reprise indisponible.');
  const cles=object(payload)?Object.keys(payload).sort().join():'';
  const choisir=cles==='adv,date'&&Number.isSafeInteger(payload.adv),rendre=cles==='date,gabi'&&payload.gabi===true,tout=cles==='gabi'&&payload.gabi===true;
  if(!choisir&&!rendre&&!tout||!tout&&!date(payload.date))throw Error('Choix d’amical invalide.');
  const libre=(plan,m)=>!m.r&&(plan.season!==s.season||dayOf(m.date)>today(s));
  let plan=planAmicaux(s);
  if(!plan)throw Error('Les amicaux ne peuvent plus être modifiés.');
  const rang=tout?-1:plan.matchs.findIndex(m=>m.date===payload.date);
  if(tout?!plan.matchs.some(m=>libre(plan,m)):rang<0||!libre(plan,plan.matchs[rang]))throw Error('Cet amical ne peut plus être modifié.');
  const force=forces(s),offre=choisir?propositions(s,plan,force)[rang].find(p=>p.adv===payload.adv):null;
  if(choisir&&(!offre||plan.matchs.some((m,i)=>i!==rang&&(m.choisi||m.r)&&m.adv===payload.adv)))throw Error('Cet adversaire n’est pas proposé à cette date.');
  // Un clic vaut aussi décision du programme affiché, tant qu'elle est attendue.
  const prochaine=plan.season!==s.season,pose=prochaine?st.season===plan.season&&st.program:st.program;
  if(!pose&&(prochaine||s.reprise&&dueDays(s)&&today(s)<=dueDays(s).amicaux))decideCommand(s,{decision:'amicaux',option:tout?'staff':plan.programme});
  const modifier=(m,i)=>{
   if(choisir){
    if(i!==rang)return null;
    if(offre.adv===m.def[0]&&offre.dom===m.def[1])return {adv:offre.adv,dom:offre.dom};
    const a=bareme(s,offre.adv,offre.dom,plan.season,force),h=bareme(s,m.def[0],m.def[1],plan.season,force);
    return {adv:offre.adv,dom:offre.dom,choisi:{def:m.def.slice(),ecart:mille(a.recette-h.recette),charge:Math.round(clamp(a.charge/h.charge,.8,1.25)*100)/100}};
   }
   return tout||i===rang?{adv:m.def[0],dom:m.def[1]}:null;
  };
  if(prochaine){
   const anciens=st.amicauxPrevus?.season===plan.season&&st.amicauxPrevus.programme===plan.programme?st.amicauxPrevus.choix:{},choix={...anciens};
   plan.matchs.forEach((m,i)=>{const x=modifier(m,i);if(!x)return;if(x.choisi)choix[i]={adv:x.adv,dom:x.dom,...x.choisi};else delete choix[i];});
   if(Object.keys(choix).length)st.amicauxPrevus={season:plan.season,programme:plan.programme,choix};else delete st.amicauxPrevus;
   return {reprise:{amicaux:plan.programme}};
  }
  const b=figer(s)??bloc(s);
  if(!b)throw Error('Les amicaux ne peuvent plus être modifiés.');
  {
   b.matchs.forEach((m,i)=>{
    if(!libre(plan,m))return;const x=modifier(ligneDe(m),i);if(!x)return;
    m.adv=x.adv;m.dom=x.dom;if(x.choisi)m.choisi=x.choisi;else delete m.choisi;
   });
   // Jamais deux amicaux contre le même club : une date laissée à Gabi cède le sien.
   const pris=new Set(b.matchs.filter(m=>m.choisi||m.r).map(m=>m.adv));
   b.matchs.forEach((m,i)=>{if(!m.choisi&&!m.r&&pris.has(m.adv))m.adv=adversaireLibre(s,i,b.programme,s.season,pris)??m.adv;if(!m.choisi&&!m.r)pris.add(m.adv);});
  }
  return {reprise:{amicaux:plan.programme}};
 }
 const ligneDe=m=>({def:m.choisi?m.choisi.def:[m.adv,m.dom]});
 function execute(command,payload,replay){
  const s=S;
  if(command==='reprise_amical')return amicalCommand(s,payload);
  if(command==='reprise_decide')return decideCommand(s,payload);
  if(command==='reprise_choose')return choose(s,payload,replay);
  if(command==='reprise_youth')return youth(s,payload);
  if(command==='reprise_advance')return advanceTo(s,payload);
  throw Error('Commande de reprise inconnue.');
 }

 // ------------------------------------------------------------ projection
 function gabi(away,size,options,def,fm,ref,finalShift){
  const share=away.length/Math.max(1,size);
  const weeks=d=>(fm-d)/WEEK;let pick=def,text='La date habituelle du club laisse une préparation équilibrée.';
  if(finalShift){
   pick=options.find(d=>weeks(d)<=ref-1)??def;text='Après une saison allée jusqu’en finale, les organismes ont besoin d’une semaine de plus : reprenons un peu plus tard.';}
  else if(share>=.2){pick=options.find(d=>weeks(d)<=ref-1)??def;text=`${away.length} internationaux rentrent de tournée plus tard : inutile de reprendre très tôt sans eux. Complétons le groupe avec des jeunes du centre, ils joueront les amicaux.`;}
  else if(share<.08){pick=options.find(d=>weeks(d)<=ref+2)??def;text='Peu d’internationaux en tournée : reprendre tôt construit les automatismes sans priver le groupe de ses cadres. Attention à la fraîcheur en fin de saison.';}
  return {date:iso(pick),weeks:weeks(pick),text};
 }
 function project(){
  const s=typeof S==='undefined'?null:S;
  if(!active(s)||!hasClub(s)||!s.reprise)return {available:false};
  const st=s.reprise,now=today(s),t=target(s),next=t!==null&&t!==s.season;
  const calendar=next?upcomingCalendar(s):null;
  if(next&&!calendar)return {available:false};
  const tour=tourists(s,t??s.season),def=calendar?.def??clubDefault(s,s.club),fm=calendar?.first??fmDay(s,s.club),fmM=calendar?.fm??fmMonday(s,s.club);
  const league=calendar?.league??leagueOf(s,s.club),ref=profileFor(league).ref;
  const mine=k=>next?(st.season===t?st[k]??null:null):st[k]??null;
  const own={...st,season:s.season,travail:undefined,choice:next&&st.season!==t?nextDefault(s,calendar):mine('choice'),program:mine('program'),camp:mine('camp')};
  const rowFor=choice=>buildClub(s,s.club,tour,{...own,choice},calendar);
  const row=own.choice===undefined?null:rowFor(own.choice),chosen=row?.rep??null;
  const describe=o=>{const row=rowFor(def?.day===o.day?null:o.weeks);return {date:iso(o.day),weeks:round1((fm-o.day)/WEEK),habitual:!next&&def?.day===o.day,friendlies:row.fx.friendlies,effects:row.fx,away:row.away};};
  const club=s.clubs[s.club],away=club.players.filter(p=>tour.get(p.id)&&tour.get(p.id).back>chosen).map(p=>{const x=tour.get(p.id);return {id:p.id,name:p.name,pos:p.pos,rating:p.rating,nation:x.nation,returnDate:iso(x.back),weeks:round1((fm-Math.max(x.back,chosen))/WEEK),status:now<x.back?'en congés · retour le '+iso(x.back):PS()&&!next&&now<x.back+g.CDPreSaisonPlan.REGLES.retour.jours?'de retour · programme allégé':'de retour'};}).sort((a,b)=>a.returnDate.localeCompare(b.returnDate)||b.rating-a.rating);
  const candidates=youthCandidates(s,s.club),suggested=suggestYouth(s,s.club,tour,next?chosen:undefined).map(p=>p.id);
  const selected=(own.season===st.season&&!next||st.season===t)&&st.youth!==null?st.youth:suggested;
  const opts=reprisFaite(s,t)?[]:targetOptions(s,t,calendar);
  return {available:true,start:st.start,season:t??st.season,nextSeason:next,today:pending(s)?.today??null,calendarToday:iso(now),auto:st.auto,editable:t!==null&&(!next||opts.length>0),
   club:{date:chosen===null?null:iso(chosen),habitual:def?iso(def.day):null,real:!!def?.real,finalShift:!!def?.finalShift,firstMatch:fm===null?null:iso(fm),reference:ref,weeks:row?.weeks??null,friendlies:row?friendlyDates(row).map(iso):[],effects:row?.fx??null},
   options:opts.map(describe),internationals:away,
   group:{total:club.players.length,atReprise:club.players.length-away.length,youth:selected.length},
   youth:{max:YOUTH_MAX,selected:selected.slice(),staff:st.youth===null,suggested,candidates:candidates.slice(0,16).map(p=>({id:p.id,name:p.name,pos:p.pos,age:p.age,rating:p.rating,potential:p.dev?.potential??null}))},
   advice:def&&opts.length?gabi(away,club.players.length,opts.map(o=>o.day),opts.some(o=>o.day===chosen)?chosen:opts[0].day,fmM,ref,def.finalShift):null,
   decisions:row&&chosen!==null?projectDecisions(s,{t,next,league,own,row,chosen,now,away:away.length,youth:selected.length}):[],
   amicaux:projeterAmicaux(s),
   due:due(s),
   report:st.report?JSON.parse(JSON.stringify(st.report)):null,history:st.history.slice()};
 }
 const signed=(n,unit='')=>(n>0?'+':'−')+String(Math.abs(n)).replace('.',',')+unit;
 // Conséquences d'une option, du point de vue du manager.
 function summary(o,receipts){
  const parts=[];
  if(o.gap)parts.push(`condition aux premiers matchs ${signed(-o.gap)}`);
  if(o.risk)parts.push(o.risk>0?'risque de blessure en hausse en début de saison':'risque de blessure en baisse en début de saison');
  if(o.fatigue)parts.push(`charge physique ${signed(o.fatigue)}`);
  if(o.auto)parts.push(`automatismes ${signed(o.auto,' %')}`);
  if(o.morale)parts.push(`moral ${signed(o.morale)}`);
  if(o.cohesion)parts.push(`cohésion du vestiaire ${signed(o.cohesion)}`);
  if(o.youth!==1)parts.push(o.youth>1?'plus de temps de jeu pour les jeunes':'moins de temps de jeu pour les jeunes');
  if(receipts)parts.push(receipts>0?`recettes ≈ ${receipts.toLocaleString('fr-FR')} €`:`frais de déplacement ≈ ${(-receipts).toLocaleString('fr-FR')} €`);
  if(!parts.length)return 'Aucun écart avec la préparation habituelle.';
  const text=parts.join(', ');return text[0].toUpperCase()+text.slice(1)+'.';
 }
 // Conseil de Gabi : situation du groupe (retard de condition, cadres absents, jeunes, trésorerie).
 function advise(s,key,base,ctx){
  if(key==='amicaux'){
   if(base.conditionGap>=6)return {option:'releve',text:'Le groupe reprend tard : il lui faut vite du rythme. Une opposition relevée l’y mettra, quitte à moins voir les jeunes.'};
   if(ctx.youth>=4||ctx.away>=6)return {option:'rodage',text:`Avec ${ctx.youth} jeune${ctx.youth>1?'s':''} du centre dans le groupe, recevons des clubs de division inférieure : ils joueront, et la billetterie rapportera un peu.`};
   if((s.clubs[s.club].cash??0)<0)return {option:'rodage',text:'La trésorerie est juste : des amicaux à domicile rapporteront un peu sans grand risque.'};
   return {option:'equilibre',text:'Des clubs de notre niveau en aller-retour : du rythme sans risque inutile.'};
  }
  if(base.conditionGap>=6)return {option:'physique',text:'Nous reprenons tard : un stage foncier rattrapera le retard de condition avant la 1re journée.'};
  if(base.automatismes<=-5)return {option:'cohesion',text:'Plusieurs cadres rejoindront le groupe tard : un stage de cohésion le soudera avant leur retour.'};
  if(base.automatismes>0)return {option:'technique',text:'Nous avons le temps : travaillons le plan de jeu, les lancements et la défense.'};
  return {option:'cohesion',text:'Un stage de cohésion soude le groupe et met tout le monde dans le bon état d’esprit.'};
 }
 function projectDecisions(s,ctx){
  const st=s.reprise,days=ctx.next?null:dueDays(s),base=effectsFor(ctx.row.e,(ctx.row.absentTop||0)/15),n=ctx.row.fx.friendlies;
  return DECISION_KEYS.map(k=>{
   const d=DECISIONS[k],dueDay=ctx.next?ctx.chosen+(k==='stage'?WEEK:0):days?.[k]??null;
   const value=ctx.own[d.field]??null,editable=ctx.next?ctx.t!==null:dueDay!==null&&ctx.now<=dueDay;
   return {key:k,title:d.title,due:dueDay===null?null:iso(dueDay),editable,selected:value?value.id:null,staff:!!value?.staff,
    pending:value===null&&editable,friendlies:n,
    options:Object.entries(d.options).map(([id,o])=>{const receipts=receiptsFor(ctx.league,n,{receipts:o.receipts});
     return {id,label:o.label,detail:o.detail,prudent:id===PRUDENT,receipts,summary:summary(o,receipts),
      effects:{conditionGap:o.gap,injuryRisk:o.risk,fatigue:o.fatigue,automatismes:o.auto,morale:o.morale,cohesion:o.cohesion,youth:o.youth}};}),
    advice:advise(s,k,base,ctx)};
  });
 }
 // Création : départ et date de reprise du club pour la saison 2026-2027 (lecture seule).
 function creation(){return {starts:STARTS.slice(),firstClubs:'2026-07-13',elite:Object.fromEntries(Object.entries(ELITE_2026))};}

 // ------------------------------------------------------------ validation
 const date=x=>typeof x==='string'&&/^\d{4}-\d{2}-\d{2}$/.test(x)&&iso(dayOf(x))===x;
 function amicauxValides(s,b){
  const texte=x=>typeof x==='string'&&x.length>0&&x.length<=180,cles=(x,k)=>object(x)&&Object.keys(x).length===k.length&&k.every(y=>Object.hasOwn(x,y));
  const resultat=r=>r===null||cles(r,['nous','eux','blesses','jeunes'])&&int(r.nous,0,300)&&int(r.eux,0,300)&&Array.isArray(r.blesses)&&r.blesses.length<=40
   &&r.blesses.every(x=>cles(x,['id','semaines','commotion'])&&texte(x.id)&&int(x.semaines,1,104)&&typeof x.commotion==='boolean')
   &&(r.jeunes===null||object(r.jeunes)&&Object.keys(r.jeunes).length<=YOUTH_MAX&&Object.entries(r.jeunes).every(([id,m])=>texte(id)&&int(m,0,80)));
  return cles(b,['season','club','programme','matchs','joueurs','soin'])&&int(b.season,1,s.season)&&int(b.club,0,s.clubs.length-1)&&Object.hasOwn(DECISIONS.amicaux.options,b.programme)
   &&Array.isArray(b.matchs)&&b.matchs.length>=1&&b.matchs.length<=4&&b.matchs.every((m,i)=>cles(m,m?.choisi===undefined?['date','adv','dom','r']:['date','adv','dom','r','choisi'])&&date(m.date)&&(i===0||b.matchs[i-1].date<m.date)&&int(m.adv,0,s.clubs.length-1)&&typeof m.dom==='boolean'&&resultat(m.r)&&(m.choisi===undefined||choixValide(s,m.choisi,['def','ecart','charge'])))
   &&Array.isArray(b.joueurs)&&b.joueurs.length<=200&&b.joueurs.every(texte)&&(b.soin===null||date(b.soin));
 }
 function choixValide(s,c,k){
  const club=x=>int(x,0,s.clubs.length-1);
  return object(c)&&Object.keys(c).length===k.length&&k.every(y=>Object.hasOwn(c,y))&&Array.isArray(c.def)&&c.def.length===2&&club(c.def[0])&&typeof c.def[1]==='boolean'
   &&int(c.ecart,-1000000,1000000)&&Number.isFinite(c.charge)&&c.charge>=.8&&c.charge<=1.25&&(!k.includes('adv')||club(c.adv)&&typeof c.dom==='boolean');
 }
 function prevusValides(s,p){
  return object(p)&&Object.keys(p).length===3&&int(p.season,1,s.season+1)&&Object.hasOwn(DECISIONS.amicaux.options,p.programme)&&object(p.choix)
   &&Object.entries(p.choix).every(([i,c])=>/^[0-3]$/.test(i)&&choixValide(s,c,['adv','dom','def','ecart','charge']));
 }
 function validate(s){
  const st=s?.reprise;if(st===undefined)return true;
  const fail=m=>{throw Error('Reprise : '+m+'.');},check=(ok,m)=>{if(!ok)fail(m);};
  // 9 clés avant les décisions de la préparation (16/11/2026), 12 depuis (décisions et éléments « À noter »).
  // Amicaux figés (07/12/2026) : clé `amicaux` en plus des 12, absente tant qu'aucun programme n'est figé.
  const fige=object(st)&&Object.hasOwn(st,'amicaux'),prevus=object(st)&&Object.hasOwn(st,'amicauxPrevus'),travail=object(st)&&Object.hasOwn(st,'travail'),n=object(st)?Object.keys(st).length-(fige?1:0)-(prevus?1:0)-(travail?1:0):0;
  // Travail de pré-saison face au programme du staff (25/12/2026), absent tant que le manager suit le staff.
  if(travail){const w=st.travail;check(n===12&&object(w)&&Object.keys(w).length===3&&int(w.season,1,s.season)&&[w.physique,w.jeu].every(x=>Number.isFinite(x)&&Math.abs(x)<=60),'travail de pré-saison invalide');}
  if(prevus)check(n===12&&prevusValides(s,st.amicauxPrevus),'amicaux prévus invalides');
  if(fige)check(n===12&&amicauxValides(s,st.amicaux),'amicaux invalides');
  check(n===9&&st.program===undefined&&st.camp===undefined&&st.notes===undefined||n===12&&Array.isArray(st.notes)&&st.notes.length<=NOTE_MAX&&st.notes.every(x=>typeof x==='string'&&/^(retour|amical|stage|recrutement|veille):\d{4}-\d{2}-\d{2}$/.test(x))&&DECISION_KEYS.every(k=>{const v=st[DECISIONS[k].field];return v===null||object(v)&&Object.keys(v).length===2&&typeof v.id==='string'&&Object.hasOwn(DECISIONS[k].options,v.id)&&typeof v.staff==='boolean';}),'décisions de préparation invalides');
  check(object(st)&&st.version===1&&STARTS.includes(st.start)&&(int(st.season,1,s.season)||s.phase==='ended'&&st.season===s.season+1)&&typeof st.auto==='boolean','état invalide');
  check(st.plan!==null||st.season===s.season&&s.round===0,'plan de reprise absent');
  check(st.choice===null||int(st.choice,1,18),'date choisie invalide');
  check(st.youth===null||Array.isArray(st.youth)&&st.youth.length<=YOUTH_MAX&&st.youth.every(x=>typeof x==='string'&&x.length<=180)&&new Set(st.youth).size===st.youth.length,'jeunes convoqués invalides');
  check(Array.isArray(st.history)&&st.history.length<=HISTORY&&st.history.every(h=>object(h)&&int(h.season,1,s.season)&&date(h.date)&&Number.isFinite(h.weeks)&&int(h.friendlies,0,4)&&int(h.youth,0,YOUTH_MAX)&&int(h.minutes,0,10000)),'historique invalide');
  check(st.report===null||object(st.report)&&int(st.report.season,1,s.season),'bilan invalide');
  if(st.plan!==null){
   check(object(st.plan)&&Object.keys(st.plan).length===2&&Array.isArray(st.plan.clubs)&&st.plan.clubs.length<=s.clubs.length&&object(st.plan.players),'plan invalide');
   const seen=new Set();
   for(const r of st.plan.clubs){check(Array.isArray(r)&&r.length===5&&int(r[0],0,s.clubs.length-1)&&!seen.has(r[0])&&Number.isSafeInteger(r[1])&&int(r[2],-60,60)&&int(r[3],-40,30)&&(r[4]===0||r[4]===1),'ligne de club invalide');seen.add(r[0]);}
   for(const [id,v]of Object.entries(st.plan.players))check(id.length<=180&&Array.isArray(v)&&v.length===2&&Number.isSafeInteger(v[0])&&int(v[1],0,12),'retour d’international invalide');
  }
  return true;
 }

 // ------------------------------------------------------------ branchements
 let installed=false;
 function installHooks(){
  if(installed)return true;installed=true;
  const wrap=(name,after,before)=>{const original=g[name];if(typeof original!=='function')return;const wrapped=function(){if(before)before.apply(this,arguments);const result=original.apply(this,arguments);after.apply(this,[result,...arguments]);return result;};Object.assign(wrapped,original);g[name]=wrapped;};
  const live=()=>{const s=typeof S==='undefined'?null:S;return active(s)&&s.reprise?s:null;};
  wrap('trainWeek',()=>{const s=live();if(s){sync(s);capConditions(s);}},()=>{const s=live();if(s&&jouable(s)){upgrade(s.reprise);settle(s);jouerAmicaux(s);}});
  wrap('finishRound',()=>{const s=live();if(s&&s.phase!=='ended'){sync(s);applyDue(s);capConditions(s);}});
  wrap('applyMatchInjuries',(result,l)=>extraInjuries(l),null);
  wrap('initializeCollectivePreparation',(result,l)=>scaleCollective(l));
  // Nouvelle saison : la décision prise en fin de saison s'applique, sinon la date habituelle.
  // Jour des sélections au clic (14/12/2026) : « Nouvelle saison » s'ouvre au jour de la reprise du club (jourOuverture) et
  // la sélection continue son été en parallèle, au même jour : l'été du club commence ce jour-là, jamais avant.
  // Jeunes partis à la clôture (academy.cjs) : lettre datée du jour où la nouvelle saison s'ouvre.
  const departsDuCentre=()=>{if(typeof S!=='undefined'&&S&&typeof CDNativeAcademy!=='undefined')CDNativeAcademy.annoncerDeparts?.(S);};
  let jourDuClic=null;
  wrap('advanceSeason',()=>{const s=live();const plancher=jourDuClic;jourDuClic=null;if(!s){departsDuCentre();return;}const st=s.reprise;
   const keep=st.season===s.season;st.season=s.season;st.auto=false;if(!keep){st.choice=null;st.youth=null;st.program=null;st.camp=null;}if(Array.isArray(st.notes))st.notes=[];
   if(!ete(s,plancher)){PS()?.ouvrirEte(s,engineStart(s)-8*WEEK,engineStart(s));handover(s);}departsDuCentre();},()=>{const s=live();jourDuClic=s&&g.nativeAncienRepriseOuvre!==true&&s.phase==='ended'&&typeof s.national?.career?.date==='string'?dayOf(s.national.career.date):null;retainNextDefault(s);});
  return true;
 }
 // Dès la saison 2 : l'été vécu jour par jour, de la reprise du club à l'ouverture du calendrier, quand un amical tombe
 // avant elle. Le plan de la saison se fige à l'ouverture, comme en saison 1 (sync).
 // `plancher` : jour des sélections au clic. Elles gardent leur été en parallèle (CDPreseason.summer, `suit`) : l'été du club
 // commence à la reprise, au plus tôt ce jour-là (ancienne sauvegarde déjà passée la reprise : jamais de recul), et il est
 // vécu même sans amical tant que les sélections n'ont pas rejoint l'ouverture. Ligne de journal sans la marque
 // `repriseOuvre` (plancher null) : comme avant.
 function ete(s,plancher=null){
  if(g.nativeAncienAmicalDirect===true||g.nativeAncienAmicaux===true||!active(s)||!hasClub(s)||s.worldMode?.day===undefined||typeof CDPreseason==='undefined')return false;
  const opening=engineStart(s),repriseClub=decide(s,s.club,s.reprise);
  if(repriseClub===null)return false;
  const rep=plancher===null?repriseClub:Math.max(repriseClub,plancher),suit=plancher!==null&&plancher<opening;
  if(rep>=opening||!(suit||datesAmicaux(s).some(d=>d<opening)))return false;
  s.reprise.plan=null;s.reprise.report=null;
  CDPreseason.summer(s,iso(rep),suit);
  PS()?.ouvrirEte(s,Math.min(rep,opening-8*WEEK),rep);
  return true;
 }
 // Jour où « Nouvelle saison » s'ouvre à l'intersaison : la reprise du club pour la saison suivante (date choisie, sinon
 // habituelle ou premier lundi encore possible, comme retainNextDefault), au plus tard l'ouverture du calendrier. null :
 // pas de club dirigé, pas d'été à vivre ou ligne de journal d'avant (ouverture du calendrier, comme avant).
 function jourOuverture(s){
  const st=s?.reprise;
  if(g.nativeAncienRepriseOuvre===true||g.nativeAncienAmicalDirect===true||g.nativeAncienAmicaux===true||!active(s)||!hasClub(s)||!st||s.phase!=='ended'||s.worldMode?.day===undefined||typeof CDPreseason==='undefined')return null;
  const calendar=upcomingCalendar(s);if(!calendar)return null;
  const choice=st.season===s.season+1&&st.choice!==null?st.choice:nextDefault(s,calendar)??null;
  const day=choice===null?calendar.def.day:calendar.fm-choice*WEEK;
  return Math.min(day,engineStart({...s,season:s.season+1}));
 }
 // Internationaux du club encore en tournée ou en congés à la date de la carrière : même liste et mêmes dates
 // de retour que le panneau « La reprise » ; le panneau « Absences internationales » de la Préparation les lit ici.
 function absentees(s){
  if(!active(s)||!s.reprise||!s.clubs?.[s.club])return [];
  const now=today(s),season=target(s)??s.season,tour=tourists(s,season);
  return s.clubs[s.club].players.filter(p=>tour.get(p.id)&&tour.get(p.id).back>now).map(p=>{const x=tour.get(p.id);
   return {id:p.id,name:p.name,pos:p.pos,nation:x.nation,from:iso(dayOf(year(season)+'-'+(NC.has(x.nation)?'07-04':'06-27'))),through:iso(x.back-1),returnDate:iso(x.back)};
  }).sort((a,b)=>a.returnDate.localeCompare(b.returnDate)||(a.id<b.id?-1:1));
 }
 const api=Object.freeze({retoursAnnonces,create,sync,pending,today,project,absentees,oublierTournee,validate,creation,preview,handover,retainNextDefault,jourOuverture:s=>{const d=jourOuverture(s);return d===null?null:iso(d);},journalChoice,tourists,clubDefault,options,effectsFor,STARTS,due,nextDecision,notesSeen,nextNotes,notesBrief,amicauxVus,rencontre,amicalDuJour,amicalVeille,absentsAmical,liveValide,clore,ouverture:engineStart,contextePreSaison,passerAmicaux,soignerJeunes});
 g.CDReprise=api;
 return {project,validate,execute,installHooks,create,sync,pending,creation};
}
module.exports={files,commands,factory,STARTS};
