'use strict';
// IA des effectifs : saison réelle de la carrière, sans modifier le moteur rugby ni le marché des entraîneurs.
// Choix déterministes, finances en euros et salaires hebdomadaires fictifs.
const AI_ROSTER_MAX_EVENTS=180,AI_ROSTER_MAX_REPORTS=196;
function aiRosterActive(){return [1,2].includes(S?.aiRosterVersion)&&S.aiRoster?.version===S.aiRosterVersion}
function aiRosterPopulationActive(s=S){return s?.aiRosterVersion===2&&s.aiRoster?.version===2}
function aiRosterAccessibleCount(s=S){const ids=new Set();for(const c of s.clubs)for(const p of c.players)ids.add(p.id);for(const p of s.economy.freeAgents)if(p.age>=18)ids.add(p.id);return ids.size}
function aiRosterPopulationReference(s=S){
 const source=typeof CDWorldCareer!=='undefined'&&CDWorldCareer.active(s)?CDWorldCareer.edition(s).registry.clubs:
  s.commonDatabase&&typeof CDCommonRosters!=='undefined'?CDCommonRosters.clubs:s.clubs;
 return Math.max(new Set(source.flatMap(c=>c.players.map(p=>p.id))).size,aiRosterAccessibleCount(s));
}
function aiRosterFreeAgentLimit(s=S){return aiRosterPopulationActive(s)?Math.min(1900,Math.max(180,s.clubs.length*20)):60}
// Explicit opt-in only. The caller owns persistence and its transaction/rollback.
function enablePopulationPolicy(){
 if(!S||!aiRosterActive()||aiRosterPopulationActive()||S.live||S.phase!=='league'||Object.keys(S.economy?.talks||{}).length)return false;
 S.aiRosterVersion=2;S.aiRoster.version=2;
 S.aiRoster.population={lastPoolSeason:0,referenceAccessible:aiRosterPopulationReference(),history:[]};
 S.economy.freeAgents=[...new Map([...S.economy.freeAgents,...S.market].map(p=>[p.id,p])).values()];
 aiRosterTrimFreeAgents();S.market=aiRosterMarketPool([]);
 return true;
}
function aiRosterSetup(){
 if(!S||!S.economy)return false;
 S.aiRosterVersion=2;
 S.aiRoster={version:2,population:{lastPoolSeason:0,referenceAccessible:aiRosterPopulationReference(),history:[]},lastContracts:0,lastIntake:0,lastRecruitment:null,
  events:[],reports:[],academies:S.clubs.filter(c=>c.id!==S.club).map(c=>({clubId:c.id,players:[],intakeSeason:0}))};
 return true;
}
function aiRosterEnable(){
 if(!S||aiRosterActive()||S.live||S.phase!=='league'||Object.keys(S.economy?.talks||{}).length)return false;
 aiRosterSetup();S.economy.freeAgents=[...new Map([...S.economy.freeAgents,...S.market].map(p=>[p.id,p])).values()];aiRosterTrimFreeAgents();S.market=aiRosterMarketPool([]);save();render();return true;
}
function aiRosterReport(clubId,season=S.season){
 const state=S.aiRoster;
 let r=state.reports.find(x=>x.clubId===clubId&&x.season===season);
 if(!r){r={clubId,season,renewed:0,released:0,retired:0,recruited:0,promoted:0,emergency:0,fees:0};
  state.reports.push(r);state.reports=state.reports.slice(-AI_ROSTER_MAX_REPORTS)}
 return r;
}
function aiRosterEvent(clubId,kind,p,fee=0){
 const r=aiRosterReport(clubId);
 if(kind==='renew')r.renewed++;
 if(kind==='release')r.released++;
 if(kind==='retire')r.retired++;
 if(kind==='recruit')r.recruited++;
 if(kind==='promote')r.promoted++;
 if(kind==='emergency')r.emergency++;
 r.fees+=fee;
 S.aiRoster.events.unshift({season:S.season,clubId,kind,playerId:p.id,name:p.name,
  salary:p.salary,fee});
 S.aiRoster.events=S.aiRoster.events.slice(0,AI_ROSTER_MAX_EVENTS);
}
// Effectif visé par un club géré : sa taille réelle à la création (registre ou
// base commune), bornée entre le plancher de 40 professionnels et 58. Sans
// référence ou en politique v1, l'ancienne cible indicative de 37.
const AI_ROSTER_TARGET_MIN=40,AI_ROSTER_TARGET_MAX=58,AI_ROSTER_SEASON_RECRUITS=6;
function aiRosterTarget(c,s=S){
 // La politique historique (population v1) garde ses seuils figés.
 const reference=aiRosterPopulationActive(s)&&typeof professionalReferenceSize==='function'?professionalReferenceSize(c,s):null;
 if(reference===null)return 37;
 return clamp(reference,AI_ROSTER_TARGET_MIN,Math.min(AI_ROSTER_TARGET_MAX,professionalCapacity(c,s)-2));
}
// Plafond des recrues de la saison : 2 comme avant, davantage pour combler un
// effectif sous sa cible (au plus 6).
function aiRosterSeasonRecruitLimit(c){
 if(aiRosterTarget(c)===37)return 2;
 return clamp(2+Math.max(0,aiRosterTarget(c)-c.players.length),2,AI_ROSTER_SEASON_RECRUITS);
}
function aiRosterPayroll(c){return c.players.reduce((sum,p)=>sum+p.salary,0)}
function aiRosterWageLimit(c){
 const info=worldActive()?worldClub(c.id):null;
 const liquidity=Math.max(0,c.cash-(info?.debt||0));
 // 1 M€ de liquidité nette au-dessus de 1,5 M€ ouvre 11 111 € de salaires hebdomadaires.
 const limit=clamp(Math.round(235000+Math.max(0,liquidity-1500000)/90),215000,335000);
 // Avec une cible d'effectif, un club peut compléter son groupe à son salaire moyen actuel :
 // l'ancienne fourchette fixe, sous la masse de départ de nombreux clubs, les empêchait de
 // remplacer leurs départs. La règle des salaires (drapeau) remplace cette limite.
 const goal=aiRosterTarget(c);
 if(goal===37||!c.players.length)return limit;
 return Math.max(limit,Math.round(aiRosterPayroll(c)/c.players.length*goal));
}
// Plafond salarial de la ligue (masse hebdomadaire) et salaire plancher d'un contrat : aucun plafond
// ici ; le budget de saison (club-budget.cjs) les remplace pour les carrières marquées.
function aiRosterLeagueCap(c){return Infinity}
function aiRosterFloorWage(c){return 1000}
function aiRosterCapTally(kind,c){if(typeof nativeClubDirections!=='undefined')nativeClubDirections.tally('plafond:'+kind,c.id)}
// Un joueur peut partir sans découvrir un poste : chaque poste naturel qu'il tient en garde au moins trois autres.
// Effectifs, besoins et renforts se comptent au poste naturel (naturalSlot) : le moteur natif élargit slotEligible
// aux dépannages (postes 4 à 15), que seule la feuille de match (buildSheet) utilise.
function aiRosterReleasable(c,p,gone){
 for(let slot=0;slot<15;slot++)if(naturalSlot(p,slot)&&
  c.players.filter(q=>q.id!==p.id&&!gone.has(q.id)&&naturalSlot(q,slot)).length<3)return false;
 return true;
}
// Faire de la place sous le plafond, comme un vrai club : libérer (au plus deux) joueurs parmi les moins
// utiles et bien payés, sans découvrir de poste. replaceCost : salaire de qui les remplace. Rien n'est fait
// si la place obtenue ne suffit pas.
function aiRosterRoomPicks(c,needed,keep=new Set(),replaceCost=0){
 if(!(needed>0))return [];
 const floor=aiRosterFloorWage(c),loaned=new Set((S.clubDirections?.loans||[]).map(l=>l.playerId).concat((typeof pretsProsSortants==='function'?pretsProsSortants(S):[]).map(l=>l.id)));
 const pool=c.players.filter(p=>!keep.has(p.id)&&!loaned.has(p.id)&&p.salary>Math.max(floor*2,replaceCost))
  .sort((a,b)=>aiRosterPriority(c,a)-aiRosterPriority(c,b)||b.salary-a.salary||a.id.localeCompare(b.id));
 const gone=new Set(),picks=[];let freed=0;
 for(const p of pool){
  if(picks.length>=2||freed>=needed)break;
  if(!aiRosterReleasable(c,p,gone))continue;
  gone.add(p.id);picks.push(p);freed+=p.salary-replaceCost;
 }
 return freed<needed?null:picks;
}
function aiRosterReleaseForRoom(c,p){
 p.formerClub=c.name;p.price=Math.round(p.salary*2/1000)*1000;p.contractEnd=null;p.condition=100;p.injury=0;
 if(p.population)p.population.availableSince=S.season;
 S.economy.freeAgents.push(p);aiRosterEvent(c.id,'release',p);aiRosterCapTally('liberation',c);
}
function aiRosterMakeRoom(c,needed,keep=new Set(),replaceCost=0){
 const picks=aiRosterRoomPicks(c,needed,keep,replaceCost);
 if(!picks)return false;
 if(!picks.length)return true;
 c.players=c.players.filter(p=>!picks.includes(p));
 for(const p of picks)aiRosterReleaseForRoom(c,p);
 return true;
}
// Masse tenue (décision de Léo du 29/12/2026, marque masseTenue) : un club géré ne dépasse jamais ce qu'il s'autorise en
// salaires (sa limite, au plus le plafond de sa ligue). Budget de saison Monde seulement (club-budget.cjs remplace ces deux
// fonctions). Avant : dans les championnats sans plafond de ligue, une prolongation coûtait au moins 1 000 € par semaine
// (salaire moyen en deuxième division anglaise : 460 €) et n'était jamais ramenée sous la limite.
function aiRosterMasseTenue(){return false}
function aiRosterMasseMax(c){return aiRosterMasseTenue()?Math.min(aiRosterWageLimit(c),aiRosterLeagueCap(c)):aiRosterLeagueCap(c)}
// Salaires des joueurs mis de côté pendant les prolongations du 1er juillet (calendrier-mutations.cjs) : le club les paie encore.
let aiRosterHorsMasse=null;
// Après ses prolongations, un club au-dessus de sa limite : 1) rabote les hausses, au plus 15 % sous l'ancien salaire ;
// 2) laisse partir les moins utiles de ses joueurs en fin de contrat, jamais un titulaire ni un poste à découvert ;
// 3) libère un ou deux remplaçants encore sous contrat (davantage seulement si cela ne suffit pas). Travaille sur la copie du club ; bas(p) : salaire le plus bas accepté.
function aiRosterTenirMasse(c,actions,contracts,releasedIds,tallies,titulaires,bas){
 const dessus=()=>aiRosterPayroll(c)+(aiRosterHorsMasse?.get(c.id)||0)-aiRosterMasseMax(c);
 let trop=dessus();
 if(trop<=0)return;
 const renouveles=()=>actions.filter(a=>a.kind==='renew'),fiche=id=>c.players.find(q=>q.id===id);
 const marges=renouveles().map(a=>({a,marge:Math.max(0,a.salary-bas(a.p))})),total=marges.reduce((n,x)=>n+x.marge,0),part=total>0?Math.min(1,trop/total):0;
 for(const {a,marge} of marges)if(marge>0){a.salary=Math.max(bas(a.p),Math.floor((a.salary-part*marge)/10)*10);fiche(a.p.id).salary=a.salary;}
 if(part>0)tallies.push('renouvellement-baisse');
 trop=dessus();
 const minimum=typeof nativeProfessionalDepth!=='undefined'?nativeProfessionalDepth.minimum:0;
 // Sous l'effectif minimal, un partant est remplacé par un complément au plancher : seule la différence compte.
 const remplacement=()=>c.players.length<=minimum?aiRosterFloorWage(c):0;
 for(const a of renouveles().sort((x,y)=>aiRosterPriority(c,x.p)-aiRosterPriority(c,y.p)||x.p.id.localeCompare(y.p.id))){
  if(trop<=0)break;
  const p=fiche(a.p.id);
  if(titulaires.has(p.id)||p.salary<=remplacement()*1.5||!aiRosterReleasable(c,p,new Set()))continue;
  trop-=p.salary-remplacement();
  c.players=c.players.filter(q=>q!==p);c.cash+=a.fee;releasedIds.add(p.id);
  actions.splice(actions.indexOf(a),1,{kind:'release',p:contracts.get(p.id),fee:a.fee});
 }
 if(trop<=0)return;
 const garde=new Set([...titulaires,...renouveles().map(a=>a.p.id),...c.players.filter(p=>p.joinedSeason>S.season).map(p=>p.id)]);
 // Deux départs ne suffisent pas : un de plus à la fois, tant qu'un remplaçant peut partir.
 for(let n=0;n<8&&trop>0;n++){
  let picks=aiRosterRoomPicks(c,trop,garde,remplacement());
  if(!picks)picks=aiRosterRoomPicks(c,1,garde,remplacement());
  if(!picks?.length){tallies.push('masse-au-dessus');return;}
  c.players=c.players.filter(q=>!picks.includes(q));
  for(const q of picks){releasedIds.add(q.id);actions.push({kind:'room',p:q});}
  trop=dessus();
 }
}
// Renfort signé en pleine saison faute de joueurs pour la feuille de match (france-career.js, ensureAISheet).
function aiRosterSalaireUrgence(c,p){
 return Math.min(p.salary,Math.max(aiRosterFloorWage(c),Math.floor((aiRosterMasseMax(c)-aiRosterPayroll(c))/10)*10));
}
// Feuille complétée : si les renforts, même au plancher, font dépasser la limite, le club se sépare des moins utiles des joueurs
// hors de la feuille, sans découvrir de poste ni passer sous son effectif minimal ; sinon d'un remplaçant bien payé.
function aiRosterApresUrgence(c,feuille){
 const trop=()=>aiRosterPayroll(c)-aiRosterMasseMax(c);
 if(trop()<=0)return;
 const minimum=typeof nativeProfessionalDepth!=='undefined'?nativeProfessionalDepth.minimum:0,pretes=aiRosterPretes();
 const garde=new Set([...feuille,...aiRosterTitulaires(c).filter(Boolean).map(p=>p.id),...c.players.filter(p=>pretes.has(p.id)||aiRosterEngage(p)).map(p=>p.id)]);
 for(const p of c.players.filter(p=>!garde.has(p.id)).sort((a,b)=>aiRosterPriority(c,a)-aiRosterPriority(c,b)||(a.id<b.id?-1:1))){
  if(trop()<=0||c.players.length<=minimum)break;
  if(!aiRosterReleasable(c,p,new Set()))continue;
  c.players=c.players.filter(q=>q!==p);aiRosterReleaseForRoom(c,p);
 }
 if(trop()>0&&!aiRosterMakeRoom(c,trop(),garde,c.players.length<=minimum?aiRosterFloorWage(c):0)&&typeof budgetMasseArrondir==='function')budgetMasseArrondir(c,.01);
}
// Arrivée d'un joueur chez un club géré : sous sa limite, rien ne change. En urgence (poste non couvert),
// l'espoir ou le renfort signe au plancher ou à ce qui reste sous la limite ; le club peut frôler sa
// propre limite (compté), libère un joueur moins utile s'il le faut, et ne franchit jamais le plafond.
function aiRosterFitWage(c,p,urgent=false){
 const payroll=aiRosterPayroll(c),limit=aiRosterWageLimit(c),cap=aiRosterLeagueCap(c),own=Math.min(limit,cap);
 if(payroll+p.salary<=own)return true;
 if(!urgent)return false;
 // Sans plafond de ligue (politique historique), l'urgence passe comme avant.
 if(!Number.isFinite(cap))return true;
 const wage=Math.min(p.salary,Math.max(aiRosterFloorWage(c),Math.floor((own-payroll)/10)*10));
 if(payroll+wage>cap&&!aiRosterMakeRoom(c,payroll+wage-cap,new Set([p.id]))){aiRosterCapTally('urgence-refusee',c);return false}
 if(wage<p.salary){p.salary=wage;aiRosterCapTally('contrat-plancher',c)}
 if(aiRosterPayroll(c)+p.salary>limit)aiRosterCapTally('urgence-limite-club',c);
 return true;
}
// Règles du marché IA d'une action du journal (worker.cjs, vMarche) : une ligne sans marque, écrite par le moteur
// de main se rejoue avec les règles de main (renouvellements, place sous le plafond, indemnité plafonnée et second
// acheteur). Hors rejeu : règles actuelles. Les retours de prêt suivent toujours les règles de main.
function aiMarcheReglesMain(){return globalThis.nativeReglesMarcheJournal===0}
function aiRosterContracts(){
 if(!aiRosterActive()||S.aiRoster.lastContracts===S.season)return false;
 S.aiRoster.lastContracts=S.season;
 const e=S.economy;
 if(aiMarcheReglesMain())aiRosterContractsMain(e);
 else aiRosterContractsMarche(e);
 // Les joueurs libérés deviennent accessibles par les systèmes de marché existants.
 if(aiRosterPopulationActive())aiRosterTrimFreeAgents();
 else e.freeAgents=[...new Map(e.freeAgents.map(p=>[p.id,p])).values()].slice(-60);
 return true;
}
// Renouvellements des contrats des clubs IA, règles de main (ligne du journal sans marque vMarche).
function aiRosterContractsMain(e){
 for(const c of S.clubs){
  if(c.id===S.club)continue;
  let payroll=aiRosterPayroll(c),released=0;
  const expiry=c.players.filter(p=>p.contractEnd<=S.season).sort((a,b)=>
   aiRosterPriority(c,b)-aiRosterPriority(c,a)||a.id.localeCompare(b.id));
  const maxRelease=Math.min(5,Math.max(1,Math.floor(expiry.length*.45)));
  const releasedIds=new Set();
  for(const p of expiry){
   let salary=clamp(Math.round(p.salary*(p.age>=32?.97:p.age<=27?1.04:1.01)/100)*100,1000,100000);
   const fee=Math.round(p.salary*2/1000)*1000;
   const essential=c.players.length-releasedIds.size<=aiRosterTarget(c)-9||
    [0,1,2].some(slot=>naturalSlot(p,slot)&&
      c.players.filter(q=>!releasedIds.has(q.id)&&q.id!==p.id&&q.contractEnd>S.season&&naturalSlot(q,slot)).length<2);
   const merit=aiRosterPriority(c,p)>=c.base-4;
   const funded=c.cash>=fee+350000;
   // Un joueur accepte au plus 15 % de baisse pour rester ; jamais sous le plancher.
   const others=payroll-p.salary,lowest=Math.min(salary,Math.max(aiRosterFloorWage(c),Math.round(p.salary*.85/100)*100));
   const own=Math.min(aiRosterWageLimit(c),aiRosterLeagueCap(c));
   const capped=Number.isFinite(aiRosterLeagueCap(c));
   const maintain=essential||released>=maxRelease||(merit&&others+(capped?lowest:salary)<=(capped?own:aiRosterWageLimit(c)));
   let keepIt=maintain&&funded&&p.age+1<p.dev.retireAge;
   // Ligue plafonnée (budget de saison) seulement : la politique historique reste à l'identique.
   if(capped&&keepIt&&others+salary>own){
    if(others+lowest<=own){salary=Math.max(lowest,Math.floor((own-others)/100)*100);if(salary<p.salary)aiRosterCapTally('renouvellement-baisse',c)}
    else if(!essential)keepIt=false;
    else{
     // Indispensable (poste ou effectif à découvert) : la limite du club peut être frôlée, le plafond jamais.
     const cap=aiRosterLeagueCap(c),keep=new Set([...expiry.map(q=>q.id),...releasedIds]);
     if(others+lowest>cap&&aiRosterMakeRoom(c,others+lowest-cap,keep))payroll=aiRosterPayroll(c)-[...releasedIds].reduce((n,id)=>n+(c.players.find(q=>q.id===id)?.salary||0),0)+p.salary;
     const rest=payroll-p.salary;
     if(rest+lowest<=cap){salary=Math.max(lowest,Math.min(salary,Math.floor((cap-rest)/100)*100));
      if(rest+salary>aiRosterWageLimit(c))aiRosterCapTally('urgence-limite-club',c);}
     else{keepIt=false;aiRosterCapTally('renouvellement-refuse',c)}
    }
   }
   if(keepIt){
    c.cash-=fee;payroll+=salary-p.salary;p.salary=salary;p.contractEnd=S.season+(p.age<30?2:1);
    aiRosterEvent(c.id,'renew',p,fee);
   }else{
    releasedIds.add(p.id);released++;payroll-=p.salary;
    p.formerClub=c.name;p.price=fee;p.contractEnd=null;p.condition=100;p.injury=0;
    if(p.population)p.population.availableSince=S.season;
    e.freeAgents.push(p);
    aiRosterEvent(c.id,'release',p);
   }
  }
  if(releasedIds.size)c.players=c.players.filter(p=>!releasedIds.has(p.id));
 }
}
// Renouvellements des contrats des clubs IA, règles actuelles.
function aiRosterContractsMarche(e){
 const decisions=[];
 for(const club of S.clubs){
  if(club.id===S.club)continue;
  // Effectif réel du club, joueurs prêtés chez lui compris, comme main ; copie de travail jusqu'à la publication.
  const c={...club,players:club.players.slice()};
  let payroll=aiRosterPayroll(c),released=0;
  const contracts=new Map();
  c.players=c.players.map(p=>{
   if(!(p.contractEnd<=S.season))return p;
   contracts.set(p.id,p);
   return {...p};
  });
  const expiry=c.players.filter(p=>contracts.has(p.id)).sort((a,b)=>
   aiRosterPriority(c,b)-aiRosterPriority(c,a)||a.id.localeCompare(b.id));
  const tenue=aiRosterMasseTenue(),plancher=tenue?aiRosterFloorWage(c):1000,pas=tenue?10:100;
  if(!expiry.length&&!tenue)continue;
  // Titulaires (les 15 meilleurs au poste, marque prolongeTitulaires) : prolongés en priorité, comme un joueur indispensable ;
  // le club peut frôler sa limite de salaires, jamais le plafond de la ligue. Avant : un titulaire partait libre faute de place
  // sous la limite (dépassement médian de 414 €/semaine) ou au mérite (âge), et signait presque gratuitement ailleurs.
  const titulaires=globalThis.nativeAncienProlongeTitulaires===true?new Set():new Set(c.players.slice().sort((a,b)=>roleNote(b)-roleNote(a)||a.id.localeCompare(b.id)).slice(0,15).map(p=>p.id));
  const maxRelease=Math.min(5,Math.max(1,Math.floor(expiry.length*.45)));
  const releasedIds=new Set(),actions=[],tallies=[];
  for(const p of expiry){
   let salary=clamp(Math.round(p.salary*(p.age>=32?.97:p.age<=27?1.04:1.01)/pas)*pas,plancher,100000);
   const fee=Math.round(p.salary*2/1000)*1000;
   const essential=titulaires.has(p.id)||c.players.length<=aiRosterTarget(c)-9||
    [0,1,2].some(slot=>naturalSlot(p,slot)&&
      c.players.filter(q=>q.id!==p.id&&q.contractEnd>S.season&&naturalSlot(q,slot)).length<2);
   const merit=aiRosterPriority(c,p)>=c.base-4;
   const funded=c.cash>=fee+350000;
   // Un joueur accepte au plus 15 % de baisse pour rester ; jamais sous le plancher.
   const others=payroll-p.salary,lowest=Math.min(salary,Math.max(aiRosterFloorWage(c),Math.round(p.salary*.85/100)*100));
   // Masse tenue : le club choisit d'abord qui il veut garder ; la masse se règle ensuite d'un bloc (aiRosterTenirMasse).
   const own=tenue?Infinity:Math.min(aiRosterWageLimit(c),aiRosterLeagueCap(c));
   const capped=!tenue&&Number.isFinite(aiRosterLeagueCap(c));
   const maintain=essential||released>=maxRelease||(merit&&(tenue||others+(capped?lowest:salary)<=(capped?own:aiRosterWageLimit(c))));
   let keepIt=maintain&&funded&&p.age+1<p.dev.retireAge;
   // Ligue plafonnée (budget de saison) seulement : la politique historique reste à l'identique.
   if(capped&&keepIt&&others+salary>own){
    if(others+lowest<=own){salary=Math.max(lowest,Math.floor((own-others)/100)*100);if(salary<p.salary)tallies.push('renouvellement-baisse')}
    else if(!essential)keepIt=false;
    else{
     // Indispensable (poste ou effectif à découvert) : la limite du club peut être frôlée, le plafond jamais.
     const cap=aiRosterLeagueCap(c),keep=new Set(expiry.map(q=>q.id));
     if(others+lowest>cap){
      const picks=aiRosterRoomPicks(c,others+lowest-cap,keep);
      if(picks){
       const remaining=c.players.filter(q=>!picks.includes(q));
       if(aiRosterPayroll({players:remaining})-p.salary+lowest<=aiRosterLeagueCap({...c,players:remaining})){
        c.players=remaining;
        payroll=aiRosterPayroll(c);
        for(const q of picks){releasedIds.add(q.id);actions.push({kind:'room',p:q})}
       }
      }
     }
     // Après une libération, chaque salaire restant entre une seule fois dans la masse.
     const rest=payroll-p.salary,plafond=aiRosterLeagueCap(c);
     if(rest+lowest<=plafond){salary=Math.max(lowest,Math.min(salary,Math.floor((plafond-rest)/100)*100));
      if(rest+salary>aiRosterWageLimit(c))tallies.push('urgence-limite-club');}
     else{keepIt=false;tallies.push('renouvellement-refuse')}
    }
   }
   if(keepIt){
    c.cash-=fee;payroll+=salary-p.salary;p.salary=salary;p.contractEnd=S.season+(p.age<30?2:1);
    actions.push({kind:'renew',p:contracts.get(p.id),salary,contractEnd:p.contractEnd,fee});
   }else{
    releasedIds.add(p.id);released++;payroll-=p.salary;
    c.players=c.players.filter(q=>q!==p);
    actions.push({kind:'release',p:contracts.get(p.id),fee});
   }
  }
  if(tenue)aiRosterTenirMasse(c,actions,contracts,releasedIds,tallies,titulaires,p=>Math.max(plancher,Math.ceil(p.salary*.85/10)*10));
  decisions.push({club,cash:c.cash,releasedIds,actions,tallies});
 }
 // Les mouvements et primes ne sont publiés qu'une fois toutes les décisions prises.
 decisions.sort((a,b)=>a.club.id-b.club.id);
 for(const {club,cash,releasedIds,actions,tallies} of decisions){
  club.cash=cash;
  for(const kind of tallies)aiRosterCapTally(kind,club);
  for(const {kind,p,salary,contractEnd,fee} of actions){
   if(kind==='renew'){
    p.salary=salary;p.contractEnd=contractEnd;
    aiRosterEvent(club.id,'renew',p,fee);
   }else if(kind==='room'){
    aiRosterReleaseForRoom(club,p);
   }else{
    p.formerClub=club.name;p.price=fee;p.contractEnd=null;p.condition=100;p.injury=0;
    if(p.population)p.population.availableSince=S.season;
    e.freeAgents.push(p);
    aiRosterEvent(club.id,'release',p);
   }
  }
  if(releasedIds.size)club.players=club.players.filter(p=>!releasedIds.has(p.id));
 }
}
function aiRosterPriority(c,p){
 const role=roleNote(p),age=p.age;
 return role+(age<=25?8:age>=33?-13:age>=30?-5:0)-
  (p.dev.retireAge-age<=2?10:0);
}
function aiRosterRetirement(p,owner){
 if(!aiRosterActive()||!owner||owner.id===S.club)return false;
 aiRosterEvent(owner.id,'retire',p);
 return true;
}
function aiRosterAcademy(c){
 return S.aiRoster.academies.find(a=>a.clubId===c.id);
}
function aiRosterPromote(c,slot,emergency=false){
 if((c.players.length>=Math.max(40,aiRosterTarget(c))||professionalPlaces(c)<=0))return false;
 const a=aiRosterAcademy(c);if(!a)return false;
 const eligible=a.players.filter(p=>p.age>=18&&naturalSlot(p,slot))
  .sort((x,y)=>fitScore(y,FAMILIES[slot])-fitScore(x,FAMILIES[slot])||x.id.localeCompare(y.id));
 const p=eligible[0];if(!p)return false;
 if(!aiRosterFitWage(c,p,emergency))return false;
 a.players=a.players.filter(x=>x.id!==p.id);
 p.academy=false;p.contractEnd=S.season+2;p.joinedSeason=S.season;p.joinedRound=S.round;
 c.players.push(p);aiRosterEvent(c.id,'promote',p);
 return true;
}
// Promotions au mérite (décision de Léo du 12/11/2026) : comme un vrai club, l'ordinateur
// promeut un espoir de 18 ans ou plus quand son niveau approche celui du moins bon pro de sa
// famille de postes, ou quand c'est un crack de 19 ans ou plus, s'il reste une place pro
// et de la masse salariale. Pas de quota par saison : seules les places limitent.
function aiRosterMeritPromotions(c){
 if(!aiRosterPopulationActive())return 0;
 const a=aiRosterAcademy(c);if(!a)return 0;
 let count=0;
 const ranked=a.players.filter(p=>p.age>=18&&!p.injury).sort((x,y)=>(niveauMatch(y)-niveauMatch(x))||x.id.localeCompare(y.id));
 for(const p of ranked){
  if(professionalPlaces(c)<=0||c.players.length>=Math.max(40,aiRosterTarget(c)))break;
  const peers=c.players.filter(q=>q.fam===p.fam).map(q=>niveauMatch(q));
  const weakest=peers.length?Math.min(...peers):0;
  const crack=p.age>=19&&(p.dev?.potential??0)>=88;
  if(!(niveauMatch(p)>=weakest-2||crack))continue;
  if(!aiRosterFitWage(c,p,false))continue;
  a.players=a.players.filter(x=>x.id!==p.id);
  p.academy=false;p.contractEnd=S.season+2;p.joinedSeason=S.season;p.joinedRound=S.round;
  c.players.push(p);aiRosterEvent(c.id,'promote',p);count++;
 }
 return count;
}
function aiRosterYouthIntake(){
 if(aiRosterPopulationActive())return aiRosterPopulationYouthIntake();
 if(!aiRosterActive()||S.aiRoster.lastIntake===S.season)return false;
 S.aiRoster.lastIntake=S.season;
 // L’accueil suit le changement d’année, mais le vieillissement clôt la saison précédente.
 const completedSeason=S.aiRoster.academyAgingVersion===1?S.season-1:S.season;
 for(const c of S.clubs){
  if(c.id===S.club)continue;
  const a=aiRosterAcademy(c),info=worldActive()?worldClub(c.id):null;
  // Les 15 postes recoivent chaque annee un nouvel Espoir. Les profils precedents
  // conservent leur suivi jusqu'a 21 ans, sauf promotion professionnelle.
  for(const p of a.players){
   ageDevelopmentPlayer(p,completedSeason);
   growPlayer(p,(.65+Math.max(0,(info?.facilities||2)-2)*.08)*ageGrowth(p),false);
  }
  a.players=a.players.filter(p=>p.age<=21&&p.age<p.dev.retireAge);
  for(let k=0;k<15;k++){
   const slot=(c.id*3+S.season*7+k)%15;
   const p=academyPlayer(c.id,slot,S.season,300+k,false,c);
   a.players.push(p);
  }
  // Plafond quinquennal : aucun recrutement fantome, anciens profils preservés.
  a.players=a.players.slice(-75);
  a.intakeSeason=S.season;
  let sh=buildSheet(c),serial=0;
  for(let slot=0;slot<23;slot++){
   const target=slot>=15?[1,0,2,3,5,8,9,10][slot-15]:slot;
   if(slot<15?sh.lineup[slot]:sh.bench[slot-15])continue;
   if(aiRosterPromote(c,target,true)){sh=buildSheet(c);continue}
   // Seul le manque de joueur éligible à une feuille réglementaire déclenche un renfort d'urgence.
   const p=academyPlayer(c.id,target,S.season,100+serial++,true);
   p.rating=clamp(c.base-15+seedHash(p.id)%9,54,82);
   delete p.skills;ensureSkills(p);delete p.dev;ensureDevelopment(p);
   if(!aiRosterFitWage(c,p,true))continue;
   p.contractEnd=S.season+2;p.academy=false;c.players.push(p);
   aiRosterEvent(c.id,'emergency',p);sh=buildSheet(c);
  }
  const priority=recruitmentNeeds(c).filter(x=>x.score>=45).slice(0,4);
  for(const n of priority){
   if(c.players.length>=33)break;
   aiRosterPromote(c,n.slot,false);
  }
  const candidates=c.players.slice().sort((x,y)=>y.rating-x.rating).slice(0,23);
  const average=candidates.reduce((sum,p)=>sum+p.rating,0)/Math.max(1,candidates.length);
  const target=clamp(Math.round(average*.75+(info?.reputation??c.base)*.25),57,95);
  c.base=clamp(c.base+clamp(target-c.base,-2,2),57,95);
 }
 return true;
}
function aiRosterRecruitmentChoice(c,targets){
 if(!worldActive()||!targets.length)return null;
 const info=worldClub(c.id);
 if(!info||info.debt>=2000000)return null;
 const pool=targets.filter(t=>CDReputation.recruitmentReach({
  clubReputation:info.reputation,playerReputation:clamp(Math.round(t.evidence.noteMin),0,100),tolerance:15
 }).reachable).map(t=>({id:t.p.id,pos:t.need.pos,fee:t.finance.fee,wage:t.p.salary,
  rating:clamp(Math.round(t.evidence.noteMin),0,100)}));
 const choice=CDClubAI.decideClub({cash:Math.max(0,c.cash-400000),
  wageRoom:Math.max(0,aiRosterWageLimitFenetre(c)-aiRosterPayroll(c)),
  needs:[...new Set(targets.map(t=>t.need.pos))],candidates:pool}).candidate;
 return choice?targets.find(t=>t.p.id===choice.id)||null:null;
}
// Fenêtre de marché : tous les clubs éligibles préparent une proposition avant
// que l'un d'eux ne signe. Un joueur ne peut être attribué qu'à un seul club.
// L'arbitrage porte sur les besoins réels et les liquidités ; pas sur les notes
// secrètes d'un joueur non observé ni sur un tirage aléatoire supplémentaire.
function aiRosterAuctionWinner(offers){
 if(!offers.length)return null;
 return offers.slice().sort((a,b)=>b.priority-a.priority||
  b.cashBuffer-a.cashBuffer||a.clubId-b.clubId)[0];
}
// Libres et clubs gérés (piste C2, choix de Léo du 21/12/2026, marque clubsGeresLibres ; réglages affaires-transferts.json
// libre.clubsGeres) : pendant une fenêtre de recrutement, la cellule de recrutement d'un club géré évalue la vraie note d'un libre à
// ±ecartNote près (écart fixe par joueur et par club, sans tirage), au lieu de la déduire de son salaire ; et sa limite de salaire
// s'élargit de margeFenetre pour signer un libre. Sans la marque : estimation par le salaire et limite seule.
function aiRosterLibresReglages(){
 const r=typeof nativeAffairesReglages!=='undefined'?nativeAffairesReglages?.libre?.clubsGeres:null;
 return r&&globalThis.nativeAncienClubsGeresLibres!==true?r:null;
}
function aiRosterEvidenceLibre(c,p){
 const r=aiRosterLibresReglages();
 if(!r||!Number.isFinite(p.rating))return recruitmentEvidence(p,false);
 const e=r.ecartNote,n=clamp(p.rating+seedHash(p.id+':'+c.id)%(2*e+1)-e,0,100);
 return {seen:false,stale:false,noteMin:clamp(n-e,0,100),noteMax:clamp(n+e,0,100),potentialMin:null,potentialMax:null,quality:n,label:'Évaluation de la cellule de recrutement'};
}
function aiRosterWageLimitFenetre(c){
 const r=aiRosterLibresReglages(),l=aiRosterWageLimit(c);
 return r?Math.round(l*(1+r.margeFenetre)):l;
}
// Garde (piste C2, décision de Léo du 21/12/2026) : pendant la fenêtre, les clubs gérés laissent les meilleurs libres
// (note réglée, au plus « nombre ») qui accepteraient notre club, pour qu'il en reste toujours à notre portée.
function aiRosterLibresGardes(pool){
 const g=aiRosterLibresReglages()?.garde;
 if(!g)return new Set();
 return new Set(pool.filter(p=>p.rating>=g.note&&!(typeof vedetteRefus==='function'&&vedetteRefus(p)))
  .sort((a,b)=>b.rating-a.rating||(a.id<b.id?-1:a.id>b.id?1:0)).slice(0,g.nombre).map(p=>p.id));
}
// Libres de valeur (choix de Léo du 28/12/2026, marque libresDeValeur ; réglages affaires-transferts.json libre.deValeur) :
// pendant une fenêtre, un club géré signe un libre nettement meilleur que son titulaire au poste, même à 40 joueurs ou plus
// (jamais au-delà de sa capacité), dans sa trésorerie et sa limite de salaires, en libérant au besoin un ou deux remplaçants.
function aiRosterValeurReglages(){
 const r=typeof nativeAffairesReglages!=='undefined'?nativeAffairesReglages?.libre?.deValeur:null;
 return r&&globalThis.nativeAncienLibresDeValeur!==true?r:null;
}
// Titulaires d'un club : le meilleur encore disponible à chaque poste naturel, joueur par joueur.
function aiRosterTitulaires(c){
 const ranked=c.players.slice().sort((a,b)=>b.rating-a.rating||(a.id<b.id?-1:a.id>b.id?1:0)),pris=new Set();
 return Array.from({length:15},(_,slot)=>{const q=ranked.find(x=>!pris.has(x.id)&&naturalSlot(x,slot));if(q)pris.add(q.id);return q||null;});
}
// Clubs qui veulent ce libre, le plus prestigieux d'abord ; « libres » : départs nécessaires sous la limite de salaires.
function aiRosterValeurOffres(p,clubs,xv,r){
 const offres=[];
 for(const c of clubs){
  const info=worldClub(c.id);
  if(!info||info.debt>=2000000||professionalPlaces(c)<=0)continue;
  if(typeof calIASuivante==='function'){const s=calIASuivante(c);if(s.effectif>=s.capacite)continue;}
  const note=aiRosterEvidenceLibre(c,p).quality,titulaires=xv.get(c.id);
  let ecart=-Infinity;
  for(let slot=0;slot<15;slot++)if(naturalSlot(p,slot))ecart=Math.max(ecart,note-(titulaires[slot]?.rating??0));
  if(ecart<r.ecart)continue;
  if(!CDReputation.recruitmentReach({clubReputation:info.reputation,playerReputation:clamp(Math.round(note),0,100),tolerance:15}).reachable)continue;
  const finance=recruitmentFinance(c,p);
  if(c.cash-finance.fee<400000)continue;
  // Masse tenue : la marge de la fenêtre se gagne en libérant un remplaçant, jamais en dépassant la limite.
  const depasse=aiRosterPayroll(c)+p.salary-(aiRosterMasseTenue()?aiRosterMasseMax(c):aiRosterWageLimitFenetre(c));
  // Jamais un titulaire, ni un joueur déjà promis ailleurs (accord ou pré-contrat, le nôtre compris).
  const gardes=new Set(titulaires.filter(Boolean).map(q=>q.id));
  if(depasse>0)for(const q of c.players)if(aiRosterEngage(q))gardes.add(q.id);
  const libres=aiRosterRoomPicks(c,depasse,gardes);
  if(!libres)continue;
  offres.push({c,finance,libres,ecart,reputation:info.reputation});
 }
 return offres.sort((a,b)=>b.reputation-a.reputation||b.ecart-a.ecart||a.c.id-b.c.id);
}
function aiRosterEngage(p){return typeof calIAIndisponible==='function'&&!!calIAIndisponible(p.id,p)}
// Occasions de marché (demande de Léo du 28/12/2026 : « il faut tout de même qu'il puisse y avoir qlq surprises » ; réglages
// affaires-transferts.json libre.occasions). Certaines saisons, à une date tirée de la carrière, un bon joueur pour NOTRE
// niveau se retrouve libre et nous écoute quelques semaines : contrat rompu chez un club géré où il ne joue pas, ou libre
// encore sans club. Pendant ce temps les clubs gérés le laissent, la taille du club ne le rebute pas et sa demande reste à
// notre portée. S.occasions = {graine, saison, id, fin} (graine posée à la création, ligne new_career `occasionsMarche`) ; sans elle, rien.
function aiRosterJour(){return S.preseason?.today??CDWorldCareer.calendarToday(S)}
function aiRosterOccasion(p){const st=S?.occasions;return !!st&&!!p&&st.id===p.id&&st.saison===S.season&&aiRosterOccasionOuverte()}
// Encore ouverte aujourd'hui ? La mémoire des écrans suit cette réponse, pas la date (native/engine/state-versions.cjs, derive).
function aiRosterOccasionOuverte(){const lire=()=>S.occasions.fin>=aiRosterJour();return typeof nativeStateVersions!=='undefined'?nativeStateVersions.derive('occasion:ouverte',lire):lire()}
// Salaire à notre portée : au plus celui de notre troisième joueur le mieux payé.
function aiRosterOccasionSalaire(){return S.clubs[S.club].players.map(q=>q.salary).filter(Number.isFinite).sort((a,b)=>b-a)[2]??Infinity}
// Tirage de la saison : null une saison sans occasion ; sinon la date, le genre et le hasard du choix.
function aiRosterOccasionTirage(graine,saison,jour,r){
 const h=cle=>seedHash('occasion:'+graine+':'+saison+':'+cle)>>>0;
 if(h('presence')%100>=r.chance)return null;
 const an=+jour.slice(0,4)-(+jour.slice(5,7)>=7?0:1);
 return {date:new Date(Date.UTC(an,8,15)+h('date')%r.etalement*864e5).toISOString().slice(0,10),rupture:h('genre')%100<r.rupture,choix:h('choix'),ecart:h('ecart')};
}
// Niveau visé : le meilleur XV de notre club (nos 15 meilleurs) plus un écart tiré ; jamais sous « noteMin » ni au-dessus de « noteMax ».
function aiRosterOccasionNote(t,r){
 const notes=S.clubs[S.club].players.map(q=>q.rating).filter(Number.isFinite).sort((a,b)=>b-a).slice(0,15);
 const moyenne=notes.reduce((n,v)=>n+v,0)/Math.max(1,notes.length);
 return clamp(Math.round(moyenne)+r.ecartMin+t.ecart%(r.ecartMax-r.ecartMin+1),r.noteMin,r.noteMax);
}
function aiRosterOccasionCandidats(t,cible,r){
 const convient=p=>p.age>=r.ageMin&&p.age<=r.ageMax&&Math.abs(p.rating-cible)<=r.marge&&!(p.injury>0)&&p.age<p.dev.retireAge-1&&!aiRosterEngage(p);
 const libres=()=>aiRosterValeurVivier().filter(convient).map(p=>({p,c:null}));
 const ruptures=()=>S.clubs.filter(c=>c.id!==S.club).flatMap(c=>{const xv=new Set(aiRosterTitulaires(c).filter(Boolean).map(q=>q.id));
  return c.players.filter(p=>!xv.has(p.id)&&p.joinedSeason!==S.season&&convient(p)&&aiRosterReleasable(c,p,new Set())).map(p=>({p,c}));});
 const premiers=t.rupture?ruptures():libres(),liste=premiers.length?premiers:t.rupture?libres():ruptures();
 return liste.sort((a,b)=>a.p.id<b.p.id?-1:a.p.id>b.p.id?1:0);
}
// Jour après jour : à la date tirée, l'occasion de la saison s'ouvre (une seule par saison) et le courrier l'annonce.
function aiRosterOccasionObserver(){
 const st=S?.occasions,r=typeof nativeAffairesReglages!=='undefined'?nativeAffairesReglages?.libre?.occasions:null;
 if(!st||!r||st.saison===S.season||!worldActive()||!aiRosterActive()||S.live||S.phase!=='league')return null;
 const jour=aiRosterJour(),t=aiRosterOccasionTirage(st.graine,S.season,jour,r);
 if(t&&jour<t.date)return null;
 st.saison=S.season;
 if(!t)return null;
 const liste=aiRosterOccasionCandidats(t,aiRosterOccasionNote(t,r),r);
 if(!liste.length)return null;
 const {p,c}=liste[t.choix%liste.length];
 if(c){c.players=c.players.filter(q=>q.id!==p.id);aiRosterReleaseForRoom(c,p);S.market.push(p);}
 // Une seule fiche : la liste du marché et celle des sans-club montrent le même joueur.
 else{S.market=S.market.map(q=>q.id===p.id?p:q);S.economy.freeAgents=S.economy.freeAgents.map(q=>q.id===p.id?p:q);}
 // Sans club, il ne garde pas le salaire d'un grand club.
 p.salary=Math.min(p.salary,aiRosterOccasionSalaire());p.price=Math.round(p.salary*2/1000)*1000;
 st.id=p.id;st.fin=new Date(Date.parse(jour)+r.jours*864e5).toISOString().slice(0,10);
 const fin=typeof calDateFr==='function'?calDateFr(st.fin):st.fin;
 // Même titre dans les actualités (ce que lit la Réception) et dans la boîte (le texte, et l'arrêt de « Continuer »).
 const titre=p.name+(c?' rompt son contrat':' est toujours libre');
 S.news.unshift(titre);S.news=S.news.slice(0,20);
 managerMessage(titre,
  (c?'Il quitte '+c.name+'. ':'')+p.pos+', '+p.age+' ans. Il veut jouer et vous écoute jusqu’au '+fin+'.','recruitment','recruitment');
 return p;
}
function aiRosterValeurVivier(){
 const owned=new Set();for(const x of S.clubs)for(const y of x.players)owned.add(y.id);
 return [...new Map([...S.market,...S.economy.freeAgents].map(p=>[p.id,p])).values()]
  .filter(p=>p.age>=18&&!owned.has(p.id)&&p.age<p.dev.retireAge-1&&!aiRosterEngage(p)&&!aiRosterOccasion(p));
}
function aiRosterValeurCibles(vivier,garde,r){
 return vivier.filter(p=>p.rating>=r.note&&!garde.has(p.id)).sort((a,b)=>b.rating-a.rating||(a.id<b.id?-1:1));
}
// Signe au plus « lot » libres de la liste, le meilleur d'abord ; « servis » : signatures déjà faites par club.
function aiRosterValeurSigner(cibles,r,servis,lot){
 const e=S.economy,clubs=S.clubs.filter(c=>c.id!==S.club),xv=new Map(clubs.map(c=>[c.id,aiRosterTitulaires(c)]));
 let count=0;
 for(const p of cibles){
  if(count>=lot)break;
  const offres=aiRosterValeurOffres(p,clubs.filter(c=>(servis.get(c.id)||0)<r.parClub),xv,r);
  if(!offres.length)continue;
  const {c,finance,libres}=offres[0];
  if(libres.length){c.players=c.players.filter(q=>!libres.includes(q));for(const q of libres)aiRosterReleaseForRoom(c,q);}
  c.cash-=finance.fee;
  p.contractEnd=S.season+Math.min(2,Math.max(1,p.dev.retireAge-p.age-1));
  p.joinedSeason=S.season;p.joinedRound=S.round;c.players.push(p);
  S.market=S.market.filter(x=>x.id!==p.id);
  e.freeAgents=e.freeAgents.filter(x=>x.id!==p.id);
  e.transfers.unshift({season:S.season,round:S.round,text:c.name+' recrute '+p.name+' pour '+money(finance.fee)+
   (offres.length>1?' ('+offres.length+' clubs intéressés)':'')+'.'});
  e.transfers=e.transfers.slice(0,80);
  aiRosterEvent(c.id,'recruit',p,finance.fee);
  servis.set(c.id,(servis.get(c.id)||0)+1);xv.set(c.id,aiRosterTitulaires(c));
  count++;
 }
 return count;
}
// Rôle minimal qu'un très bon libre attend de nous ; null s'il n'a pas de préférences (pas concerné).
function aiRosterLibreRole(p){
 const r=S?.libresPreferences?aiRosterValeurReglages():null,f=r?.preferences;
 if(!f||!worldActive()||!p||!(p.rating>=r.note)||S.clubs.some(c=>c.players.some(q=>q.id===p.id)))return null;
 return p.age<=f.ageTitulaire||nativeLeagueEconomy.temperament(String(p.id))==='ambitieux'?'titulaire':'rotation';
}
// Préférences d'un très bon libre envers notre club (suite du 28/12/2026, S.libresPreferences posé à la création, marque
// libresDebut ; réglages libre.deValeur.preferences). Deux motifs, sans chiffre : il veut jouer davantage (rôle promis, sinon
// déduit de notre hiérarchie) ; au début de la première saison, il attend mieux si un club nettement plus huppé que le nôtre
// le veut. Les deux meilleurs gardés à notre portée n'attendent personne. Rend {code, raison} ou null ; ne modifie rien.
function aiRosterLibreRefus(p,role){
 const voulu=aiRosterLibreRole(p);
 if(!voulu)return null;
 const r=aiRosterValeurReglages(),f=r.preferences,caractere=nativeLeagueEconomy.temperament(String(p.id)),rang={titulaire:3,rotation:2,espoir:1,appoint:1};
 const recu=role||nativeSystems.domain('roleContrat').deduire(p,S.clubs[S.club].players);
 if(rang[recu]<rang[voulu])return {code:'temps',raison:'Il veut jouer davantage.'};
 const st=S.libresDebut;
 if(!st||S.season!==1||st.gardes?.includes(p.id))return null;
 const clubs=S.clubs.filter(c=>c.id!==S.club),servis=new Map(S.aiRoster.reports.filter(x=>x.season===S.season).map(x=>[x.clubId,x.recruited]));
 // Titulaires des clubs : lus une fois par passe de lecture (liste du marché).
 const lire=()=>new Map(clubs.map(c=>[c.id,aiRosterTitulaires(c)])),xv=typeof recrueMemoValeur==='function'?recrueMemoValeur('libres:titulaires',lire):lire();
 const offres=aiRosterValeurOffres(p,clubs.filter(c=>(servis.get(c.id)||0)<r.parClub),xv,r);
 const marge=f.marge[caractere]??f.marge.neutre;
 return !aiRosterOccasion(p)&&offres.length&&worldClub(S.club).reputation+marge<offres[0].reputation?{code:'offre',raison:'Il attend une meilleure offre.'}:null;
}
// Début de la première saison (marque libresDebut, réglages libre.deValeur.debut) : avant la première fenêtre (semaine 13), les
// clubs gérés se servent au fil des premiers jours. Un premier lot à la création, puis un tous les « tousLes » jours jusqu'à
// « jours » ; la garde des meilleurs libres laissés à notre portée reste. S.libresDebut = {depart, passage}, effacé à la fin.
function aiRosterLibresDebut(){
 const st=S?.libresDebut;if(!st)return 0;
 if(S.season!==1){delete S.libresDebut;return 0;}
 const r=aiRosterValeurReglages(),d=r?.debut;
 if(!d||!worldActive()||!aiRosterActive()||S.live||S.phase!=='league')return 0;
 const jour=S.preseason?.today??CDWorldCareer.calendarToday(S),dernier=Math.floor(d.jours/d.tousLes);
 const du=Math.min(dernier,Math.floor((Date.parse(jour)-Date.parse(st.depart))/864e5/d.tousLes));
 let count=0;
 for(;st.passage<=du;st.passage++){
  const vivier=aiRosterValeurVivier();
  // Les gardés sont fixés à la création : en signer un n'en ouvre pas un autre.
  st.gardes??=[...aiRosterLibresGardes(vivier)];
  const cibles=aiRosterValeurCibles(vivier,new Set(st.gardes),r);
  if(!cibles.length)continue;
  // Un club ne se sert que « parClub » fois sur toute la période.
  const servis=new Map(S.aiRoster.reports.filter(x=>x.season===S.season).map(x=>[x.clubId,x.recruited]));
  count+=aiRosterValeurSigner(cibles,r,servis,Math.ceil(cibles.length/(st.passage?dernier+1-st.passage:d.premierePart)));
 }
 if(st.passage>dernier)delete S.libresDebut;
 return count;
}
// Remplaçants à libérer (au plus deux) pour qu'une recrue entre sous la limite ; [] si elle passe, null si c'est impossible.
function aiRosterPlacePour(c,salaire){
 const trop=aiRosterPayroll(c)+salaire-aiRosterMasseMax(c);
 if(trop<=0)return [];
 return aiRosterRoomPicks(c,trop,new Set([...aiRosterTitulaires(c).filter(Boolean),...c.players.filter(q=>aiRosterEngage(q)||q.joinedSeason===S.season)].map(q=>q.id)));
}
function aiRosterMarketProposals(clubs,pool){
 const proposals=[];
 for(const {c,urgent} of clubs){
  if(aiRosterReport(c.id).recruited>=aiRosterSeasonRecruitLimit(c)||c.cash<450000||
   worldActive()&&worldClub(c.id).debt>=2000000)continue;
  const candidates=aiRosterPopulationActive()?aiRosterPopulationTargets(c,pool):recruitmentTargets(c,pool,false);
  // Limite et masse du club : les mêmes pour tous ses candidats, lues une fois (la limite relit tous les effectifs).
  let limite=null,masse=null;
  const passe=salaire=>{if(limite===null){masse=aiRosterPayroll(c);limite=aiRosterWageLimitFenetre(c)}return masse+salaire<=limite&&(!aiRosterMasseTenue()||!!aiRosterPlacePour(c,salaire))};
  const eligible=candidates
   .filter(t=>t.within&&!aiRosterOccasion(t.p)&&(aiRosterPopulationActive()?t.need.score>=20:t.need.score>=45)&&t.p.salary<=Math.max(1000,c.base*250)&&
    passe(t.p.salary)&&c.cash-t.finance.fee>=400000);
  const best=aiRosterRecruitmentChoice(c,eligible);
  if(!best)continue;
  proposals.push({c,clubId:c.id,best,playerId:best.p.id,
   priority:best.need.score*10+Math.min(100,Math.round(best.evidence.noteMin)),
   cashBuffer:c.cash-best.finance.fee});
 }
 return proposals;
}
function aiRosterMayRecruit(c){
 if(professionalPlaces(c)<=0)return false;
 if(c.players.length<Math.max(40,aiRosterTarget(c)))return true;
 return typeof nativeProfessionalDepth!=='undefined'&&aiRosterPopulationActive()&&
  c.players.length<nativeProfessionalDepth.minimum+2&&c.players.some(p=>p.id.startsWith('depth-'));
}
function aiRosterRecruitmentWeek(){
 const week=S.franceMode?.week??S.round,windows=S.franceMode?[0,15]:[0,13];
 if(!aiRosterActive()||S.live||S.phase!=='league'||!windows.includes(week)||
  S.season===1&&week===0)return 0;
 const key=S.season+':'+week,e=S.economy;
 if(e.aiRecruitmentWindow===key)return 0;
 e.aiRecruitmentWindow=key;S.aiRoster.lastRecruitment=key;
 const others=S.clubs.filter(c=>c.id!==S.club&&aiRosterMayRecruit(c))
  .map(c=>({c,urgent:(aiRosterPopulationActive()?aiRosterMarketNeeds(c):recruitmentNeeds(c))[0]}))
  .filter(x=>x.urgent&&x.urgent.score>=(aiRosterPopulationActive()?20:45))
  .sort((a,b)=>b.urgent.score-a.urgent.score||a.c.id-b.c.id);
 let count=0;
 // Plusieurs tours permettent au club perdant une concurrence de rechercher
 // un autre renfort, au lieu de réserver illégitimement le même joueur.
 const windowLimit=aiRosterPopulationActive()?S.clubs.length*2:6;
 let gardes=null;
 for(let turn=0;turn<6&&count<windowLimit;turn++){
  // Joueurs sous contrat et vivier en ensembles d'identifiants (mêmes tests que les doubles boucles d'origine) ;
  // seule la signature ci-dessous ajoute un joueur à un effectif pendant le tour.
  const owned=new Set();for(const x of S.clubs)for(const y of x.players)owned.add(y.id);
  const pool=[...new Map([...S.market,...e.freeAgents].map(p=>[p.id,p])).values()]
   .filter(p=>(!aiRosterPopulationActive()||p.age>=18)&&!owned.has(p.id)&&p.age<p.dev.retireAge-1);
  if(!gardes)gardes=aiRosterLibresGardes(pool);
  if(gardes.size)for(let i=pool.length-1;i>=0;i--)if(gardes.has(pool[i].id))pool.splice(i,1);
  const pooled=new Set(pool.map(p=>p.id));
  if(!pool.length)break;
  const offers=aiRosterMarketProposals(others,pool);
  if(!offers.length)break;
  const groups=new Map();
  for(const offer of offers){
   if(!groups.has(offer.playerId))groups.set(offer.playerId,[]);
   groups.get(offer.playerId).push(offer);
  }
  const winners=[...groups.values()].map(group=>({
   winner:aiRosterAuctionWinner(group),competitors:group.length
  })).sort((a,b)=>b.winner.priority-a.winner.priority||
   a.winner.clubId-b.winner.clubId);
  let signed=0;
  for(const {winner,competitors} of winners){
   if(count>=windowLimit)break;
   const {c,best}=winner,p=best.p;
   if(aiRosterReport(c.id).recruited>=aiRosterSeasonRecruitLimit(c)||!aiRosterMayRecruit(c)||
    !pooled.has(p.id)||owned.has(p.id)||
    c.cash-best.finance.fee<400000||
    aiRosterPayroll(c)+p.salary>aiRosterWageLimitFenetre(c))continue;
   if(aiRosterMasseTenue()){
    const partants=aiRosterPlacePour(c,p.salary);if(!partants)continue;
    if(partants.length){c.players=c.players.filter(q=>!partants.includes(q));for(const q of partants)aiRosterReleaseForRoom(c,q);}
   }
   c.cash-=best.finance.fee;
   p.contractEnd=S.season+Math.min(2,Math.max(1,p.dev.retireAge-p.age-1));
   p.joinedSeason=S.season;p.joinedRound=S.round;c.players.push(p);owned.add(p.id);
   S.market=S.market.filter(x=>x.id!==p.id);
   e.freeAgents=e.freeAgents.filter(x=>x.id!==p.id);
   e.transfers.unshift({season:S.season,round:S.round,text:c.name+' recrute '+p.name+
    ' pour '+money(best.finance.fee)+' (besoin : '+best.need.pos+
    (competitors>1?' ; '+competitors+' clubs intéressés':'')+').'});
   e.transfers=e.transfers.slice(0,80);
   aiRosterEvent(c.id,'recruit',p,best.finance.fee);
   count++;signed++;
  }
  if(!signed)break;
 }
 const r=worldActive()?aiRosterValeurReglages():null;
 if(r){
  // Les meilleurs libres que la garde laisse à notre portée le restent.
  const vivier=aiRosterValeurVivier(),garde=gardes||aiRosterLibresGardes(vivier);
  count+=aiRosterValeurSigner(aiRosterValeurCibles(vivier,garde,r),r,new Map(),Infinity);
 }
 return count;
}
// Après une montée ou une descente (marque divisionChangee ; réglages affaires-transferts.json divisionChangee) : un club
// relégué perd ses joueurs trop forts pour sa nouvelle division, vendus à un club de celle qu'il quitte ; un club promu
// recrute des libres avec sa propre trésorerie, dans sa limite de salaires. Clubs gérés seulement, aucune aide.
function aiRosterDivisionReglages(){
 const r=typeof nativeAffairesReglages!=='undefined'?nativeAffairesReglages?.divisionChangee:null;
 return r&&worldActive()&&globalThis.nativeAncienDivisionChangee!==true?r:null;
}
function aiRosterArrivee(c,p,fee,verbe){
 p.contractEnd=S.season+Math.min(2,Math.max(1,p.dev.retireAge-p.age-1));
 p.joinedSeason=S.season;p.joinedRound=S.round;c.players.push(p);
 S.economy.transfers.unshift({season:S.season,round:S.round,text:c.name+' '+verbe+' '+p.name+' pour '+money(fee)+'.'});
 S.economy.transfers=S.economy.transfers.slice(0,80);
 aiRosterEvent(c.id,'recruit',p,fee);
}
function aiRosterPretes(){
 return new Set((S.clubDirections?.loans||[]).map(l=>l.playerId).concat((typeof pretsProsSortants==='function'?pretsProsSortants(S):[]).map(l=>l.id)));
}
function aiRosterEcartTitulaire(xv,p){
 let ecart=-Infinity;
 for(let slot=0;slot<15;slot++)if(naturalSlot(p,slot))ecart=Math.max(ecart,p.rating-(xv[slot]?.rating??0));
 return ecart;
}
function aiRosterAccessible(c,p){
 const info=worldClub(c.id);
 return !!info&&info.debt<2000000&&CDReputation.recruitmentReach({clubReputation:info.reputation,playerReputation:clamp(Math.round(p.rating),0,100),tolerance:15}).reachable;
}
// mouvements : club → 1 (monte) ou -1 (descend) ; divisions : club → division quittée.
function aiRosterRelegues(mouvements,divisions){
 const r=aiRosterDivisionReglages();
 // Championnats du Monde seulement : sans le module Monde, il n'y a pas de division à quitter.
 if(!r||typeof CDWorldCareer==='undefined')return 0;
 const d=r.depart,pretes=aiRosterPretes();let departs=0;
 for(const c of S.clubs.filter(c=>c.id!==S.club&&mouvements.get(c.id)===-1).sort((a,b)=>a.id-b.id)){
  const ligue=CDWorldCareer.leagueId(S,c.id);
  // Niveau ordinaire de la nouvelle division : titulaires des clubs qui y étaient déjà.
  const voisins=S.clubs.filter(x=>x.id!==c.id&&!mouvements.has(x.id)&&CDWorldCareer.leagueId(S,x.id)===ligue).flatMap(x=>aiRosterTitulaires(x).filter(Boolean));
  if(!voisins.length)continue;
  const niveau=voisins.reduce((n,p)=>n+p.rating,0)/voisins.length;
  const partants=c.players.filter(p=>p.rating>=niveau+d.ecart&&p.age<p.dev.retireAge-1&&!pretes.has(p.id)&&!aiRosterEngage(p))
   .sort((a,b)=>b.rating-a.rating||(a.id<b.id?-1:1));
  const acheteurs=S.clubs.filter(x=>x.id!==S.club&&x.id!==c.id&&budgetLigue(x.id)===divisions.get(c.id));
  let vendus=0;
  for(const p of partants){
   if(vendus>=d.max||c.players.length<=d.effectif)break;
   const fee=Math.round(p.salary*d.semaines/1000)*1000;
   let choix=null;
   for(const a of acheteurs){
    if(professionalPlaces(a)<=0||!aiRosterAccessible(a,p)||a.cash-fee<r.reserve)continue;
    const masse=aiRosterPayroll(a)+p.salary,limite=Math.min(aiRosterWageLimit(a),aiRosterLeagueCap(a));
    if(masse>limite||aiRosterEcartTitulaire(aiRosterTitulaires(a),p)<=0)continue;
    // Le club à qui il reste le plus de marge sous sa limite.
    const marge=(limite-masse)/limite;
    if(!choix||marge>choix.marge)choix={a,marge};
   }
   if(!choix)continue;
   c.players=c.players.filter(q=>q!==p);p.formerClub=c.name;
   c.cash+=fee;choix.a.cash-=fee;
   aiRosterArrivee(choix.a,p,fee,'achète à '+c.name);
   vendus++;departs++;
  }
 }
 return departs;
}
function aiRosterPromus(mouvements){
 const r=aiRosterDivisionReglages();
 if(!r)return 0;
 const m=r.promu,promus=S.clubs.filter(c=>c.id!==S.club&&mouvements.get(c.id)===1).sort((a,b)=>a.id-b.id);
 if(!promus.length)return 0;
 let vivier=aiRosterValeurVivier();
 // Les meilleurs libres que la garde laisse à notre portée le restent.
 const garde=aiRosterLibresGardes(vivier);
 vivier=vivier.filter(p=>!garde.has(p.id)).sort((a,b)=>b.rating-a.rating||(a.id<b.id?-1:1));
 const pris=new Set(),servis=new Map();let signes=0;
 // Un joueur par club et par tour : aucun promu ne vide le vivier avant les autres.
 for(let tour=0;tour<m.max;tour++){
  let tourSigne=0;
  for(const c of promus){
   if((servis.get(c.id)||0)>=m.max||professionalPlaces(c)<=0)continue;
   const xv=aiRosterTitulaires(c),limite=Math.min(aiRosterWageLimit(c)*m.part,aiRosterLeagueCap(c)),masse=aiRosterPayroll(c);
   const p=vivier.find(p=>!pris.has(p.id)&&masse+p.salary<=limite&&aiRosterAccessible(c,p)&&
    c.cash-recruitmentFinance(c,p).fee>=r.reserve&&aiRosterEcartTitulaire(xv,p)>=m.ecart);
   if(!p)continue;
   const fee=recruitmentFinance(c,p).fee;
   c.cash-=fee;pris.add(p.id);
   S.market=S.market.filter(x=>x.id!==p.id);
   S.economy.freeAgents=S.economy.freeAgents.filter(x=>x.id!==p.id);
   aiRosterArrivee(c,p,fee,'recrute');
   servis.set(c.id,(servis.get(c.id)||0)+1);tourSigne++;signes++;
  }
  if(!tourSigne)break;
 }
 return signes;
}
// Ce qu'un promu regarde avant d'acheter : le même jugement pour un promu géré et pour le directeur sportif du manager
// (fenetre-promu.cjs). m : réglages divisionChangee.mutations.
function aiRosterPromusOutils(mouvements,m){
 const ligue=new Map(S.clubs.map(c=>[c.id,CDWorldCareer.leagueId(S,c.id)])),E=nativeLeagueEconomy.CHAMPIONNATS,rang=id=>E[ligue.get(id)]?.reputation??0;
 const oeil=c=>S.clubDirections?.clubs?.[c.id]?.director?.traits?.evaluation??50;
 const lot=c=>Math.round(m.signatures[0]+(m.signatures[1]-m.signatures[0])*oeil(c)/100);
 // Championnat à quota de joueurs formés : une recrue qui ne compte pas ne doit pas le faire manquer aux 23 meilleurs.
 const J=typeof CDJiff!=='undefined'&&CDJiff&&typeof CDJiff.qualifies==='function'?CDJiff:null;
 const quotaTenu=(c,p)=>{
  const q=J?.quota(S,c.id);if(!q||J.qualifies(S,c.id,p))return true;
  // Règlement officiel : exigence allégée la saison de la montée et la suivante (jiff.cjs), pas encore inscrite ici.
  const cible=q.kind==='jiff'&&S.reglesOfficielles?.version===1?Math.min(q.target,m.formes):q.target;
  return c.players.concat(p).sort((a,b)=>b.rating-a.rating||(a.id<b.id?-1:1)).slice(0,23).filter(x=>J.qualifies(S,c.id,x)).length>=cible;
 };
 // Il s'arrête quand il a de quoi jouer le maintien : plus fort (23 meilleurs) que « assez » clubs déjà en place.
 const force=c=>{const n=c.players.map(p=>p.rating).sort((a,b)=>b-a).slice(0,23);return n.reduce((t,x)=>t+x,0)/Math.max(1,n.length);};
 const arme=c=>{const f=force(c);return S.clubs.filter(x=>!mouvements.has(x.id)&&ligue.get(x.id)===ligue.get(c.id)&&force(x)<f).length>=m.assez;};
 // Une vedette ne rejoint pas un promu : pas de note au-dessus du titulaire moyen de la division, à « vedette » points près.
 const niveaux=new Map(),plafond=l=>{if(!niveaux.has(l)){const t=S.clubs.filter(x=>!mouvements.has(x.id)&&ligue.get(x.id)===l).flatMap(x=>aiRosterTitulaires(x).filter(Boolean));niveaux.set(l,t.length?t.reduce((n,p)=>n+p.rating,0)/t.length+m.vedette:0);}return niveaux.get(l);};
 return {ligue,rang,oeil,lot,quotaTenu,arme,plafond};
}
// Mutations des promus (carrières S.mutationsPromus ; réglages affaires-transferts.json divisionChangee.mutations) : les accords
// entre clubs se concluent avant la fin du championnat, quand un futur promu n'a encore que le budget de sa petite division.
// La montée acquise, il a donc une semaine de plus pour acheter : des joueurs de sa nouvelle division hors du groupe de match
// de leur club, ou les bons joueurs des divisions du dessous. Indemnité versée au vendeur, salaire dans sa limite, sans aide.
// Combien et avec quel œil : la compétence de son directeur sportif, donc un club bien dirigé se renforce mieux.
// suite (facultatif, fenetre-promu.cjs) : le club du manager monte aussi, les promus gérés achètent alors tour par tour pendant
// sa fenêtre au lieu de se servir avant lui : {tours, servis, vendus (Map club → nombre, repris et complétés), reserves (joueurs
// avec qui le manager a déjà un accord du vendeur)}. Sans elle : tous les tours d'un coup, comme avant.
function aiRosterMutationsPromus(mouvements,suite=null){
 const r=S?.mutationsPromus===1?aiRosterDivisionReglages():null,m=r?.mutations;
 if(!m||typeof CDWorldCareer==='undefined'||!budgetActif())return 0;
 const promus=S.clubs.filter(c=>c.id!==S.club&&mouvements.get(c.id)===1).sort((a,b)=>a.id-b.id);
 if(!promus.length)return 0;
 const {ligue,rang,oeil,lot,quotaTenu,arme,plafond}=aiRosterPromusOutils(mouvements,m);
 const pretes=aiRosterPretes(),forces=budgetForces(),vendus=suite?suite.vendus:new Map();
 // Offres de chaque vendeur : relues après une vente, pour qu'il ne descende jamais sous un groupe complet.
 const offres=v=>{
  if(v.players.length<=m.effectifVendeur||(vendus.get(v.id)||0)>=m.parVendeur)return [];
  const groupe=new Set(v.players.slice().sort((a,b)=>b.rating-a.rating||(a.id<b.id?-1:1)).slice(0,m.groupe).map(p=>p.id)),cadres=new Set([...groupe].slice(0,m.cadres)),aucun=new Set();
  return v.players.filter(p=>!cadres.has(p.id)&&!suite?.reserves.has(p.id)&&p.age<=m.ageMax&&p.age<p.dev.retireAge-1&&p.joinedSeason!==S.season&&!pretes.has(p.id)&&!aiRosterEngage(p)&&aiRosterReleasable(v,p,aucun))
   .map(p=>({p,v,remplacant:!groupe.has(p.id)}));
 };
 const parClub=new Map(S.clubs.filter(v=>v.id!==S.club&&!mouvements.has(v.id)).map(v=>[v.id,offres(v)]));
 // Le moins bon joueur de plus de 22 ans hors du groupe, présent avant la montée, dont le poste reste couvert.
 const partant=c=>c.players.slice().sort((a,b)=>b.rating-a.rating||(a.id<b.id?-1:1)).slice(m.groupeGarde)
  .filter(q=>q.age>22&&q.joinedSeason!==S.season&&!pretes.has(q.id)&&!aiRosterEngage(q)&&aiRosterReleasable(c,q,new Set())).at(-1)??null;
 const servis=suite?suite.servis:new Map();let signes=0;
 // Un joueur par club et par tour, comme pour les libres.
 for(let tour=0;tour<(suite?suite.tours:m.signatures[1]);tour++){
  let tourSigne=0;
  for(const c of promus){
   if((servis.get(c.id)||0)>=lot(c)||arme(c))continue;
   const japon=ligue.get(c.id).startsWith('jlo'),xv=aiRosterTitulaires(c),titulaires=new Set(xv.filter(Boolean).map(q=>q.id));
   const limite=Math.min(aiRosterWageLimit(c),aiRosterLeagueCap(c)),masse=aiRosterPayroll(c),flou=(100-oeil(c))*m.erreur/100;
   const cibles=[];
   for(const [id,liste] of parClub){
    // Un remplaçant de sa division ou d'une division au plus un peu mieux cotée ; un joueur du groupe seulement s'il monte d'un étage.
    if(ligue.get(id).startsWith('jlo')!==japon||rang(id)>rang(c.id)+m.chute)continue;
    for(const o of liste){
     if(!o.remplacant&&rang(id)>=rang(c.id)||o.p.rating>plafond(ligue.get(c.id)))continue;
     const vue=o.p.rating+(seedHash(o.p.id+':promu:'+c.id+':'+S.season)%2001/1000-1)*flou;
     let ecart=-Infinity;for(let slot=0;slot<15;slot++)if(naturalSlot(o.p,slot))ecart=Math.max(ecart,vue-(xv[slot]?.rating??0));
     if(ecart>=m.ecart&&aiRosterAccessible(c,o.p))cibles.push({...o,ecart});
    }
   }
   cibles.sort((a,b)=>b.ecart-a.ecart||(a.p.id<b.p.id?-1:1));
   for(const {p,v} of cibles){
    if(!quotaTenu(c,p))continue;
    const attrait=nativeLeagueEconomy.attrait({origine:ligue.get(v.id),destination:ligue.get(c.id),joueurId:p.id,age:p.age,situation:nativeLeagueEconomy.situation(p,S.season,c.id,c.name)}).multiplicateur;
    const salaire=Math.min(CONTRACT_MAX_WEEKLY_WAGE,Math.round(Math.max(p.salary,nativeStartingSalaries.demande(S,forces,c.id,p,nativeLeagueEconomy))*attrait/10)*10);
    // Même barème que les ventes d'un relégué, par saison de contrat restante (deux au plus, celle qui s'ouvre comprise).
    const fee=Math.round(p.salary*r.depart.semaines*clamp((p.contractEnd??S.season)-S.season+1,1,2)/1000)*1000;
    if(c.cash-fee<r.reserve)continue;
    // Pas la place sous sa limite : il libère d'abord un ou deux remplaçants.
    const libres=aiRosterRoomPicks(c,masse+salaire-limite,new Set([...titulaires,...c.players.filter(aiRosterEngage).map(q=>q.id)]));
    if(!libres)continue;
    // Effectif complet : le joueur le moins utile de l'ancienne division s'en va.
    if(!libres.length&&professionalPlaces(c)<=0){const q=partant(c);if(!q)break;libres.push(q);}
    if(libres.length){c.players=c.players.filter(q=>!libres.includes(q));for(const q of libres)aiRosterReleaseForRoom(c,q);}
    v.players=v.players.filter(q=>q!==p);p.formerClub=v.name;p.salary=salaire;
    v.cash+=fee;c.cash-=fee;
    aiRosterArrivee(c,p,fee,'achète à '+v.name);
    vendus.set(v.id,(vendus.get(v.id)||0)+1);parClub.set(v.id,offres(v));
    servis.set(c.id,(servis.get(c.id)||0)+1);tourSigne++;signes++;
    break;
   }
  }
  if(!tourSigne)break;
 }
 return signes;
}
function aiRosterPanel(){
 if(!aiRosterActive())return '<section class="card"><h2>Évolution des effectifs IA</h2>'+
 '<p class="help">Cette ancienne carrière conserve la gestion historique. Activation volontaire de contrats, formations et décisions financières plus sélectifs pour les clubs adverses.</p>'+
 '<button class="small dark" onclick="aiRosterEnable()" '+(S.live||S.phase!=='league'?'disabled':'')+
 '>Activer le cycle des effectifs IA</button></section>';
 const st=S.aiRoster,season=S.season;
 const population=aiRosterPopulationActive()?'<p class="help">Renouvellement v2 : cible indicative de 37 professionnels qualifiés par club, 6 nouveaux espoirs par centre et saison ; les diplômés restent recrutables. '+S.economy.freeAgents.filter(p=>p.age>=18).length+' candidats disponibles / '+aiRosterFreeAgentLimit()+'. Professionnels et candidats majeurs accessibles : '+aiRosterAccessibleCount()+' (référence '+st.population.referenceAccessible+'). Les émergences des petits clubs représentent un bassin abstrait. Les candidats excédentaires retournent dans ce bassin ; les sorties sont comptées dans le bilan du vivier.</p>':'';
 const rows=S.clubs.filter(c=>c.id!==S.club).map(c=>{
  const r=st.reports.find(x=>x.season===season&&x.clubId===c.id),a=aiRosterAcademy(c);
  const w=aiRosterPayroll(c),limit=aiRosterWageLimit(c);
  return '<tr><td>'+visualEscape(c.abbr)+'</td><td>'+c.players.length+'</td><td>'+
   (a?.players.length||0)+'</td><td>'+money(w)+' / '+money(limit)+'</td><td>'+
   (r?.renewed||0)+' / '+(r?.released||0)+'</td><td>'+
   (r?.recruited||0)+' / '+(r?.promoted||0)+'</td></tr>';
 }).join('');
 const history=st.events.slice(0,15).map(x=>'<div class="news"><small>'+(typeof libelleSaison==='function'?libelleSaison:String)(x.season)+' · '+
  visualEscape(S.clubs[x.clubId]?.abbr||'Club')+' · '+
  ({renew:'Prolongation',release:'Départ libre',retire:'Retraite',recruit:'Recrutement',
   promote:'Promotion formation',emergency:'Renfort d’urgence',sell:'Vente à un club'})[x.kind]+'</small>'+
  '<p>'+visualEscape(x.name)+(x.fee?' · coût '+money(x.fee):'')+'</p></div>').join('');
 return '<section class="card"><h2>Observatoire des effectifs IA</h2>'+
 '<p class="help">Simulation fictive : les clubs prennent des décisions de contrats, recrutent dans le marché existant, développent des espoirs et conservent une réserve financière. Les salaires sont hebdomadaires ; une seule fenêtre de recrutement par demi-saison. La formation d’urgence intervient uniquement si la feuille de match manque de joueurs qualifiés.</p>'+
 population+'<div class="tablewrap"><table><thead><tr><th>Club</th><th>Pros</th><th>Espoirs</th>'+
 '<th>Salaires / plafond indicatif</th><th>Prolongations / départs '+(typeof libelleSaison==='function'?libelleSaison:String)(season)+'</th>'+
 '<th>Recrues / jeunes promus</th></tr></thead><tbody>'+rows+'</tbody></table></div>'+
 '<h3>Mouvements vérifiables</h3>'+(history||'<p>Les mouvements apparaîtront après les prochaines journées et l’intersaison.</p>')+
 '</section>';
}


