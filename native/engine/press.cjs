'use strict';
const files=Object.freeze(['press-relations.js','press-question-bank.js','media-evidence-v60.js','media-native-adapter-v60.js','media-world-v60.js','press-conference-interactive.js']);
const commands=Object.freeze(['press_conference','press_delegate','press_policy']);
function factory(){
 const copy=x=>JSON.parse(JSON.stringify(x)),obj=x=>!!x&&typeof x==='object'&&!Array.isArray(x),int=(x,a,b)=>Number.isInteger(x)&&x>=a&&x<=b,num=(x,a,b)=>Number.isFinite(x)&&x>=a&&x<=b;
 const check=(ok,message='État de presse invalide.')=>{if(!ok)throw Error(message);};
 const world=s=>typeof CDWorldCareer!=='undefined'&&CDWorldCareer.active(s);
 const weekOf=s=>s.franceMode?.version===1?s.franceMode.week:s.round;
 const maxWeek=s=>world(s)?CDWorldCareer.sizing(s).maxRound:s.franceMode?.version===1?34:26;
 // Calendrier de presse façon FM (décision de Léo, 18/11/2026) : plus de conférence chaque lundi. Une rentrée la semaine
 // du 1er match officiel ; un avant-match pour les seules affiches (derby, gros adversaire, phase finale, coupe
 // d'Europe), à l'avant-veille ou la veille ; un après-match court après chaque match officiel, ouvert dès la
 // validation du résultat ; des conférences d'événement (recrue signée, rumeur de départ) ; le bilan de saison.
 // L'après-match occupe un créneau à part (slot 'apres') : il partage la semaine d'un éventuel avant-match.
 const afterMatch=s=>!!s?.live?.finished&&s.worldMode?.resultConfirmed===true;
 const slotOf=x=>x?.slot==='apres'?'apres':null;
 const context=s=>s?{season:s.season,week:weekOf(s),club:s.club,...(afterMatch(s)?{slot:'apres'}:{})}:null;
 const invitationId=c=>'press-v1:'+c.season+':'+c.week+':'+c.club+(slotOf(c)?':apres':'');
 const invitationLimit=80;
 // « weekly » reste lisible pour les carrières commencées avant le 18/11/2026 ; il n'est plus créé.
 const invitationKinds=['arrival','weekly','knockout','season_review','prematch','postmatch','recrue','rumeur'];
 const baseThemes={arrival:['carriere','recrutement','joueurs','direction','supporters'],knockout:['phase_finale','avant_match'],season_review:['classement','carriere','supporters'],recrue:['recrutement','joueurs','contrats'],rumeur:['contrats','joueurs','carriere']};
 const requiredReason='La conférence de presse t’attend en Réception, avant de poursuivre.';
 const mandatory=()=>typeof nativeMandatoryPress!=='undefined'&&nativeMandatoryPress;
 // Promesses publiques (press-promises.cjs) : la question d'objectif s'ajoute à une conférence tenue en personne.
 const promises=()=>typeof nativeSystems!=='undefined'?nativeSystems.domain('pressPromises'):null;
 // Conférence courte (façon FM) : 2 ou 3 questions pour un après-match ou un événement, 3 au plus pour une ancienne
 // conférence de la semaine, 4 pour un grand moment (arrivée ou rentrée, affiche, phase finale, bilan, crise). Jusqu'au
 // 29/11/2026, une conférence ordinaire pouvait être confiée à l'adjoint (Gabi), à la demande ou par le réglage
 // « Conférences ordinaires » ; depuis le 30/11/2026 la conférence convoquée est toujours tenue par le manager.
 // pressDelegation (version, ancien réglage, conférences déjà déléguées) reste lu et validé pour les anciennes carrières.
 const ORDINARY_MAX=3,MAJOR_COUNT=4,delegationLimit=60,POLICIES=['moi','adjoint'];
 const delegationCost=Object.freeze({mediaTrust:-2,relation:-1});
 // Accord des textes pour une manager (accordManager, accordTexte : native-systems.cjs).
 const inPerson=()=>typeof accordManager==='function'?accordManager('La presse attend le manager en personne.','La presse attend la manager en personne.'):'La presse attend le manager en personne.';
 const accorderQuestion=q=>typeof accordTexte==='function'?{...q,question:accordTexte(q.question),answers:q.answers.map(a=>({...a,text:accordTexte(a.text)}))}:q;
 const sameContext=(a,b)=>!!a&&!!b&&a.season===b.season&&a.week===b.week&&a.club===b.club&&slotOf(a)===slotOf(b);
 const delegatedAt=(s,c)=>(s.pressDelegation?.delegated||[]).some(d=>sameContext(d,c));
 const ownId=s=>s.clubs?.[s.club]?.id??s.club;
 const top15=c=>{const r=(c?.players||[]).map(p=>p.rating||0).sort((a,b)=>b-a).slice(0,15);return r.length?r.reduce((a,b)=>a+b,0)/r.length:0;};
 const passeOf=s=>s?.passeManager&&typeof nativeSystems!=='undefined'?nativeSystems.domain('passeManager'):null;
 function weekFixture(s){
  if(s.phase==='ended'||!world(s))return null;
  const f=CDWorldCareer.userFixture?.(s);return f&&f.week===s.round?f:null;
 }
 const opponentOf=(s,f)=>{const own=ownId(s),other=[f.homeId,f.awayId].find(id=>id!==own&&id!==s.club);return other===undefined?null:other;};
 const derbyAgainst=(s,rival)=>{
  if(rival===null||rival===undefined)return false;
  const own=ownId(s),pair=[own,rival].sort((a,b)=>a<b?-1:a>b?1:0),tension=s.interclubWorld?.pairs?.[pair[0]+':'+pair[1]]?.tension;
  return typeof isDerby==='function'?!!isDerby(s,own,rival):Number.isFinite(tension)&&tension>=60;
 };
 // Top 3 du championnat : le classement dès que le club a joué 3 matchs de championnat, les effectifs avant.
 function top3(s,leagueId,members){
  const played=(Array.isArray(s.history)?s.history:[]).filter(m=>(m.season??s.season)===s.season&&m.competitionId===leagueId&&Array.isArray(m.pair)&&m.pair.includes(s.club)).length;
  if(played>=3){try{const rows=CDWorldCareer.ranked(s,leagueId);if(Array.isArray(rows)&&rows.length)return rows.slice(0,3).map(r=>r.id);}catch(e){}}
  return members.map(id=>({id,v:top15(s.clubs[id])})).sort((a,b)=>b.v-a.v).slice(0,3).map(x=>x.id);
 }
 // Affiche de la semaine : phase finale, coupe d'Europe, derby, ou gros adversaire (règle choisie par Léo le 18/11/2026 :
 // adversaire dans le top 3 du championnat, et pas nettement plus faible que nous — moyenne des 15 meilleures notes
 // au plus 2 points sous la nôtre). Les chocs entre cadors comptent, comme les déplacements d'un petit chez un cador.
 function affiche(s){
  const f=weekFixture(s);if(!f)return null;
  const rival=opponentOf(s,f),name=s.clubs?.[rival]?.name||'ton adversaire';
  if(!['league','pool'].includes(f.phase))return {kind:'finale',fixture:f,rival,name};
  if(['champions','challenge'].includes(f.competitionId))return {kind:'europe',fixture:f,rival,name};
  if(derbyAgainst(s,rival))return {kind:'derby',fixture:f,rival,name};
  const members=s.worldMode?.leagues?.[f.competitionId]?.members;
  if(Array.isArray(members)&&members.includes(rival)&&top3(s,f.competitionId,members).includes(rival)&&top15(s.clubs[rival])>=top15(s.clubs[s.club])-2)return {kind:'gros',fixture:f,rival,name};
  return null;
 }
 const daysToFixture=(s,f)=>s.worldMode?.day===undefined?0:Math.round((Date.parse(f.date)-Date.parse(CDWorldCareer.calendarToday(s)))/86400000);
 // Résultat du match qui vient d'être validé (créneau après-match) : score vu du club, adversaire, domicile.
 function liveResult(s){
  if(!afterMatch(s))return null;const f=weekFixture(s),score=s.live?.score;
  if(!f||!Array.isArray(score)||score.length!==2)return null;
  const home=f.homeId===ownId(s)||f.homeId===s.club,i=home?0:1,tries=Array.isArray(s.live.tries)?s.live.tries:[0,0];
  return {for:score[i],against:score[1-i],triesFor:tries[i]||0,triesAgainst:tries[1-i]||0,home,rival:opponentOf(s,f),fixture:f};
 }
 // Série en cours (résultats enregistrés de la saison, puis le match qui vient d'être validé) : négatif = défaites.
 function streak(s){
  const own=s.club,results=(Array.isArray(s.history)?s.history:[]).filter(m=>m&&(m.season??s.season)===s.season&&Array.isArray(m.pair)&&m.pair.includes(own)&&Array.isArray(m.score)).map(m=>{const i=m.pair.indexOf(own);return Math.sign(m.score[i]-m.score[1-i]);});
  const r=liveResult(s);if(r)results.push(Math.sign(r.for-r.against));
  let n=0;const last=results[results.length-1];if(!last)return 0;
  for(let i=results.length-1;i>=0&&results[i]===last;i--)n++;return n*last;
 }
 // Sujets de la banque qui collent au match : une victoire à l'extérieur n'est pas commentée comme un succès à domicile.
 function postmatchPlan(s){
  const r=liveResult(s);if(!r)return {themes:['attaque','defense','discipline'],subjects:null};
  const gap=r.for-r.against,favori=top15(s.clubs[r.rival])>=top15(s.clubs[s.club])+2,run=streak(s);
  if(gap>0){
   const subjects=[...(r.triesFor>=4&&r.triesFor-r.triesAgainst>=3?['bonus offensif']:[]),...(gap<=7?['succès arraché en fin de match']:[]),...(favori?['succès contre un favori']:[]),...(!r.home?['victoire à l’extérieur',"victoire à l'extérieur"]:[])];
   return {themes:['victoire',...(run>=3?['serie']:[]),'attaque','defense'],subjects:{victoire:subjects,serie:['enchaînement de succès','risque de relâchement']}};
  }
  if(gap<0){
   const subjects=[...(r.home?['défaite à domicile']:[]),...(-gap>=15?['écart au score']:[]),...(-gap<=7?['fin de match ratée']:[]),...(r.against>=30?['problèmes en défense']:[]),...(r.for<=12?['manque de réalisme']:[])];
   return {themes:[...(run<=-3?['crise']:[]),'defaite','defense','attaque'],subjects:{defaite:subjects.length?subjects:['écart au score','fin de match ratée'],crise:['troisième revers consécutif','confiance du vestiaire','pression de la direction']}};
  }
  return {themes:['attaque','defense','discipline'],subjects:null};
 }
 function plan(s,invitation){
  const kind=invitation?.kind;
  if(kind==='postmatch')return postmatchPlan(s);
  if(kind==='prematch'){const a=affiche(s);return {themes:[...(a?.kind==='derby'?['derby']:[]),'avant_match',...(a?.kind==='europe'||a?.kind==='gros'?['classement']:['supporters'])],subjects:null};}
  if(kind==='weekly')return {themes:undefined,subjects:null};
  return {themes:baseThemes[kind],subjects:null};
 }
 const extraOf=(s,invitation)=>{const p=plan(s,invitation);return {derby:moment(s,invitation)?.kind==='derby',slot:slotOf(invitation?.context??context(s)),...(p.subjects?{subjects:p.subjects}:{})};};
 const prepareBase=(s,invitation,count)=>{const p=plan(s,invitation);return CDV60RichPress.prepare(s,p.themes,count,slotOf(invitation?.context??(afterMatch(s)?{slot:'apres'}:null)),p.subjects);};
 // Grand moment : conférence obligatoire en personne et plus longue.
 function moment(s,invitation){
  if(!invitation)return null;
  const facts=conferenceFacts(s);
  if(invitation.kind==='arrival')return (s.pressConference?.history||[]).some(h=>h.club===s.club&&(h.season<s.season))?{kind:'rentree',label:'Conférence de rentrée'}:{kind:'arrivee',label:'Arrivée au club'};
  if(invitation.kind==='season_review')return {kind:'bilan',label:'Bilan de la saison'};
  if(invitation.kind==='knockout')return {kind:'finale',label:facts.fixture?.stage?'Phase finale : '+facts.fixture.stage+' face à '+facts.fixture.opponent:'Phase finale'};
  if(invitation.kind==='prematch'){
   const a=affiche(s);if(!a)return {kind:'affiche',label:'Avant-match'};
   if(a.kind==='derby')return {kind:'derby',label:'Derby face à '+a.name};
   if(a.kind==='europe')return {kind:'europe',label:'Coupe d’Europe face à '+a.name};
   if(a.kind==='finale')return {kind:'finale',label:'Phase finale face à '+a.name};
   return {kind:'affiche',label:'Affiche face à '+a.name};
  }
  if(invitation.kind==='postmatch'){
   if(streak(s)<=-3)return {kind:'crise',label:'Série de défaites'};
   if((s.trust??50)<35||(s.pressRelations?.boardPressure??0)>=75)return {kind:'crise',label:'Climat de crise'};
   return null;
  }
  if(invitation.kind==='weekly'){
   const rival=nextOpponentId(s);
   if(rival!==null&&derbyAgainst(s,rival))return {kind:'derby',label:'Derby face à '+(facts.fixture?.opponent||'ton rival')};
   if((s.trust??50)<35||(s.pressRelations?.boardPressure??0)>=75)return {kind:'crise',label:'Climat de crise'};
  }
  return null;
 }
 function nextOpponentId(s){
  if(s.phase==='ended'||!world(s))return null;
  const f=CDWorldCareer.userFixture?.(s);if(!f)return null;
  const other=opponentOf(s,f);
  return other===null?null:(s.clubs?.[other]?.id??other);
 }
 const questionCount=(s,invitation)=>{
  if(!invitation)return undefined;
  if(moment(s,invitation))return MAJOR_COUNT;
  if(['postmatch','recrue','rumeur'].includes(invitation.kind))return 2+((weekOf(s)+s.season)%2);
  return Math.min(ORDINARY_MAX,2+((weekOf(s)+s.season)%3));
 };
 const archivedFor=(h,c)=>h.season===c.season&&h.week===c.week&&(h.club===undefined||h.club===c.club)&&slotOf(h)===slotOf(c);
 function recorded(s,c){
  const history=s.pressConference?.history;
  return Array.isArray(history)&&history.some(h=>archivedFor(h,c));
 }
 function invitationStatus(s,entry){
  if(entry.status!=='pending')return entry.status;
  if(recorded(s,entry.context))return 'published';
  return entry.id===invitationId(context(s))?'pending':'expired';
 }
 const pendingInvitation=s=>s?.pressInvitations?.entries.find(i=>invitationStatus(s,i)==='pending');
 const heldThisSeason=s=>(s.pressConference?.history||[]).some(h=>h.season===s.season&&h.club===s.club);
 const playedThisSeason=s=>(Array.isArray(s.history)?s.history:[]).some(m=>(m.season??s.season)===s.season&&Array.isArray(m.pair)&&m.pair.includes(s.club));
 // Recrue marquante arrivée cette semaine dans l'effectif (signature ou prêt, pas une promotion du centre de formation) :
 // un des dix meilleurs joueurs du groupe.
 const freshSigning=s=>{const players=s.clubs?.[s.club]?.players||[],top=[...players].sort((a,b)=>(b.rating||0)-(a.rating||0)).slice(0,10);
  return top.some(p=>p.joinedSeason===s.season&&p.joinedRound===s.round&&!p.academy&&p.trainingOrigin?.clubId!==ownId(s));};
 // Rumeur de départ : le vendredi, dès la 5e semaine, un des 8 meilleurs joueurs en fin de contrat (comme la rumeur du
 // courrier du club) ; une seule conférence de ce type par saison.
 const expiringStar=s=>[...(s.clubs?.[s.club]?.players||[])].sort((a,b)=>(b.rating||0)-(a.rating||0)).slice(0,8).find(p=>p.contractEnd===s.season&&!(typeof pretEntrantEst==='function'&&pretEntrantEst(p.id))&&!(p.joinedSeason===s.season&&s.round-p.joinedRound<4));
 function rumour(s){
  if(s.worldMode?.day===undefined||!(s.round>=4))return false;
  if(new Date(CDWorldCareer.calendarToday(s)+'T00:00:00Z').getUTCDay()!==5)return false;
  if((s.pressInvitations?.entries||[]).some(e=>e.kind==='rumeur'&&e.context.season===s.season&&e.context.club===s.club))return false;
  return !!expiringStar(s);
 }
 // Conférence obligatoire « de temps en temps » (décision de Léo, 30/11/2026) : elle arrive par un courrier et arrête
 // « Continuer » jusqu'aux réponses, sans délégation. Pour ne pas en avoir à chaque match, seuls l'arrivée (ou la
 // rentrée), le derby, les demi-finales et finales et le bilan de saison sont toujours convoqués ; une conférence
 // ordinaire (autre affiche ou tour de phase finale, après-match marquant, recrue marquante, rumeur) exige un vrai
 // événement, un écart irrégulier de 3 à 5 semaines depuis la précédente (déterministe : club, saison, rang de la
 // conférence dans la saison) et n'est jamais placée dans les deux semaines qui précèdent un derby, une demi-finale ou
 // une finale, ni la semaine qui précède la fin du championnat ou un tour de phase finale pas encore tiré.
 const PRESS_GAP_MIN=3,PRESS_GAP_MAX=5,MAJOR_STAGES=['semi','final'];
 const hash32=t=>{let h=2166136261;for(const ch of String(t)){h^=ch.charCodeAt(0);h=Math.imul(h,16777619);}return h>>>0;};
 const seasonEntries=s=>(s.pressInvitations?.entries||[]).filter(e=>e.context.season===s.season&&e.context.club===s.club);
 function lastPressWeek(s){
  let last=-Infinity;
  for(const e of seasonEntries(s))last=Math.max(last,e.context.week);
  for(const h of s.pressConference?.history||[])if(h.season===s.season&&h.club===s.club)last=Math.max(last,h.week);
  return last;
 }
 const gapOf=s=>PRESS_GAP_MIN+hash32(ownId(s)+':'+s.season+':'+seasonEntries(s).length)%(PRESS_GAP_MAX-PRESS_GAP_MIN+1);
 const spaced=s=>weekOf(s)-lastPressWeek(s)>=gapOf(s);
 // Semaine qui précède un grand moment toujours convoqué : derby ou phase finale la semaine suivante, ou plus aucun
 // match du club après la semaine suivante (le bilan de saison approche).
 function beforeMajor(s){
  if(!world(s))return false;
  const own=ownId(s),w=weekOf(s);
  const mine=(s.worldMode?.fixtures||[]).filter(f=>(f.season===undefined||f.season===s.season)&&([own,s.club].includes(f.homeId)||[own,s.club].includes(f.awayId)));
  // Plus de match de championnat ou de poule après la semaine suivante : phases finales (pas encore tirées) ou bilan.
  if(!mine.some(f=>f.week>w+1&&['league','pool'].includes(f.phase)))return true;
  // Parcours en phase finale en cours (un tour joué ces trois dernières semaines) : le tour suivant (demi-finale ou
  // finale, pas encore tiré) peut tomber la semaine suivante.
  if(mine.some(f=>!['league','pool'].includes(f.phase)&&f.week<=w&&f.week>=w-3))return true;
  return nextWeekMajor(s,mine);
 }
 // Grand moment déjà tiré dans les deux semaines qui suivent : derby, demi-finale ou finale.
 function nextWeekMajor(s,mine){
  const w=weekOf(s);
  return mine.filter(f=>f.week===w+1||f.week===w+2).some(f=>MAJOR_STAGES.includes(f.phase)||derbyAgainst(s,opponentOf(s,f)));
 }
 const ownFixtures=s=>{const own=ownId(s);return (s.worldMode?.fixtures||[]).filter(f=>(f.season===undefined||f.season===s.season)&&([own,s.club].includes(f.homeId)||[own,s.club].includes(f.awayId)));};
 const ordinaryAllowed=s=>spaced(s)&&!beforeMajor(s);
 // Après-match marquant : affiche (derby, coupe d'Europe, gros adversaire, phase finale), écart d'au moins 20 points,
 // série de 4 victoires ou de 3 défaites, climat de crise, ou six semaines sans conférence (la presse revient aux
 // nouvelles après un long silence).
 const QUIET_WEEKS=6;
 function notableResult(s){
  const r=liveResult(s);if(!r)return false;
  const run=streak(s);
  if(affiche(s)||Math.abs(r.for-r.against)>=20||run>=4||run<=-3||weekOf(s)-lastPressWeek(s)>=QUIET_WEEKS)return true;
  // La presse vient plus vite selon le passé du manager (passe-manager.cjs).
  if(passeOf(s)?.convoque(s,run,r.rival))return true;
  return (s.trust??50)<35||(s.pressRelations?.boardPressure??0)>=75;
 }
 function invitationKind(s,previous,current,created,arrivee){
  if(s.phase==='ended')return 'season_review';
  // Carrière créée avec la marque `presseArrivee` : la conférence d'arrivée annoncée à la création tombe le premier jour.
  if(created&&arrivee)return 'arrival';
  if(slotOf(current))return world(s)&&weekFixture(s)&&notableResult(s)&&ordinaryAllowed(s)?'postmatch':null;
  if(previous&&previous.club!==current.club&&!created)return 'arrival';
  if(!world(s))return created?'arrival':'weekly';
  const f=weekFixture(s);
  // Rentrée : la semaine du 1er match officiel de la saison, avant lui, si aucune conférence n'a encore eu lieu.
  if(f&&!playedThisSeason(s)&&!heldThisSeason(s))return 'arrival';
  if(!heldThisSeason(s))return null;
  const a=affiche(s);
  // Derby, demi-finale et finale : toujours convoqués (décision du directeur, 30/11/2026), même une semaine après une
  // autre conférence. Les autres tours de phase finale sont des conférences ordinaires (écart et semaine suivante),
  // sans la règle de fin de championnat qui les empêcherait toutes.
  if(a){
   const d=daysToFixture(s,f);if(!(d>=0&&d<=2))return null;
   if(a.kind==='derby')return 'prematch';
   if(a.kind==='finale')return MAJOR_STAGES.includes(f.phase)||spaced(s)&&!nextWeekMajor(s,ownFixtures(s))?'knockout':null;
   return ordinaryAllowed(s)?'prematch':null;
  }
  if(!ordinaryAllowed(s))return null;
  if(freshSigning(s))return 'recrue';
  if(rumour(s))return 'rumeur';
  return null;
 }
 function observeInvitation(previous=null,created=false,arrivee=false){
  if(!mandatory()||!S||S.live&&!afterMatch(S))return;
  const current=context(S);
  const id=invitationId(current);
  const entries=S.pressInvitations?.entries??[];
  for(const entry of entries)entry.status=invitationStatus(S,entry);
  if(entries.some(i=>i.id===id))return;
  const kind=invitationKind(S,previous,current,created,arrivee);
  if(!kind)return;
  const published=recorded(S,current),entry={id,context:current,kind,status:'pending'};
  if(!published&&(prepareBase(S,entry,questionCount(S,entry))?.length??0)<2)return;
  entry.status=published?'published':'pending';
  S.pressInvitations={version:1,entries:[entry,...entries].slice(0,invitationLimit)};
 }
 function canPublish(s,invitation){
  return !!invitation&&(!s.live||afterMatch(s)&&!!slotOf(invitation.context))&&(prepareBase(s,invitation,questionCount(s,invitation))?.length??0)>=2;
 }
 function requiresConference(){
  return mandatory()&&canPublish(S,pendingInvitation(S));
 }
 // Conférence convoquée (30/11/2026) : toujours obligatoire, en personne. Plus d'après-match tenu par Gabi quand le
 // manager poursuit : l'avance est refusée tant que les réponses ne sont pas publiées.
 function guardProgress(){
  check(!requiresConference(),requiredReason);
 }
 const keys=(value,allowed)=>obj(value)&&Object.keys(value).every(k=>allowed.includes(k));
 const text=t=>typeof t==='string'&&t.length>0&&t.length<=600&&!/[\u0000-\u0008\u000b\u000c\u000e-\u001f]/.test(t);
 const reporter=id=>CDPressQuestionBank.journalists.find(j=>j.id===id);
 // L'archive garde la signature écrite le jour de la conférence. L'écran présente
 // l'identité actuelle du même journaliste (base, ou pack actif par projection),
 // comme pour les joueurs et les clubs ; la sauvegarde n'est pas réécrite.
 const signature=id=>{const j=reporter(id);return {id:j.id,name:j.name,outlet:j.outlet};};
 const validAnswer=(id,answerId)=>CDPressQuestionBank.questions.some(q=>q.id===id&&q.answers.some(a=>a.id===answerId));
 const validDate=(s,season,week)=>int(season,1,s.season)&&int(week,0,maxWeek(s))&&(season<s.season||week<=weekOf(s));
 function validateExchanges(exchanges,statements){
  check(Array.isArray(exchanges)&&exchanges.length>=1&&exchanges.length<=4);
  const counts=new Map();
  for(const h of statements)if(h.journalist)counts.set(h.journalist.id,(counts.get(h.journalist.id)||0)+1);
  const ids=exchanges.map(e=>e?.journalistId),unique=new Set(ids);
  // Les anciens bilans pouvaient répéter la même ligne pour chaque question d'un journaliste.
  const legacy=unique.size<ids.length;
  if(statements.every(h=>h.journalist)){
   check(statements.length>=2&&(legacy?ids.length===statements.length&&ids.every((id,i)=>id===statements[i].journalist.id):ids.length===counts.size&&ids.every(id=>counts.has(id))));
  }else check(exchanges.length>=2);
  for(const e of exchanges){
   const limit=6*(legacy?1:counts.get(e?.journalistId)||1);
   check(keys(e,['journalistId','before','after','delta'])&&Object.keys(e).length===4&&!!reporter(e.journalistId)&&int(e.before,-100,100)&&int(e.after,-100,100)&&int(e.delta,-limit,limit)&&e.after-e.before===e.delta,'Retour de relation journaliste invalide.');
  }
 }
 function validateDelegations(s,oldest){
  const d=s.pressDelegation;
  if(d===undefined)return;
  check(keys(d,['version','ordinary','delegated'])&&d.version===1&&POLICIES.includes(d.ordinary)&&Array.isArray(d.delegated)&&d.delegated.length<=delegationLimit,'Réglage de délégation de presse invalide.');
  const seen=new Set(),expired=new Set();
  for(const e of d.delegated){
   check(keys(e,['season','week','club','auto','slot'])&&Object.keys(e).length===(e.slot===undefined?4:5)&&(e.slot===undefined||e.slot==='apres')&&validDate(s,e.season,e.week)&&int(e.club,0,s.clubs.length-1)&&typeof e.auto==='boolean'&&!seen.has(invitationId(e)),'Conférence déléguée invalide.');
   seen.add(invitationId(e));
   if(recorded(s,e))continue;
   check(oldest&&(e.season<oldest.season||e.season===oldest.season&&(e.week<oldest.week||e.week===oldest.week&&!slotOf(e)&&slotOf(oldest)==='apres')),'Conférence déléguée invalide.');
   expired.add(e);
  }
  if(expired.size)d.delegated=d.delegated.filter(e=>!expired.has(e));
 }
 function repairArchivedDelegations(s){
  const history=s?.pressConference?.history;
  if(s?.pressDelegation&&Array.isArray(history)&&history.length===500)validateDelegations(s,history[0]);
 }
 function validate(s){
  if(!s)return true;
  // Anciennes carrières : les identifiants de dix journalistes ont changé. On les renomme sans toucher aux textes archivés.
  {const anciens=CDPressQuestionBank.legacyJournalistIds||{},cle=t=>{let h=2166136261;for(const o of unescape(encodeURIComponent(String(t)))){h^=o.charCodeAt(0);h=Math.imul(h,16777619);}return (h>>>0).toString(16).padStart(8,'0');},neuf=id=>reporter(id)?id:anciens[cle(id)]||id;
   for(const h of s.pressConference?.history||[])if(h.journalist?.id!==undefined)h.journalist.id=neuf(h.journalist.id);
   for(const e of s.pressConference?.lastOutcome?.exchanges||[])if(e.journalistId!==undefined)e.journalistId=neuf(e.journalistId);
   const c=s.pressPeople?.contacts;if(c)for(const id of Object.keys(c)){const n=neuf(id);if(n!==id&&c[n]===undefined){c[n]=c[id];delete c[id];}}}
  const date=(season,week)=>validDate(s,season,week);
  const clubId=id=>typeof id==='string'&&/^club-\d+$/.test(id)&&int(Number(id.slice(5)),0,s.clubs.length-1);
  if(s.pressInvitations!==undefined){
   const agenda=s.pressInvitations,currentId=invitationId(context(s));
   check(keys(agenda,['version','entries'])&&agenda.version===1&&Array.isArray(agenda.entries)&&agenda.entries.length>0&&agenda.entries.length<=invitationLimit,'Agenda des invitations de presse invalide.');
   const seen=new Set();
   let prior=Infinity,pending=0;
   for(const entry of agenda.entries){
    check(keys(entry,['id','context','kind','status'])&&keys(entry.context,['season','week','club','slot'])&&(entry.context.slot===undefined||entry.context.slot==='apres'),'Invitation de presse invalide.');
    const c=entry.context, order=c.season*100+c.week;
    check(date(c.season,c.week)&&int(c.club,0,s.clubs.length-1)&&entry.id===invitationId(c)&&!seen.has(entry.id)&&order<=prior&&invitationKinds.includes(entry.kind)&&['pending','published','expired'].includes(entry.status),'Invitation de presse invalide.');
    // Un ancien moteur peut conserver le courrier brut en avançant ou en publiant.
    // Son statut est alors calculé à la lecture, puis réglé à la prochaine transition.
    if(entry.status==='pending')check(++pending===1,'Plusieurs invitations de presse en attente.');
    if(entry.status==='expired')check(entry.id!==currentId||s.phase==='ended','Invitation de presse expirée pendant le créneau courant.');
    if(entry.status==='published')check(recorded(s,c),'Reçu de presse sans conférence publiée.');
    seen.add(entry.id);prior=order;
   }
  }
  if(s.pressRelations!==undefined){
   const p=s.pressRelations;check(keys(p,['version','clubId','season','week','mediaTrust','fanTrust','boardPressure','morale','stories','history','used'])&&p.version===1&&clubId(p.clubId)&&date(p.season,p.week));
   check([p.mediaTrust,p.fanTrust,p.boardPressure,p.morale].every(x=>num(x,0,100)));
   check(Array.isArray(p.stories)&&p.stories.length<=40&&Array.isArray(p.history)&&p.history.length<=500&&Array.isArray(p.used)&&p.used.length<=500);
   const ownDate=(season,week)=>date(season,week)&&(season<p.season||season===p.season&&week<=p.week);
   check(new Set(p.used).size===p.used.length,'Interview de presse répétée.');
   check(new Set(p.stories.map(e=>e?.id)).size===p.stories.length,'Histoire de presse répétée.');
   for(const id of p.used){const m=typeof id==='string'&&id.match(/^(\d+):(\d+):([a-z]+)$/);check(m&&ownDate(+m[1],+m[2])&&CDPressRelations.topics.includes(m[3]));}
   for(const e of p.stories){check(keys(e,['type','id','season','week','topic','tone','performance','delta'])&&e.type==='press'&&ownDate(e.season,e.week)&&CDPressRelations.topics.includes(e.topic)&&CDPressRelations.tones.includes(e.tone)&&int(e.performance,-2,2)&&e.id===e.season+':'+e.week+':'+e.topic&&(e.season<p.season-1||p.used.includes(e.id)));check(keys(e.delta,['mediaTrust','fanTrust','boardPressure','morale'])&&Object.keys(e.delta).length===4&&Object.values(e.delta).every(x=>num(x,-30,30)));}
   let prior=-1;for(const h of p.history){check(keys(h,['season','week','mediaTrust','fanTrust','boardPressure','morale'])&&ownDate(h.season,h.week)&&[h.mediaTrust,h.fanTrust,h.boardPressure,h.morale].every(x=>num(x,0,100)));const d=h.season*100+h.week;check(d>=prior);prior=d;}
  }
  if(s.pressConference!==undefined){
   const p=s.pressConference;check(keys(p,['version','history','lastOutcome','week','season','club'])&&p.version===1&&Array.isArray(p.history)&&p.history.length<=500,'Historique de conférence de presse invalide.');
   if(p.week!==undefined)check(int(p.week,0,maxWeek(s)));if(p.season!==undefined)check(int(p.season,1,s.season));if(p.club!==undefined)check(int(p.club,0,s.clubs.length-1));
   const seen=new Set(),groups=new Map();let previous=-1;
   for(const h of p.history){check(keys(h,['id','season','week','answerId','club','questionText','answerText','journalist','slot'])&&(h.slot===undefined||h.slot==='apres')&&date(h.season,h.week)&&CDPressQuestionBank.questions.some(q=>q.id===h.id)&&/^r[0-4]$/.test(h.answerId)&&(h.club===undefined||int(h.club,0,s.clubs.length-1)),'Choix de conférence de presse invalide.');if(h.journalist!==undefined)check(keys(h.journalist,['id','name','outlet'])&&Object.keys(h.journalist).length===3&&!!reporter(h.journalist.id)&&text(h.journalist.name)&&text(h.journalist.outlet),'Journaliste de conférence invalide.');if(h.questionText!==undefined||h.answerText!==undefined)check([h.questionText,h.answerText].every(t=>typeof t==='string'&&t.length>0&&t.length<=600&&!/[\u0000-\u0008\u000b\u000c\u000e-\u001f]/.test(t)),'Libellé de conférence de presse invalide.');const key=h.season+':'+h.week+':'+(h.club??'legacy')+(slotOf(h)?':apres':''),id=key+':'+h.id;check(!seen.has(id),'Choix de conférence de presse répété.');seen.add(id);groups.set(key,(groups.get(key)||0)+1);check(groups.get(key)<=4);const d=h.season*100+h.week;check(d>=previous);previous=d;}
   if(p.lastOutcome!==undefined){const o=p.lastOutcome;check(keys(o,['context','before','after','delta','exchanges','delegated','players'])&&(o.players===undefined||Array.isArray(o.players)&&o.players.length>=1&&o.players.length<=4&&o.players.every(e=>keys(e,['id','name','news','before','after','delta'])&&Object.keys(e).length===6&&text(e.name)&&Object.hasOwn(PLAYER_TONE,e.news)&&[e.before,e.after].every(x=>num(x,0,100))&&e.after-e.before===e.delta))&&(o.delegated===undefined||o.delegated===true)&&keys(o.context,['season','week','club','slot'])&&(o.context.slot===undefined||o.context.slot==='apres')&&date(o.context.season,o.context.week)&&int(o.context.club,0,s.clubs.length-1));for(const key of ['before','after','delta'])check(keys(o[key],['morale','trust','mediaTrust','fanTrust','boardPressure'])&&Object.keys(o[key]).length===5&&Object.values(o[key]).every(x=>num(x,key==='delta'?-100:0,100)));for(const key of Object.keys(o.delta))check(o.after[key]-o.before[key]===o.delta[key]);const statements=p.history.filter(h=>archivedFor(h,o.context));
   check(statements.length>0);
   if(o.exchanges!==undefined)validateExchanges(o.exchanges,statements);
  }
  }
  validateDelegations(s);
  if(s.pressPeople!==undefined){
   const p=s.pressPeople;check(keys(p,['version','contacts'])&&Object.keys(p).length===2&&p.version===1&&obj(p.contacts)&&Object.keys(p.contacts).length<=CDPressQuestionBank.journalists.length,'Relations personnelles de presse invalides.');
   check(JSON.stringify(p).length<1000*CDPressQuestionBank.journalists.length,'Mémoire des journalistes trop volumineuse.');
   for(const [id,c] of Object.entries(p.contacts)){
    check(!!reporter(id)&&keys(c,['score','encounters','memory'])&&Object.keys(c).length===3&&int(c.score,-100,100)&&int(c.encounters,1,10000000)&&Array.isArray(c.memory)&&c.memory.length===Math.min(3,c.encounters),'Relation de journaliste invalide.');
    const seen=new Set();let previous=-1;
    for(const e of c.memory){check(keys(e,['season','week','club','questionId','answerId','delta'])&&Object.keys(e).length===6&&date(e.season,e.week)&&int(e.club,0,s.clubs.length-1)&&validAnswer(e.questionId,e.answerId)&&int(e.delta,-6,6),'Mémoire de journaliste invalide.');const archived=s.pressConference?.history?.find(h=>h.season===e.season&&h.week===e.week&&h.club===e.club&&h.id===e.questionId);if(archived)check(archived.journalist?.id===id&&archived.answerId===e.answerId,'Mémoire de journaliste incompatible avec la conférence conservée.');const key=e.season+':'+e.week+':'+e.club+':'+e.questionId,d=e.season*100+e.week;check(!seen.has(key)&&d>=previous,'Mémoire de journaliste répétée ou désordonnée.');seen.add(key);previous=d;}
   }
  }
  return true;
 }
 function measures(s){const p=s.pressRelations;return {morale:s.morale,trust:s.trust,mediaTrust:p?.mediaTrust??50,fanTrust:p?.fanTrust??50,boardPressure:p?.boardPressure??30};}
 const fixtureStages={barrage:'le barrage',elimination:'le match de barrage',quarter:'le quart de finale',semi:'la demi-finale',final:'la finale',r16:'le huitième de finale',access:'le barrage d’accession','third-place':'le match pour la troisième place',promotion:'la manche de promotion'};
 const nameOf=value=>text(value)&&value.trim()&&value.trim().length<=100?value.trim():null;
 function conferenceFacts(s){
  const club=id=>s.clubs.find(c=>c?.id===id);
  const opponent=pair=>Array.isArray(pair)&&pair.length===2&&pair[0]!==pair[1]&&pair.includes(s.club)
   ?nameOf(club(pair.find(id=>id!==s.club))?.name):null;
  let scheduled=null;
  if(s.phase!=='ended'){
   if(world(s))scheduled=CDWorldCareer.userFixture?.(s);
   else if(s.franceMode?.version===1){
    const france=s.franceMode;
    const hasCalendar=france.week>=33||['elite','accession'].every(id=>{
     const league=france.leagues?.[id];
     return league&&(france.week>=30||Array.isArray(league.schedule));
    });
    if(hasCalendar&&typeof CDFranceCompetition!=='undefined')scheduled=CDFranceCompetition.userFixture?.(s);
   }else if(typeof nextMatch==='function'&&typeof S!=='undefined'&&s===S)scheduled={pair:nextMatch(),phase:s.phase};
  }
  // Après le coup de sifflet, la rencontre de la semaine est jouée : elle n'est plus « à venir ».
  const nextOpponent=!afterMatch(s)&&scheduled&&opponent(scheduled.pair??[scheduled.homeId,scheduled.awayId]);
  const fixture=nextOpponent?{opponent:nextOpponent,stage:Object.hasOwn(fixtureStages,scheduled.phase)?fixtureStages[scheduled.phase]:null}:null;
  const week=weekOf(s);
  let result=null;
  for(const match of Array.isArray(s.history)?s.history:[]){
   const date=match?.week??match?.round;
   if(!int(date,Math.max(0,week-1),week)||(match.season??s.season)!==s.season
      ||result&&date<result.week||!Array.isArray(match.score)||match.score.length!==2
      ||!match.score.every(n=>Number.isSafeInteger(n)&&n>=0))continue;
   const rival=opponent(match.pair);
   if(!rival)continue;
   const index=match.pair.indexOf(s.club);
   result={opponent:rival,week:date,for:match.score[index],against:match.score[1-index]};
  }
  // Après-match : le score qui vient d'être validé (il n'entre dans l'historique qu'à la clôture de la semaine).
  const live=liveResult(s);
  if(live){const rival=nameOf(s.clubs?.[live.rival]?.name);if(rival)result={opponent:rival,week,for:live.for,against:live.against};}
  const injured=club(s.club)?.players?.find(p=>Number.isFinite(p?.injury)&&p.injury>0&&nameOf(p.name));
  // Supporters « qui se déplacent » : seulement autour d'un match à l'extérieur.
  const own=ownId(s),away=live?!live.home:scheduled?.homeId!==undefined?scheduled.homeId!==own&&scheduled.homeId!==s.club:undefined;
  // Questions des deux dernières conférences du club : on ne repose pas la même d'une conférence à la suivante.
  const mine=(s.pressConference?.history||[]).filter(h=>h.club===s.club&&text(h.questionText)),key=h=>h.season+':'+h.week+':'+(slotOf(h)||''),lastKeys=[...new Set(mine.map(key))].slice(-2);
  const said=mine.filter(h=>lastKeys.includes(key(h))).map(h=>h.questionText);
  return {fixture,result,injured:nameOf(injured?.name),injuredId:injured?.id,away,said};
 }
 // Joueur concerné (idée FM27 n° 27, choix de Léo du 23/11/2026) : chaque question vise un vrai joueur de l'effectif,
 // choisi selon l'actualité (blessé, en forme, recrue, jeune qui perce, méforme ; à défaut un cadre), jamais au hasard.
 // La réponse agit sur son moral (satisfaction 20-95) selon le ton et ce qu'il vit ; la délégation à Gabi n'y touche pas.
 const NEWS_FALLBACK=['forme','recrue','jeune','meforme','cadre'];
 const THEME_NEWS={blessures:['blesse'],formation:['jeune'],recrutement:['recrue'],contrats:['recrue','cadre'],crise:['meforme'],vestiaire:['meforme','cadre'],rotation:['meforme','jeune'],attaque:['forme'],defense:['forme','cadre'],avant_match:['forme'],phase_finale:['forme','cadre'],joueurs:['jeune','forme'],classement:['forme']};
 const PLAYER_TONE={forme:{confident:3,honest:2,aggressive:-1,cautious:1,humour:2},meforme:{confident:1,honest:2,aggressive:-4,cautious:1,humour:-1},blesse:{confident:2,honest:2,aggressive:-3,cautious:1,humour:-2},recrue:{confident:3,honest:1,aggressive:-2,cautious:1,humour:2},jeune:{confident:3,honest:2,aggressive:-3,cautious:0,humour:1},cadre:{confident:2,honest:1,aggressive:-2,cautious:0,humour:1}};
 // Phrase d'accroche seulement quand la question parle de ce que le joueur vit : un jeune sur les questions de jeunes.
 const LEADS={jeune:(n,p)=>n+(Number.isFinite(p.age)?', '+p.age+' ans,':'')+' commence à percer.'};
 function playerNews(s){
  const players=(s.clubs?.[s.club]?.players||[]).filter(p=>p&&p.id!==undefined&&nameOf(p.name));
  const form=p=>{const f=s.matchNotes?.joueurs?.[p.id]?.f;return Array.isArray(f)&&f.length>=2?f.slice(-3).reduce((a,b)=>a+b,0)/Math.min(3,f.length)/10:null;};
  const byRating=(a,b)=>(b.rating||0)-(a.rating||0)||String(a.id).localeCompare(String(b.id));
  return {
   blesse:players.filter(p=>Number.isFinite(p.injury)&&p.injury>0),
   forme:players.filter(p=>(form(p)??0)>=7).sort((a,b)=>form(b)-form(a)||byRating(a,b)),
   recrue:players.filter(p=>p.joinedSeason===s.season&&!p.academy&&p.trainingOrigin?.clubId!==ownId(s)).sort(byRating),
   jeune:players.filter(p=>Number.isFinite(p.age)&&p.age<=21&&(form(p)!==null||(p.dev?.minutes||0)>0)).sort((a,b)=>(form(b)??0)-(form(a)??0)||byRating(a,b)),
   meforme:players.filter(p=>form(p)!==null&&form(p)<=5.8).sort((a,b)=>form(a)-form(b)||byRating(a,b)),
   cadre:players.filter(p=>!(Number.isFinite(p.injury)&&p.injury>0)&&(!Number.isFinite(p.age)||p.age>=23)).sort(byRating)
  };
 }
 // Retour testeur « buteur-pilier » (16/12/2026) : une question qui parle d'un rôle ne montre qu'un joueur qui le tient
 // (capitaine, buteur, poste, âge) ; après un match, seulement un joueur qui l'a joué. Personne ne convient : pas de carte.
 // Ligne du journal sans « presseRoles » (worker.cjs) : l'ancien choix, pour rejouer les mêmes morals.
 const ancienChoix=()=>typeof nativeAncienPresseRoles!=='undefined'&&nativeAncienPresseRoles===true;
 // Clé : question (« theme-sujet-n »), sujet ou thème de la banque.
 const ROLES={'blessures-0':'capitaine','vestiaire-1':'capitaine','discipline-0-1':'capitaine','discipline-2-1':'capitaine','contrats-0':'capitaine',
  'blessures-1':'buteur','phase_finale-1-2':'buteur','joueurs-1':'buteur',
  'joueurs-4':'charniere','joueurs-4-1':'melee','joueurs-4-2':'ouvreur','recrutement-1':'charniere','attaque-1-3':'charniere','attaque-3-3':'ouvreur',
  'recrutement-0':'pilier','conquete-0':'pilier','conquete-0-2':'premiereLigne','blessures-2':'premiereLigne','recrutement-2':'troisiemeLigne','victoire-0-2':'huit',
  'attaque-0-2':'ailier','defense-2-2':'ailier','defense-2-1':'arriere','defense-0-2':'centre',
  'joueurs-0':'jeune','formation':'jeune','recrutement-0-3':'jeune','recrutement-3-3':'jeune','rotation-1':'jeune','contrats-2':'jeune',
  'crise-1-3':'cadre','discipline-4-2':'cadre','rotation-0-2':'cadre','contrats-1':'cadre','contrats-4-3':'cadre','joueurs-3':'cadre','avant_match-1-1':'cadre',
  'phase_finale-2-1':'ancien','contrats-4-2':'meilleur','vestiaire-2':'recrue'};
 const POSTES={pilier:['Pilier gauche','Pilier droit'],premiereLigne:['Pilier gauche','Talonneur','Pilier droit'],troisiemeLigne:['Troisième ligne','Numéro 8'],
  huit:['Numéro 8'],melee:['Demi de mêlée'],ouvreur:['Demi d’ouverture'],charniere:['Demi de mêlée','Demi d’ouverture'],ailier:['Ailier'],arriere:['Arrière'],centre:['Centre']};
 const roleOf=q=>{const role=ROLES[q.id]??ROLES[q.id.slice(0,q.id.lastIndexOf('-'))]??ROLES[q.theme];
  // Question réécrite sur le match ou sur un fait : elle ne parle plus du rôle de la banque (sauf la question des jeunes).
  return q.rewritten&&role!=='jeune'?null:role??null;};
 const MATCH_THEMES=['victoire','defaite','serie','attaque','defense','discipline','crise','conquete'];
 // Joueurs du match qui vient d'être validé (entrés en jeu) ; null avant un match.
 function playedIds(s){
  const sheet=afterMatch(s)?s.live.sheets?.[s.live.userSide]:null;
  return sheet?new Set([...(sheet.used||[]),...(sheet.on||[])].filter(Boolean).map(String)):null;
 }
 // Capitaine : le même que l'écran du club et ses courriers (club-mail.cjs).
 function captainOf(s){
  let lead=null;try{lead=typeof CDRelationsV70!=='undefined'?CDRelationsV70.leader(s):null;}catch(e){}
  return lead||[...(s.clubs?.[s.club]?.players||[])].filter(p=>!p.injury).sort((a,b)=>(b.attributesV2?.leadership??0)-(a.attributesV2?.leadership??0)||String(a.id).localeCompare(String(b.id)))[0]||null;
 }
 // Buteurs : celui désigné par le manager, sa doublure, puis le meilleur des alignés (comme le moteur de match).
 function kickersOf(s,played){
  const club=s.clubs?.[s.club],ids=played?[...played]:(s.lineup||[]).filter(Boolean);
  const best=typeof chooseScorer==='function'?chooseScorer(club,ids.filter(id=>club.players.some(p=>p.id===id))):null;
  return [s.playerRoles?.buteur,s.playerRoles?.secours,best?.id].filter(Boolean).map(id=>(club?.players||[]).find(p=>String(p.id)===String(id))).filter(Boolean);
 }
 function assignPlayers(s,questions,facts){
  const lists=playerNews(s),used=new Set(),picks=new Array(questions.length).fill(null);
  const legacy=ancienChoix(),skip=new Set(),played=legacy?null:playedIds(s);
  const present=(q,p)=>!played||!MATCH_THEMES.includes(q.theme)||played.has(String(p.id));
  // Un blessé n'est présenté ni en forme, ni en méforme, ni comme jeune qui perce.
  for(const news of ['forme','recrue','jeune','meforme'])lists[news]=lists[news].filter(p=>!(Number.isFinite(p.injury)&&p.injury>0));
  const take=(i,p,news)=>{used.add(p.id);picks[i]={p,news};};
  // Le blessé nommé par la question des blessures passe d'abord : la question et la carte parlent du même joueur.
  questions.forEach((q,i)=>{if(q.theme==='blessures'&&facts.injuredId!==undefined){const p=lists.blesse.find(x=>x.id===facts.injuredId);if(p)take(i,p,'blesse');}});
  // De même pour la recrue ou le joueur en fin de contrat que la question nomme.
  questions.forEach((q,i)=>{if(picks[i]||!q.about)return;const found=Object.entries(lists).flatMap(([news,list])=>list.map(p=>[news,p])).find(([,p])=>p.id===q.about);if(found)take(i,found[1],found[0]);
   // Joueur nommé sans actualité à afficher : pas de carte plutôt que celle d'un autre.
   else if(!legacy)skip.add(i);});
  const order=q=>[...new Set([...(THEME_NEWS[q.theme]||[]),...NEWS_FALLBACK])];
  // Les questions de rôle d'abord, pour qu'une question générale ne prenne pas leur joueur.
  if(!legacy)questions.forEach((q,i)=>{
   const role=roleOf(q);if(picks[i]||skip.has(i)||!role)return;
   skip.add(i);
   const known=order(q).flatMap(news=>lists[news].map(p=>({p,news})));
   let choices;
   if(role==='capitaine'||role==='buteur'){
    const holders=role==='capitaine'?[captainOf(s)].filter(Boolean):kickersOf(s,played);
    choices=holders.filter(p=>!(p.injury>0)||role==='capitaine'&&q.theme==='blessures').map(p=>known.find(e=>e.p.id===p.id)??(role==='capitaine'||p.age>=23?{p,news:p.injury>0?'blesse':'cadre'}:null)).filter(Boolean);
   }else{
    const best=role==='meilleur'?[...(s.clubs?.[s.club]?.players||[])].sort((a,b)=>(b.rating||0)-(a.rating||0))[0]?.id:undefined;
    const fits={jeune:e=>e.p.age<=21,cadre:e=>e.p.age>=23,ancien:e=>e.p.age>=30,meilleur:e=>e.p.id===best,recrue:e=>e.news==='recrue'}[role]??(e=>POSTES[role].includes(e.p.pos));
    // « Votre arrière », « votre charnière » : un titulaire de la feuille d'abord.
    const starters=new Set((s.lineup||[]).slice(0,15)),fit=known.filter(fits);
    choices=POSTES[role]?[...fit.filter(e=>starters.has(e.p.id)),...fit.filter(e=>!starters.has(e.p.id))]:fit;
   }
   const eligible=choices.filter(e=>present(q,e.p)),pick=eligible.find(e=>!used.has(e.p.id))??eligible[0];
   if(pick)take(i,pick.p,pick.news);
  });
  questions.forEach((q,i)=>{
   if(picks[i]||skip.has(i))return;
   for(const news of [...(THEME_NEWS[q.theme]||[]),...NEWS_FALLBACK]){const p=lists[news].find(x=>!used.has(x.id)&&(legacy||present(q,x)));if(p){take(i,p,news);break;}}
  });
  return questions.map(({about,rewritten,...q},i)=>{
   const pick=picks[i];if(!pick)return q;
   const name=nameOf(pick.p.name),youth=q.theme==='formation'||q.id.startsWith('joueurs-0-'),lead=q.followUp||q.question.includes(name)||!(youth&&LEADS[pick.news])?'':LEADS[pick.news](name,pick.p)+' ';
   return {...q,question:lead+q.question,player:{id:pick.p.id,name,news:pick.news}};
  });
 }
 const playerMorale=(s,id)=>{const p=s.clubs?.[s.club]?.players?.find(x=>x?.id===id);return Number.isFinite(p?.satisfaction?.score)?p.satisfaction.score:s.satisfactionVersion===1?65:null;};
 const playerDelta=(s,q,tone)=>{const before=q.player?playerMorale(s,q.player.id):null;if(before===null)return 0;return Math.max(20,Math.min(95,before+(PLAYER_TONE[q.player.news]?.[tone]??0)))-before;};
 const formationReplies=[
  'Je veux leur donner une tâche claire sur la réception, la passe et le placement défensif, puis la reprendre avec eux.',
  'Ils ne sont pas tous prêts. Je regarderai ce qu’ils reproduisent à l’entraînement.',
  'Qu’ils viennent prendre la place. Celui qui demande le ballon aura sa chance.',
  'Je déciderai avec le staff, sans les brûler.',
  'Un nouveau survêtement ne fait pas encore un joueur. Qu’ils commencent par porter les ballons.'
 ];
 const MATCH_REPLIES=[
  ['quelle est votre priorité ?',(m,o)=>[
   'Pour '+m+', je veux qu’on impose notre jeu : sortir proprement de chez nous, puis accélérer.',
   'On perd encore trop de ballons sur nos lancements. C’est ce qu’on a travaillé toute la semaine.',
   'Les agresser dès le coup d’envoi. À eux de subir.',
   'D’abord sécuriser les renvois et nos premiers ballons. Le reste viendra.',
   'Marquer plus de points qu’eux. Pour le détail, mon tableau noir ne parle pas à la presse.']],
  ['qu’attendez-vous des vingt premières minutes ?',(m,o)=>[
   'Qu’on prenne le match à notre compte et que '+o+' coure après le ballon.',
   'Qu’on évite l’entame ratée. Ça peut nous arriver, et on en a parlé.',
   'Du combat. Je veux qu’ils sentent chaque plaquage.',
   'De la discipline et de l’occupation. On verra ensuite ce que le match nous donne.',
   'Que je puisse finir mon café sans trembler.']],
  ['où se jouera la différence ?',(m,o)=>[
   'Chez nous. Si on joue à notre niveau, '+o+' aura du mal à suivre.',
   'Devant. Ils peuvent nous faire mal en conquête, il ne faut pas se mentir.',
   'Dans le combat, et on ne reculera pas d’un mètre.',
   'Sur des détails : la discipline, les touches, les ballons au sol.',
   'Au tableau d’affichage. C’est là qu’elle se voit le mieux.']],
  ['votre groupe est-il prêt ?',(m,o)=>[
   'Oui. La semaine a été bonne et les gars ont hâte de jouer '+o+'.',
   'Pas à cent pour cent, il reste des réglages. On y va quand même avec envie.',
   'Prêt à leur rentrer dedans, oui. Qu’ils se préparent.',
   'On le saura au coup d’envoi. La semaine s’est passée normalement.',
   'Ils ont leurs crampons et leurs protège-dents. Pour le reste, on improvise le moins possible.']]
 ];
 function contextualQuestion(q,facts){
  const {fixture,result,injured}=facts,heard=part=>(facts.said||[]).some(t=>t.includes(part));
  const write=(question,answers,about)=>({...q,question,rewritten:true,...(about===undefined?{}:{about}),answers:q.answers.map((a,i)=>({...a,text:answers[i]}))});
  if(fixture&&(q.theme==='avant_match'||q.theme==='phase_finale'&&fixture.stage)){
   const match=(fixture.stage||'le match')+' face à '+fixture.opponent,first=Number(q.id.split('-')[2])||0,turn=MATCH_REPLIES.map((_,i)=>MATCH_REPLIES[(first+i)%MATCH_REPLIES.length]),[asked,replies]=turn.find(([a])=>!heard(a))||turn[0];
   return write('Pour '+match+', '+asked,replies(match,fixture.opponent));
  }
  // Conférence d'événement : la première question du thème parle de la recrue ou du joueur en fin de contrat.
  if(facts.recruit&&q.theme==='recrutement'){
   const {name,id}=facts.recruit;facts.recruit=null;
   return write(name+' vient de signer au club. Qu’attendez-vous de lui ?',[
    'Beaucoup. Il a le niveau pour s’imposer vite, et il le sait.',
    'Il lui faudra du temps pour prendre nos repères. Je ne vais pas lui demander de tout porter.',
    'Qu’il gagne sa place comme les autres. S’il vient vivre sur son nom, il verra le banc.',
    'On le laisse arriver tranquillement. Je jugerai après quelques semaines avec le groupe.',
    'Qu’il apprenne vite nos annonces et qu’il paie sa tournée au vestiaire.'
   ],id);
  }
  if(facts.expiring&&q.theme==='contrats'){
   const {name,id}=facts.expiring;facts.expiring=null;
   return write(name+' est en fin de contrat. Comptez-vous le garder ?',[
    'Oui. Je compte sur lui et je veux qu’il reste.',
    'Je ne peux rien garantir. Rien n’est signé, et il a son mot à dire.',
    'Ceux qui tournent autour de lui sont prévenus : on ne le laissera pas partir sans se battre.',
    'Ça se discute entre lui, le club et moi. Pas ici.',
    'Je lui ai confisqué son stylo, par précaution.'
   ],id);
  }
  if(facts.finish&&q.theme==='classement'){
   const {rank,size}=facts.finish,high=rank<=Math.ceil(size/2);facts.finish=null;
   return write('La saison régulière s’achève à la '+(rank===1?'1re':rank+'e')+' place. Que vous inspire ce classement ?',high?[
    'De la fierté. Le groupe a tenu son rang et il peut viser encore plus haut.',
    'C’est bien, mais on a laissé des points en route. Il ne faut pas se raconter d’histoires.',
    'Ceux qui ne nous voyaient pas là peuvent revoir leurs pronostics.',
    'On fera le bilan à froid, avec le club et le staff.',
    'Je l’encadre et je l’accroche dans mon bureau, à côté de la machine à café.'
   ]:[
    'On vaut mieux que ça, et on le montrera la saison prochaine.',
    'C’est décevant. On n’a pas été au niveau, et j’en prends ma part.',
    'Je n’accepte pas cette place. Il y aura des changements dans nos exigences.',
    'On fera le bilan à froid, avec le club et le staff.',
    'Au moins, il nous reste de la marge pour progresser. Beaucoup de marge.'
   ]);
  }
  if(result&&!facts.reviewed&&(q.theme==='defense'&&result.against>=30&&!heard('travailler en défense ?')||q.theme==='attaque'&&result.for<=20&&!heard('à votre attaque ?'))){
   // Une seule question par conférence revient sur le score ; l'autre reste une question de jeu de la banque.
   facts.reviewed=true;
   const match=result.for+'–'+result.against+' face à '+result.opponent;
   const defense=q.theme==='defense';
   let review;
   if(result.for<result.against)review='J’assume nos choix après le '+match+'. '+(defense
    ?'Je veux revoir le rôle du premier plaqueur et du joueur qui ferme son intérieur.'
    :'Je veux revoir à quel moment on choisit de jouer et à quel moment il faut sortir au pied.');
   else if(result.for>result.against)review='On a gagné '+match+'. '+(defense
    ?'Je veux encore vérifier la couverture du fond quand le premier rideau monte.'
    :'Je veux quand même vérifier les soutiens autour du porteur avant de reconduire nos consignes.');
   else review='Le score de '+match+' est resté à égalité. '+(defense
    ?'Je veux travailler la relance après récupération pour tirer profit d’un ballon gagné.'
    :'Je veux travailler comment transformer les possessions près de la ligne en points.');
   if(defense)return write('Après le '+match+', que voulez-vous travailler en défense ?',[
    'Je veux que le premier rideau monte ensemble et que le fond du terrain reste couvert.',
    review,
    'Fermer l’axe et les pousser en touche. Celui qui hésite à plaquer sortira.',
    'Je veux revoir nos replis après perte de balle avant de changer l’organisation.',
    'Je vais conseiller aux gars de se parler en défense. Il paraît que ça marche.'
   ]);
   return write('Après le '+match+', quelle priorité fixez-vous à votre attaque ?',[
    'Je veux des soutiens proches du porteur pour pouvoir rejouer vite après le premier contact.',
    review,
    'Je veux qu’on attaque l’axe avant d’écarter. À nous de fixer leur défense.',
    'Je regarderai d’abord nos sorties de camp. Je déciderai ensuite où nous devons accélérer.',
    'Un porteur ne devrait pas avoir à lancer un avis de recherche. Je veux du soutien dès le contact.'
   ]);
  }
  if(injured&&q.theme==='blessures'&&heard(injured+' est indisponible.'))return write(injured+' manque toujours à l’appel. Qui prend sa place ?',[
   'Un joueur du groupe, qui s’y prépare déjà. Je lui fais confiance.',
   'Il n’y a pas de doublure parfaite pour '+injured+'. On adaptera aussi le jeu.',
   'Celui qui le mérite à l’entraînement. La place est à prendre.',
   'Je trancherai avec le staff après les dernières séances.',
   'Pas vous, je le crains : le casting est complet.'
  ]);
  if(injured&&q.theme==='blessures')return write(injured+' est indisponible. Comment gérez-vous cette absence ?',[
   'Pendant l’absence de '+injured+', je prépare un joueur qui connaît déjà les annonces du poste.',
   'C’est un coup dur, je ne vais pas dire le contraire. Et je ne donnerai pas de date pour '+injured+'.',
   'Pas d’excuses. Son remplaçant prend le maillot et j’attends qu’il s’impose.',
   'Je garderai les détails pour le joueur et le staff. Le retour dépendra de sa disponibilité.',
   'Le calendrier ne soigne personne. Je préfère travailler dès maintenant la couverture du poste.'
  ]);
  // Les jeunes : jamais la même formule que dans les deux conférences précédentes.
  if(q.id.startsWith('joueurs-0-')||q.theme==='formation'){
   const forms=[
    q.theme==='formation'?['Comment préparez-vous les jeunes à trouver leur place dans le groupe ?',formationReplies]:['Quelle place voulez-vous donner aux jeunes dans votre groupe ?',[
     'Une vraie place. On travaille avec eux la réception, la passe sous pression et le placement en défense.',
     'Franchement, ils ne sont pas tous prêts. Je regarderai ce qu’ils tiennent à l’entraînement avant de les lancer.',
     'Qu’ils viennent prendre la place. Je ne donne rien à l’âge : ils demandent le ballon ou ils attendent.',
     'Je préparerai leur utilisation avec le staff. Je ne promets de titularisation à personne.',
     'Qu’ils commencent par porter les ballons à l’entraînement. Le club, ils le porteront plus tard.']],
    ['Un de vos jeunes peut-il bousculer la hiérarchie cette saison ?',[
     'Oui. Il y a du talent, et celui qui est prêt jouera.',
     'Pas tout de suite. Il leur manque encore du métier et du physique.',
     'Je l’espère. Les anciens n’ont aucune place réservée.',
     'On avance match après match, sans leur mettre cette étiquette.',
     'Ils bousculent déjà la file à la cantine, c’est un début.']],
    ['Que manque-t-il à vos jeunes pour s’installer chez les professionnels ?',[
     'Peu de chose : de la répétition, et on va la leur donner.',
     'De la régularité. Un bon match ne suffit pas encore.',
     'Du caractère. Qu’ils arrêtent d’attendre qu’on les invite.',
     'Du temps. Je ne veux brûler personne.',
     'Une dizaine de kilos pour certains, un réveil pour d’autres.']]];
   const [question,replies]=forms.find(([f])=>!heard(f))||forms[0];
   return write(question,replies);
  }
  // Remercier des supporters en déplacement n'a de sens qu'autour d'un match à l'extérieur.
  if(facts.away===false&&(q.id==='supporters-1-0'||q.id==='supporters-1-2'))return write('Qu’attendez-vous de vos supporters à domicile ?',[
   'Qu’ils poussent dès le coup d’envoi. À nous de leur donner de quoi le faire.',
   'Qu’ils restent avec nous quand ça se complique. On en aura besoin.',
   'Du bruit. Je veux que l’adversaire n’ait pas envie de revenir.',
   'Leur présence compte. Le reste, c’est à nous de le mériter.',
   'Qu’ils crient fort, mais pas les annonces en touche.']);
  // Hors de ces situations, la banque est lue telle quelle : ses réponses répondent à sa question.
  return q;
 }
 // Joueur ou classement dont parle la conférence du jour (recrue, rumeur de départ, bilan).
 function eventFacts(s,invitation){
  const players=(s.clubs?.[s.club]?.players||[]).filter(p=>p&&nameOf(p.name)).sort((a,b)=>(b.rating||0)-(a.rating||0));
  const named=p=>p?{id:p.id,name:nameOf(p.name)}:null;
  if(invitation?.kind==='recrue')return {recruit:named(players.find(p=>p.joinedSeason===s.season&&p.joinedRound===s.round&&!p.academy&&p.trainingOrigin?.clubId!==ownId(s)))};
  if(invitation?.kind==='rumeur')return {expiring:named(expiringStar(s))};
  if(invitation?.kind!=='season_review'||!world(s))return {};
  try{const rows=CDWorldCareer.ranked(s,CDWorldCareer.leagueId(s,ownId(s))),place=rows.findIndex(r=>r.id===ownId(s));return place<0?{}:{finish:{rank:place+1,size:rows.length}};}catch(e){return {};}
 }
 // A callback is a quotation from this saved career, never a reconstruction
 // from a tone or the question bank. Its exact displayed text is archived below.
 function prepareConference(s,invitation){
  const questions=mandatory()&&!invitation?null:prepareBase(s,invitation,questionCount(s,invitation));
  if(!questions||questions.length<2)return null;
  const history=s.pressConference?.history||[],isReminder=t=>/^(Lors de notre échange de saison |La semaine dernière, vous|Il y a \d+ semaines, vous)/.test(t);
  const facts={...conferenceFacts(s),...eventFacts(s,invitation)};
  // Une relance au plus par conférence, et pas deux conférences rapprochées de suite avec la même source.
  let relanced=false;
  // Un rappel porte sur le même sujet ; jamais sur une question de match ni sur un joueur nommé (autre adversaire, autre joueur).
  const subjectOf=id=>id.slice(0,id.lastIndexOf('-')),aboutMatch=t=>/(^|\. )(Pour (le|la) [^.?]*face à |Après le \d)/.test(t);
  const tied=(base,question)=>['avant_match','phase_finale','victoire','defaite','derby'].includes(base.theme)||aboutMatch(question)||/ (vient de signer au club|est en fin de contrat|est indisponible)\./.test(question);
  const prepared=questions.map(base=>{
   const q=accorderQuestion(contextualQuestion(base,facts));
   const sources=history.filter(h=>h.journalist?.id===q.journalist.id&&h.club===s.club&&h.season===s.season&&int(h.week,0,weekOf(s)-1)&&CDPressQuestionBank.questions.some(source=>source.id===h.id&&source.theme===q.theme&&subjectOf(source.id)===subjectOf(q.id))&&text(h.questionText)&&text(h.answerText)&&!isReminder(h.questionText)&&!delegatedAt(s,{season:h.season,week:h.week,club:h.club,...(slotOf(h)?{slot:'apres'}:{})}));
   for(const h of relanced||tied(base,q.question)?[]:sources.slice().reverse().filter(x=>!aboutMatch(x.questionText))){
    // Citer une réponse proposée à nouveau mot pour mot ne relance rien.
    if(q.answers.some(a=>a.text===h.answerText))continue;
    const ago=weekOf(s)-h.week,reminder=(ago===1?'La semaine dernière':'Il y a '+ago+' semaines')+', vous m’aviez répondu : « '+h.answerText+' »'+(/[.!?]$/.test(h.answerText)?' ':'. ');
    if(history.some(p=>p.journalist?.id===q.journalist.id&&p.club===s.club&&p.season===s.season&&isReminder(p.questionText||'')&&p.questionText.includes('« '+h.answerText+' »')))continue;
    const question=reminder+q.question;if(!text(question))continue;
    relanced=true;
    return {...q,question,followUp:{context:{season:h.season,week:h.week,club:h.club},quote:h.answerText,question:h.questionText,label:'Déclaration archivée · saison '+(typeof libelleSaison==='function'?libelleSaison:String)(h.season)+' · semaine '+(h.week+1)+' · même club et même journaliste'}};
   }
   return q;
  });
  // Une question née du passé du manager (passe-manager.cjs) remplace la dernière, sauf celle qui relance une réponse.
  const duPasse=invitation&&prepared.length?passeOf(s)?.question(s,{apres:invitation.kind==='postmatch',arrivee:invitation.kind==='arrival',serie:streak(s),rival:liveResult(s)?.rival??null}):null;
  if(duPasse){
   const i=prepared.findLastIndex(q=>!q.followUp);
   if(i>=0)prepared[i]=accorderQuestion({...prepared[i],question:duPasse.question,rewritten:true,about:'passe',passe:duPasse.cle,answers:prepared[i].answers.map((a,k)=>({...a,text:duPasse.reponses[k]}))});
  }
  return assignPlayers(s,prepared,facts);
 }
 function project(){
  if(!S)return null;
  const events=CDMediaNativeAdapter.collect(S),edition=world(S)?CDWorldCareer.edition(S):null;
  const divisionIds=edition?[...edition.leagueIds,'champions','challenge','access',...(edition.leagueIds.includes('jlo-d2')?['jlo-d1-d2']:[]),...(edition.leagueIds.includes('nationale')?['access-nationale']:[])]:S.franceMode?.version===1?['elite','accession','access']:['historical'];
  const presentationNames=new Map((edition?.registry.leagues||[]).map(l=>[l.id,l.name]));
  const divisions=divisionIds.map(id=>({id,label:({elite:'Élite',accession:'Accession',access:'Barrage d’accession',prem:'Élite anglaise',urc:'Ligue intercontinentale',champions:'Coupe continentale Élite',challenge:'Coupe continentale Accession',historical:'Championnat historique','jlo-d1-d2':'Barrage Japon D1 / D2','access-nationale':'Barrage Accession / Fédérale'})[id]??presentationNames.get(id)??'Compétition',standings:events.filter(e=>e.kind==='standing'&&e.facts.divisionId===id).map(e=>copy(e.facts)),results:events.filter(e=>e.kind==='result'&&e.facts.divisionId===id).slice(-24).reverse().map(e=>({id:e.id,season:e.season,week:e.week,...copy(e.facts)})),injuries:events.filter(e=>e.kind==='injury'&&e.facts.divisionId===id).map(e=>({...copy(e.facts),playerName:S.clubs.find(c=>c.id===e.facts.clubId)?.players?.find(p=>p.id===e.facts.playerId)?.name||String(e.facts.playerId)}))})).filter(d=>d.standings.length||d.results.length||d.injuries.length);
  // Annuaire : la presse locale du club, et toute personne déjà rencontrée ailleurs.
  const local=new Set(CDPressQuestionBank.journalistsFor(CDPressQuestionBank.regionFor(S)).map(j=>j.id));
  const people=CDPressQuestionBank.journalists.filter(j=>local.has(j.id)||S.pressPeople?.contacts?.[j.id]).map(j=>{
   const c=S.pressPeople?.contacts?.[j.id],score=c?.score??0,encounters=c?.encounters??0,style=CDPressRelations.dialogueStyles[j.style];
   return {...copy(j),identityLabel:j.fictional?'Personnage fictif':'Journaliste référencé',personality:style.personality,styleLabel:style.label,score,encounters,relationLabel:CDPressRelations.relationLabel(score,encounters),memory:(c?.memory||[]).map(e=>{const h=S.pressConference?.history?.find(h=>h.journalist?.id===j.id&&h.season===e.season&&h.week===e.week&&h.club===e.club&&h.id===e.questionId&&h.answerId===e.answerId);return {...copy(e),question:h?.questionText??null,answer:h?.answerText??null,toneLabel:CDPressRelations.dialogueTones[CDPressQuestionBank.questions.find(q=>q.id===e.questionId).answers.find(a=>a.id===e.answerId).tone]};})};
  });
  const invitation=pendingInvitation(S);
  const invitations=(S.pressInvitations?.entries??[]).map(entry=>({...copy(entry),status:invitationStatus(S,entry)}));
  const lastOutcome=copy(S.pressConference?.lastOutcome??null);
  if(lastOutcome){
   const receipt=invitations.find(entry=>entry.status==='published'&&entry.id===invitationId(lastOutcome.context));
   if(receipt)lastOutcome.invitationId=receipt.id;
  }
  const questions=prepareConference(S,invitation),sit=questions?pressSituation(S,invitation):null,projected=questions?.map(q=>{
   const person=people.find(p=>p.id===q.journalist.id);
   return {...copy(q),journalist:{...copy(q.journalist),identityLabel:person.identityLabel,personality:person.personality,styleLabel:person.styleLabel},relation:{score:person.score,label:person.relationLabel,encounters:person.encounters},answers:q.answers.map(a=>{const effects=CDPressRelations.dialogueEffect(q.journalist,a.tone,q.theme,person.score,sit),mod=['crise','direction'].includes(q.theme)?2:1;const applied={morale:effects.morale*mod,media:effects.media*mod,fans:effects.fans*mod,pressure:effects.pressure*mod,relation:Math.max(-100,Math.min(100,person.score+effects.relation))-person.score,player:playerDelta(S,q,a.tone)};const signed=n=>n>=0?'+'+n:String(n);return {...copy(a),toneLabel:CDPressRelations.dialogueTones[a.tone],effects:applied,consequence:'Moral '+signed(applied.morale)+' · médias '+signed(applied.media)+' · supporters '+signed(applied.fans)+' · pression '+signed(applied.pressure)+' · relation '+signed(applied.relation)};})};
  });
  const required=mandatory()&&!!questions;
  // Courrier obligatoire à traiter (Léo, 30/11/2026) : l'invitation bloque l'avance ; le bouton rouge « ACTION À FAIRE »
  // qui remplace « Continuer » (PR #1416) ouvre ce courrier en Réception. Nul quand rien n'est dû.
  const reason=S.live&&!afterMatch(S)?'Conférence indisponible pendant un match.':required?requiredReason:
   questions?'':mandatory()?'Aucune conférence de presse prévue.':'Conférence déjà réalisée cette semaine.';
  return {context:context(S),notice:'Dialogues et personnalités simulés. Catalogue de journalistes référencés et de personnages fictifs ; aucune citation réelle. Les relations sont personnelles '+(typeof accordManager==='function'?accordManager('au coach','à la coach'):'au coach')+'.',journal:{divisions},metrics:measures(S),people,invitations,mandatoryMail:required&&invitation?{id:invitation.id,kind:'presse',route:'Réception'}:null,conference:{available:!!questions,required,invitationId:invitation?.id??null,reason,moment:questions?moment(S,invitation):null,promise:questions?promises()?.offer(S,invitation,moment(S,invitation))??null:null,questionLimit:questions?questions.length:0,situation:sit?{...sit,label:streak(S)<=-2?'Deux défaites de suite':streak(S)>=2?'Deux victoires de suite':sit.derby?'Derby':''}:null,delegation:delegationState(S,invitation,questions),memoryNotice:'Une relance cite une déclaration archivée du même journaliste, du même club et de cette saison. Une archive absente ou déjà relancée ne devient pas un souvenir inventé.',questions:projected||[]},history:copy((S.pressConference?.history||[]).slice(-40)).map(h=>({...h,...(delegatedAt(S,{season:h.season,week:h.week,club:h.club,...(slotOf(h)?{slot:'apres'}:{})})?{delegated:true}:{}),...(h.journalist&&reporter(h.journalist.id)?{journalist:signature(h.journalist.id)}:{}),question:h.questionText??null,answer:h.answerText??null})),lastOutcome};
 }
 // Série de conférences déléguées en cours : nombre de conférences consécutives tenues par l'adjoint juste avant
 // celle-ci (une conférence menée en personne remet la série à zéro).
 function delegatedRun(s){
  const seen=new Set(),order=[];
  for(const h of s.pressConference?.history||[]){const k=h.season+':'+h.week+':'+h.club+(slotOf(h)?':apres':'');if(!seen.has(k)){seen.add(k);order.push({season:h.season,week:h.week,club:h.club,...(slotOf(h)?{slot:'apres'}:{})});}}
  let n=0;
  for(let i=order.length-1;i>=0&&delegatedAt(s,order[i]);i--)n++;
  return n;
 }
 // Malus de confiance de la direction : rien aux deux premières conférences déléguées, −1 à la 3e, −2 dès la 4e.
 const delegationPenalty=run=>run>=3?2:run===2?1:0;
 function pressSituation(s,invitation){return CDV60RichPress.situation(s,{derby:moment(s,invitation)?.kind==='derby'});}
 // Publication commune : réponses du manager (press_conference) ou de l'adjoint (press_delegate).
 function publish(invitation,questions,answers,delegation){
  const scores=[...new Set(questions.map(q=>q.journalist.id))].map(journalistId=>({journalistId,before:S.pressPeople?.contacts?.[journalistId]?.score??0}));
  const before=measures(S);let penalty=0;const runBefore=delegation?delegatedRun(S):0,gauges={morale:S.morale,trust:S.trust,pressMorale:S.pressRelations?.morale,boardPressure:S.pressRelations?.boardPressure};
  check(CDV60RichPress.apply(S,answers.map(a=>a.answerId),plan(S,invitation).themes,questions.length,extraOf(S,invitation))===true,'Conférence de presse refusée.');
  if(S.pressDelegation)S.pressDelegation.delegated=S.pressDelegation.delegated.filter(e=>recorded(S,e));
  for(const [index,q] of questions.entries()){
   const archived=S.pressConference.history.find(h=>h.id===q.id&&h.season===S.season&&h.week===weekOf(S)&&h.club===S.club&&slotOf(h)===slotOf(context(S)));
   check(!!archived,'Déclaration de conférence non archivée.');
   archived.questionText=q.question;
   archived.answerText=q.answers.find(a=>a.id===answers[index].answerId).text;
  }
  const pm=passeOf(S);
  if(pm){for(const q of questions)if(q.passe)pm.questionPosee(S,q.passe);if(!delegation)S.pressRelations.fanTrust=pm.supporters(S,before.fanTrust,S.pressRelations.fanTrust);}
  // Un haut diplôme de départ : la presse pardonne moins (diplomes-manager.cjs).
  if(!delegation&&S.diplomesManager&&typeof nativeSystems!=='undefined')S.pressRelations.mediaTrust=nativeSystems.domain('diplomesManager').presse(S,before.mediaTrust,S.pressRelations.mediaTrust);
  // Et le président s'en agace un peu, avec les attributs du manager (attentes d'un haut diplôme de départ).
  if(!delegation&&S.attributsManager&&S.pressRelations.mediaTrust<before.mediaTrust&&['avance','elite'].includes(S.diplomesManager?.depart))S.pressRelations.boardPressure=Math.min(100,S.pressRelations.boardPressure+1);
  // Moral du joueur concerné par chaque question (pas pour Gabi : « rien d'autre ne bouge »).
  const players=[];
  if(!delegation&&S.satisfactionVersion===1&&typeof ensureSatisfaction==='function'){
   for(const [index,q] of questions.entries()){
    const p=q.player&&S.clubs[S.club]?.players?.find(x=>x?.id===q.player.id),sat=p&&ensureSatisfaction(p);if(!sat)continue;
    const tone=q.answers.find(a=>a.id===answers[index].answerId).tone,before=sat.score;
    sat.score=Math.max(20,Math.min(95,before+(PLAYER_TONE[q.player.news]?.[tone]??0)));
    const prior=players.find(e=>e.id===p.id);
    if(prior){prior.after=sat.score;prior.delta=prior.after-prior.before;}
    else players.push({id:p.id,name:q.player.name,news:q.player.news,before,after:sat.score,delta:sat.score-before});
   }
  }
  if(delegation){
   // Coût fixe et annoncé (décision de Léo, 18/11/2026) : la presse attendait le manager, médias −2 et relation −1
   // avec chaque journaliste présent ; rien d'autre ne bouge. Les réponses prudentes de Gabi ne rapportent rien et ne
   // coûtent rien de plus (avant : leurs effets s'ajoutaient, jusqu'à −6 en relation presse pour un après-match).
   // Le manager qui « fuit » la presse paie : dès la 3e conférence de suite déléguée, confiance de la direction −1,
   // puis −2 dès la 4e.
   S.morale=before.morale;S.trust=before.trust;
   S.pressRelations.mediaTrust=Math.max(0,before.mediaTrust+delegationCost.mediaTrust);
   S.pressRelations.fanTrust=before.fanTrust;S.pressRelations.boardPressure=before.boardPressure;
   if(Number.isFinite(gauges.pressMorale))S.pressRelations.morale=gauges.pressMorale;
   penalty=delegationPenalty(runBefore);
   if(penalty){S.trust=Math.max(0,S.trust-penalty);S.pressRelations.boardPressure=Math.min(100,S.pressRelations.boardPressure+penalty);}
   const asked=new Set(questions.map(q=>q.id)),here=e=>e.season===S.season&&e.week===weekOf(S)&&e.club===S.club&&asked.has(e.questionId);
   for(const id of new Set(questions.map(q=>q.journalist.id))){
    const c=S.pressPeople.contacts[id],start=scores.find(e=>e.journalistId===id).before,target=Math.max(-100,start+delegationCost.relation);
    const mine=c.memory.filter(here);
    for(const e of mine)e.delta=0;
    if(mine.length)mine[mine.length-1].delta=target-start;
    c.score=target;
   }
   const own=S.pressDelegation&&typeof S.pressDelegation==='object'?S.pressDelegation:{version:1,ordinary:'moi',delegated:[]};
   S.pressDelegation={version:1,ordinary:own.ordinary,delegated:[...own.delegated,{...context(S),auto:delegation.auto===true}].slice(-delegationLimit)};
  }
  const after=measures(S),delta=Object.fromEntries(Object.keys(before).map(k=>[k,after[k]-before[k]]));
  if(invitation)invitation.status='published';
  S.pressConference.lastOutcome={context:context(S),before,after,delta,exchanges:scores.map(e=>{const after=S.pressPeople.contacts[e.journalistId].score;return {...e,after,delta:after-e.before};}),...(players.length?{players}:{}),...(delegation?{delegated:true}:{})};
  if(delegation?.auto&&typeof managerMessage==='function'){
   const signed=n=>(n>=0?'+':'−')+Math.abs(n);
   managerMessage(invitation?.kind==='postmatch'?'Après-match : Gabi a répondu':'Conférence tenue par Gabi','Ton adjoint a répondu à '+questions.length+' questions sur un ton prudent. Moral '+signed(delta.morale)+' · médias '+signed(delta.mediaTrust)+' · confiance '+signed(delta.trust)+'. Les conférences importantes restent les tiennes.'+(penalty?' Conférences déléguées de suite : la direction y voit une fuite devant la presse (confiance −'+penalty+').':''),'staff','dashboard');
  }
  validate(S);return {pressOutcome:{...copy(S.pressConference.lastOutcome),...(invitation?{invitationId:invitation.id}:{})}};
 }
 // Conférence obligatoire (30/11/2026) : plus aucune délégation à l'adjoint, ni à la demande ni par réglage. Les
 // délégations d'anciennes carrières restent dans l'historique (pressDelegation.delegated) ; le réglage est ignoré.
 function delegationState(){
  return {allowed:false,reason:inPerson()};
 }
 function execute(command,payload){
  check(['press_conference','press_delegate','press_policy'].includes(command),'Commande de presse inconnue.');check(!!S,'Crée ou importe une carrière.');
  check(command==='press_conference',inPerson());
  check(!S.live||afterMatch(S),'Conférence indisponible pendant un match.');validate(S);
  const allowed=['context','answers','invitationId','promise'];
  check(keys(payload,allowed)&&keys(payload.context,['season','week','club','slot'])&&Object.keys(payload.context).length===(payload.context.slot===undefined?3:4)&&Array.isArray(payload.answers),'Paramètres de conférence de presse invalides.');
  check(JSON.stringify(context(S))===JSON.stringify({season:payload.context.season,week:payload.context.week,club:payload.context.club,...(payload.context.slot!==undefined?{slot:payload.context.slot}:{})}),'Préparation de conférence périmée.');
  const invitation=pendingInvitation(S);
  if(mandatory()||payload.invitationId!==undefined)check(!!invitation&&payload.invitationId===invitation.id,'Invitation de presse périmée ou inconnue.');
  let ancien=false,questions=prepareConference(S,invitation);check(!!questions,'Conférence déjà réalisée cette semaine.');
  // Réponses préparées avant le filtre des questions (journal ou écran d’une ancienne version) : les questions d’alors.
  const memes=qs=>!!qs&&qs.length===payload.answers.length&&qs.every((q,i)=>payload.answers[i]?.questionId===q.id);
  if(!memes(questions)&&typeof CDV60RichPress.sansFiltre==='function'){const avant=CDV60RichPress.sansFiltre(()=>prepareConference(S,invitation));if(memes(avant)){questions=avant;ancien=true;}}
  check(payload.answers.length===questions.length,'Réponses de conférence incomplètes.');
  questions.forEach((q,i)=>check(keys(payload.answers[i],['questionId','answerId'])&&payload.answers[i].questionId===q.id&&q.answers.some(a=>a.id===payload.answers[i].answerId),'Question ou réponse de conférence périmée.'));
  // Objectif public facultatif : vérifié avant la publication, annoncé juste après (même commande, même sauvegarde).
  const promise=payload.promise;
  if(promise!==undefined){check(!!promises(),'Promesses publiques indisponibles.');promises().assertChoice(S,promise,invitation);}
  const published=ancien?CDV60RichPress.sansFiltre(()=>publish(invitation,questions,payload.answers,null)):publish(invitation,questions,payload.answers,null);
  if(promise!==undefined){published.pressPromise=promises().announce(S,promise,invitation);promises().validate(S);}
  return published;
 }
 function installHooks(){
  if(typeof advanceSeason!=='function'||advanceSeason.__nativePressSeason)return true;
  const previous=advanceSeason;
  const wrapped=function(...args){const result=previous(...args);if(S?.pressRelations)while(S.pressRelations.season<S.season)S.pressRelations=CDPressRelations.nextSeason(S.pressRelations);return result;};
  wrapped.__nativePressSeason=true;advanceSeason=wrapped;return true;
 }
 // Mémoire de projection (native-systems.cjs, MEMO_DOMAINS) : la presse obligatoire est un réglage hors de S.
 const memoKey=()=>mandatory()?'1':'0';
 return {project,memoKey,validate,repairArchivedDelegations,execute,installHooks,context,observeInvitation,guardProgress,requiresConference};
}
module.exports={files,commands,factory};