// The v2 population is a persistent, bounded supply, separate from the match RNG.
// Lower clubs are an abstract pool, never a fabricated named competition.
const AI_POPULATION_DEPTH=[[0,3],[1,3],[2,3],[3,5],[5,7],[8,3],[9,3],[10,4],[11,4],[14,2]];
function aiRosterPopulationReport(){
 const state=S.aiRoster.population;
 let r=state.history.find(x=>x.season===S.season);
 if(!r){r={season:S.season,graduated:0,emerged:0,departed:0,available:0};state.history.push(r);state.history=state.history.slice(-20)}
 return r;
}
function aiRosterDepthNeeds(c){
 const goal=aiRosterTarget(c);
 if(c.players.length>=goal||professionalPlaces(c)<=0)return [];
 const rows=AI_POPULATION_DEPTH.map(([slot,weight])=>{
  const target=Math.round(weight*goal/37);
  const count=c.players.filter(p=>p.age<p.dev.retireAge&&naturalSlot(p,slot)).length;
  return {slot,pos:POS[slot],score:Math.max(0,target-count)*30,target,count};
 });
 const needs=rows.filter(n=>n.score>0).sort((a,b)=>b.score-a.score||a.slot-b.slot);
 // Les polyvalents comptent à plusieurs postes : un effectif sous sa cible
 // garde au moins un besoin, au poste le moins couvert.
 if(needs.length||c.players.length>=goal-1||goal===37)return needs;
 const thin=rows.slice().sort((a,b)=>a.count/a.target-b.count/b.target||a.slot-b.slot)[0];
 return [{...thin,score:20}];
}
function aiRosterMarketNeeds(c){
 const usual=aiRosterDepthNeeds(c);
 if(usual.length||typeof nativeProfessionalDepth==='undefined'||!aiRosterMayRecruit(c))return usual;
 // Keep depth contracts. A place above the floor can secure longer-term
 // cover at a position that still depends on one of those contracts.
 const upgrades=[];
 const goal=aiRosterTarget(c);
 for(const [slot,weight] of AI_POPULATION_DEPTH){
  const target=Math.round(weight*goal/37);
  const eligible=c.players.filter(p=>p.age<p.dev.retireAge&&naturalSlot(p,slot));
  const support=eligible.filter(p=>p.id.startsWith('depth-'));
  const count=eligible.length-support.length;
  if(count>=target||!support.length)continue;
  upgrades.push({slot,pos:POS[slot],target,count,score:(target-count)*30,
   supportEstimate:Math.min(...support.map(p=>recruitmentEvidence(p,false).quality))});
 }
 return upgrades.sort((a,b)=>b.score-a.score||a.slot-b.slot);
}
function aiRosterGraduateAcademyPlayer(p,clubId){
 if(!aiRosterPopulationActive()||p.age<=21||p.age>=p.dev.retireAge||S.economy.freeAgents.some(q=>q.id===p.id)||S.clubs.some(c=>c.players.some(q=>q.id===p.id)))return false;
 p.formerClub=S.clubs[clubId].name+' · centre de formation';
 aiRosterPoolEntry(p,'academy',clubId);aiRosterPopulationReport().graduated++;return true;
}
function aiRosterPoolEntry(p,origin,clubId=null){
 if(!p.population)p.population={version:1,origin,season:S.season,clubId,availableSince:S.season};
 else p.population.availableSince=S.season;
 p.academy=false;p.contractEnd=null;p.condition=100;p.injury=0;
 p.price=Math.max(0,Math.round(p.salary*2/1000)*1000);
 S.economy.freeAgents.push(p);
}
// Jeune sorti d'un centre de formation que aucun club n'a jamais recruté : une saison entière sur le marché des libres, puis il part
// (décision de Léo, 14/12/2026 : le marché gonflait de ~80 à ~970 joueurs et ralentissait les saisons). Une signature laisse
// `joinedSeason` ; une remise sur le marché ne change pas la provenance : seul le jeune jamais signé est visé.
// Les jeunes du centre du manager sortent avant le changement d'année (rollDevelopmentYear, availableSince = saison finie) ; ceux des
// clubs gérés après (aiRosterPopulationYouthIntake, saison nouvelle) : les premiers ont une saison de retard dans le compte.
// Le centre du manager est celui du club qu'il dirigeait cette saison-là, pas celui qu'il dirige au moment du tri
// (un changement de club, managerMobilityOnSeasonStart, intervient après la sortie des jeunes).
function aiRosterManagerClubIn(season){
 let club=S.club;const history=S.managerMobility?.history;
 if(Array.isArray(history))for(let i=history.length-1;i>=0;i--)if(history[i].arrivalSeason>season)club=history[i].fromClub;
 return club;
}
function aiRosterYouthIdle(p){const o=p.population;return !!o&&o.origin==='academy'&&p.joinedSeason===undefined&&S.season-o.availableSince>=(o.clubId===aiRosterManagerClubIn(o.availableSince)?2:1)}
// Identifiants (parmi `ids`) que le manager suit ou dont une discussion est en cours : liste de suivi, étoiles, pistes, négociations,
// affaires, pré-contrats, pistes et rapports du recruteur, observations payées en cours, courrier (S.clubMail), notes personnelles (S.coachNotebook), invitations. Les historiques (mémoire des joueurs, évolution, relevés) ne retiennent personne.
const AI_YOUTH_ENGAGED=Object.freeze([['listeSuivi'],['manager','watch'],['manager','inbox'],['manager','missions'],['manager','reports'],['manager','contractDesk'],['interclubSuivis'],['playerKnowledge','jobs'],['clubMail','mails'],['coachNotebook','entries'],
 ['economy','talks'],['economy','offers'],['economy','listings'],['negoDonnant'],['affairesTransferts'],['calendrierMutations','preContrats'],['sceneInvitations']]);
function aiRosterYouthEngaged(ids){
 const held=new Set();
 const walk=v=>{
  if(typeof v==='string'){if(ids.has(v))held.add(v);return}
  if(!v||typeof v!=='object')return;
  if(Array.isArray(v)){for(const x of v)walk(x);return}
  for(const k of Object.keys(v)){if(ids.has(k))held.add(k);walk(v[k])}
 };
 for(const path of AI_YOUTH_ENGAGED){let v=S;for(const k of path)v=v==null?undefined:v[k];if(v!==undefined)walk(v)}
 return held;
}
function aiRosterTrimFreeAgents(){
 if(!aiRosterPopulationActive())return;
 const owned=new Set(S.clubs.flatMap(c=>c.players.map(p=>p.id))),seen=new Set(),pool=[];
 for(const p of S.economy.freeAgents){
  if(owned.has(p.id)||seen.has(p.id)||p.age>=p.dev.retireAge)continue;
  seen.add(p.id);
  if(!p.population)p.population={version:1,origin:'released',season:S.season,clubId:null,availableSince:S.season};
  p.contractEnd=null;pool.push(p);
 }
 // Comme dans FM : un trentenaire resté libre une saison prend sa retraite, et tout joueur
 // libre depuis deux saisons part (étranger, divisions inférieures). Les petits clubs remplacent.
 const unsigned=pool.filter(p=>S.season-p.population.availableSince>=2||(p.age>=32&&S.season-p.population.availableSince>=1));
 // Jeune jamais recruté, resté une saison entière : il sort, sauf s'il est suivi ou en discussion avec le manager.
 const already=new Set(unsigned.map(p=>p.id)),idle=pool.filter(p=>aiRosterYouthIdle(p)&&!already.has(p.id));
 if(idle.length){const held=aiRosterYouthEngaged(new Set(idle.map(p=>p.id)));for(const p of idle)if(!held.has(p.id))unsigned.push(p)}
 if(unsigned.length){
  const gone=new Set(unsigned.map(p=>p.id));
  pool.splice(0,pool.length,...pool.filter(p=>!gone.has(p.id)));
  S.market=S.market.filter(p=>!gone.has(p.id));
  aiRosterPopulationReport().departed+=unsigned.length;
 }
 // Les divisions inférieures engagent le surplus (marque libresCredibles, affaires-transferts.json libre.credible) ; jamais un
 // joueur suivi ou en discussion avec le manager, ni un jeune du centre dans sa première saison (il la fait entière, 14/12).
 const credible=globalThis.nativeAncienLibresCredibles!==true&&typeof nativeAffairesReglages!=='undefined'?nativeAffairesReglages?.libre?.credible:null;
 if(credible){
  // À « ageRetraite » sans club, il raccroche ; au-delà de « parClub » libres par club, les moins bons partent.
  const held=aiRosterYouthEngaged(new Set(pool.map(p=>p.id)));
  const retraites=new Set(pool.filter(p=>p.age>=credible.ageRetraite&&!held.has(p.id)).map(p=>p.id));
  const autres=pool.filter(p=>!retraites.has(p.id)&&!(p.population.origin==='academy'&&p.joinedSeason===undefined));
  const surplus=Math.max(0,autres.length-S.clubs.length*credible.parClub);
  // Chaque poste garde « reservePoste » fois le minimum de libres garanti par aiRosterPrepareMarket : les clubs y puisent ensuite,
  // et un poste vidé ferait créer des joueurs.
  const gone=new Set(retraites),quota=Math.max(2,Math.ceil(S.clubs.length/14)),postes=p=>AI_POPULATION_DEPTH.filter(([slot])=>naturalSlot(p,slot)).map(([slot])=>slot);
  const reste=new Map();for(const p of autres)if(p.age<p.dev.retireAge-1)for(const slot of postes(p))reste.set(slot,(reste.get(slot)||0)+1);
  let partants=surplus;
  for(const p of autres.filter(p=>!held.has(p.id)).sort((a,b)=>a.rating-b.rating||a.population.availableSince-b.population.availableSince||b.age-a.age||a.id.localeCompare(b.id))){
   if(!partants)break;
   const ses=p.age<p.dev.retireAge-1?postes(p):[];
   if(ses.some(slot=>reste.get(slot)<=quota*credible.reservePoste))continue;
   for(const slot of ses)reste.set(slot,reste.get(slot)-1);
   gone.add(p.id);partants--;
  }
  pool.splice(0,pool.length,...pool.filter(p=>!gone.has(p.id)));
  S.market=S.market.filter(p=>!gone.has(p.id));
  aiRosterPopulationReport().departed+=gone.size;
 }
 const limit=aiRosterFreeAgentLimit(),remove=Math.max(0,pool.length-limit);
 if(remove){
  // First release the oldest availability, never sort by inaccessible talent.
  const departures=pool.slice().sort((a,b)=>a.population.availableSince-b.population.availableSince||
   b.age-a.age||a.id.localeCompare(b.id)).slice(0,remove);
  const ids=new Set(departures.map(p=>p.id));
  S.economy.freeAgents=pool.filter(p=>!ids.has(p.id));
  S.market=S.market.filter(p=>!ids.has(p.id));
  aiRosterPopulationReport().departed+=departures.length;
 }else S.economy.freeAgents=pool;
 aiRosterPopulationReport().available=S.economy.freeAgents.filter(p=>p.age>=18).length;
}
function aiRosterSmallClubPlayer(slot,index){
 const id='small-'+S.season+'-'+slot+'-'+index,h=seedHash(id);
 const p=academyPlayer(99,slot,S.season,900+slot*30+index);
 p.id=id;p.age=18+h%9;p.rating=54+(h>>>5)%25;
 // Carrière récente : nom de la nation que le jeu donne à ce joueur, unique parmi les joueurs libres.
 if(typeof nativeNomsNationalite!=='undefined'&&nativeNomsNationalite.actif(S)){const name=nativeNomsNationalite.joueur(id,new Set((S.economy.freeAgents||[]).map(q=>q.name)));if(name)p.name=name}
 p.salary=Math.max(2000,Math.round((p.rating-45)*230/100)*100);
 delete p.skills;ensureSkills(p);
 // Qualités au niveau du joueur, comme les jeunes du centre (youthSkillsAtLevel) : sans cela elles dépassaient son niveau
 // d'une douzaine de points (des « S+ » au salaire d'un joueur moyen). Ligne de journal sans marque « vedettes » : comme avant.
 if(!globalThis.nativeAncienVedettes&&typeof youthSkillsAtLevel==='function')youthSkillsAtLevel(p);
 delete p.dev;ensureDevelopment(p);
 p.dev.potential=Math.max(p.rating,Math.min(typeof nativePyramide!=='undefined'&&globalThis.nativeAncienPyramideStable!==true?nativePyramide.bassin.potentielMax:94,p.rating+4+(h>>>10)%15));
 p.formerClub='Bassin des petits clubs (simulation abstraite)';
 return p;
}
function aiRosterPrepareMarket(){
 if(!aiRosterPopulationActive())return false;
 aiRosterTrimFreeAgents();
 const state=S.aiRoster.population;
 if(state.lastPoolSeason===S.season)return false;
 const initialPool=state.lastPoolSeason===0&&S.season===1;
 state.lastPoolSeason=S.season;
 const quota=Math.max(2,Math.ceil(S.clubs.length/14)),limit=aiRosterFreeAgentLimit();
 const emergenceLimit=S.clubs.length*6;let emerged=0;
 const occupied=new Set([...S.clubs.flatMap(c=>c.players),...S.economy.freeAgents,
  ...S.development.academy,...S.aiRoster.academies.flatMap(a=>a.players)].map(p=>p.id));
 for(const [slot] of AI_POPULATION_DEPTH){
  // Poste naturel : un premier-ligne qui peut dépanner à l'ouverture ne couvre pas le besoin d'un demi d'ouverture.
  const count=S.economy.freeAgents.filter(p=>p.age>=18&&naturalSlot(p,slot)&&p.age<p.dev.retireAge-1).length;
  for(let index=0,added=0;added<Math.max(0,quota-count)&&S.economy.freeAgents.length<limit;index++){
   const p=aiRosterSmallClubPlayer(slot,index);if(occupied.has(p.id))continue;
   occupied.add(p.id);aiRosterPoolEntry(p,'small-club');added++;emerged++;aiRosterPopulationReport().emerged++;
  }
 }
 // A bounded annual supply replaces departures in the accessible professional and adult-candidate world.
 // Academy minors are never counted as recruitable replacements.
 // Libres crédibles : les plus faibles partent dans les divisions inférieures ; les remplacer par des joueurs tirés au sort
 // créerait de nouveaux très bons libres. Ce complément ne joue plus que si le marché libre est presque vide.
 const credible=globalThis.nativeAncienLibresCredibles!==true&&typeof nativeAffairesReglages!=='undefined'?nativeAffairesReglages?.libre?.credible:null;
 const plafond=credible?Math.min(limit,S.clubs.length*credible.renfortParClub):limit;
 while(emerged<emergenceLimit&&S.economy.freeAgents.length<plafond&&
  aiRosterAccessibleCount()<state.referenceAccessible){
  const slots=AI_POPULATION_DEPTH.map(([slot,weight])=>({slot,weight,count:S.economy.freeAgents.filter(p=>p.age>=18&&naturalSlot(p,slot)).length}))
   .sort((a,b)=>a.count/a.weight-b.count/b.weight||a.slot-b.slot);
  const slot=slots[0].slot;let index=0,p;
  do{p=aiRosterSmallClubPlayer(slot,index++)}while(occupied.has(p.id));
  occupied.add(p.id);aiRosterPoolEntry(p,'small-club');emerged++;aiRosterPopulationReport().emerged++;
 }
 if(initialPool)state.referenceAccessible=Math.max(state.referenceAccessible,aiRosterAccessibleCount());
 aiRosterPopulationReport().available=S.economy.freeAgents.filter(p=>p.age>=18).length;
 return true;
}
function aiRosterMarketPool(generated){
 return aiRosterPopulationActive()?S.economy.freeAgents.filter(p=>p.age>=18):[...S.economy.freeAgents,...generated];
}
function aiRosterPopulationTargets(c,pool){
 const needs=aiRosterMarketNeeds(c),out=[],own=new Set(c.players.map(q=>q.id));
 for(const p of pool){
  if(own.has(p.id)||p.age>=p.dev.retireAge-1)continue;
  const evidence=aiRosterEvidenceLibre(c,p);
  // Use the same public estimate for both players. A centre graduate can
  // provide succession cover at an equivalent estimated level.
  const succession=p.age<=22&&p.population?.origin==='academy';
  const need=needs.find(n=>naturalSlot(p,n.slot)&&
   (n.supportEstimate===undefined||evidence.quality>=n.supportEstimate+(succession?0:4)));
  if(!need)continue;
  const finance=recruitmentFinance(c,p);
  // Avec une cible d'effectif (registre ou base commune), la soutenabilité se juge sur les moyens
  // propres du club (masse autorisée et trésorerie, vérifiées à la signature) et non sur la
  // projection fixe de 160 000 € de recettes par semaine, que dépasse la masse de la plupart des
  // clubs de première division : ils ne recrutaient plus personne.
  const sustainable=aiRosterTarget(c)===37?finance.sustainable:c.cash-finance.fee>=300000;
  out.push({p,need,evidence,finance,within:sustainable&&p.salary<=100000,
   // Quota de championnat (JIFF, EQP) : un club dont la moyenne est menacée valorise davantage un joueur qui compte (jiff.cjs).
   score:need.score*2+Math.round(evidence.quality/2)-(p.age>=32?10:0)+(typeof CDJiff!=='undefined'&&CDJiff&&typeof CDJiff.recruitBonus==='function'?CDJiff.recruitBonus(S,c.id,p):0)});
 }
 return out.sort((a,b)=>Number(b.within)-Number(a.within)||b.score-a.score||a.p.id.localeCompare(b.p.id)).slice(0,12);
}
function aiRosterPopulationYouthIntake(){
 if(S.aiRoster.lastIntake===S.season)return false;
 S.aiRoster.lastIntake=S.season;
 const completedSeason=S.season-1;
 for(const c of S.clubs){
  if(c.id===S.club)continue;
  const a=aiRosterAcademy(c),info=worldActive()?worldClub(c.id):null;
  const graduates=[];
  for(const p of a.players){
   ageDevelopmentPlayer(p,completedSeason);
   growPlayer(p,(.65+Math.max(0,(info?.facilities||2)-2)*.08)*ageGrowth(p),false);
   if(p.age>21&&p.age<p.dev.retireAge)graduates.push(p);
  }
  a.players=a.players.filter(p=>p.age<=21&&p.age<p.dev.retireAge);
  for(const p of graduates)aiRosterGraduateAcademyPlayer(p,c.id);
  for(let k=0;![2,3].includes(S.academyGroupPolicy)&&k<6&&a.players.length<75;k++){
   const slots=POS.map((_,slot)=>({slot,count:a.players.filter(p=>naturalSlot(p,slot)).length,
    tie:(slot-c.id-S.season*6+150000)%15})).sort((a,b)=>a.count-b.count||a.tie-b.tie);
   const p=academyPlayer(c.id,slots[0].slot,S.season,300+k,false,c);
   a.players.push(p);
  }
  a.intakeSeason=S.season;
  // Fill qualified cover first, then sustainable depth. No results or cash grants.
  let sheet=buildSheet(c),serial=0;
  for(let slot=0;slot<23;slot++){
   const target=slot>=15?[1,0,2,3,5,8,9,10][slot-15]:slot;
   if(slot<15?sheet.lineup[slot]:sheet.bench[slot-15])continue;
   if(aiRosterPromote(c,target,true)){sheet=buildSheet(c);continue}
   if(c.players.length>=Math.max(40,aiRosterTarget(c))||professionalPlaces(c)<=0)continue;
   const p=academyPlayer(c.id,target,S.season,100+serial++,true);
   p.rating=clamp(c.base-15+seedHash(p.id)%9,54,82);
   delete p.skills;ensureSkills(p);renfortAuNiveau(p);delete p.dev;ensureDevelopment(p);
   if(!aiRosterFitWage(c,p,true))continue;
   p.contractEnd=S.season+Math.min(2,Math.max(1,p.dev.retireAge-p.age-1));p.academy=false;
   p.joinedSeason=S.season;p.joinedRound=S.round;c.players.push(p);aiRosterEvent(c.id,'emergency',p);sheet=buildSheet(c);
  }
  for(let n=0;n<10&&c.players.length<aiRosterTarget(c);n++){
   const needs=aiRosterDepthNeeds(c);let promoted=false;
   for(const need of needs)if(aiRosterPromote(c,need.slot,false)){promoted=true;break}
   if(!promoted)break;
  }
  aiRosterMeritPromotions(c);
  const candidates=c.players.slice().sort((x,y)=>y.rating-x.rating).slice(0,23);
  const average=candidates.reduce((sum,p)=>sum+p.rating,0)/Math.max(1,candidates.length);
  const target=clamp(Math.round(average*.75+(info?.reputation??c.base)*.25),57,95);
  c.base=clamp(c.base+clamp(target-c.base,-2,2),57,95);
 }
 aiRosterTrimFreeAgents();aiRosterPrepareMarket();
 return true;
}
