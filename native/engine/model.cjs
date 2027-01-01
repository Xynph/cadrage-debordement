'use strict';
// Executed in the headless engine context; helpers only receive player copies.
// No presentation identity is ever written into the career/save.
module.exports=function nativeModel(){
 const presentation=c=>c?{id:c.id,slug:c.slug,city:c.city,name:c.name,abbr:c.abbr,color:c.color,stadium:c.stadium,cityImage:c.cityImage,stadiumImage:c.stadiumImage}:null;
 const catalogue=CDFranceClubs.clubs.map(c=>({...presentation(c),division:c.division,playable:true,goal:c.goal,base:c.base,cashMillions:c.cashMillions}));
 const france=!!S&&CDFranceCompetition.active(S);
 const meta={prototype:true,rosterFoundation:S?.rosterFoundation??null,rosterSources:CDRosterFoundation.resolve(S?.rosterFoundation)?.sources??{},hasCareer:!!S,week:france?S.franceMode.week:S?.round??0,roundLabel:S?label():'',canAdvanceSeason:S?.phase==='ended'&&!S?.live,mode:S?.commonDatabase?'common':france?'france30':'fictional14',database:{id:CDCommonRosters.id,version:CDCommonRosters.version,snapshot:CDCommonRosters.snapshot,ratingsVersion:CDCommonRosters.ratingsVersion,playerCount:CDCommonRosters.playerCount,clubCount:CDCommonRosters.clubCount,active:!!S?.commonDatabase},engine:france?'native-rugby':'historical',leagueId:france?CDFranceCompetition.leagueId(S):'elite',competitionRules:france?'Format professionnel français 2026–2027 ; cadence fictive de 34 semaines, monde fermé sans Division fédérale française.':null,dataDir:nativeDataDirectory,saveError:lastSaveError,catalogue,season:S?.season??null,round:S?.round??null,phase:S?.phase??null,trained:S?.trained??false,training:S?.training??null,morale:S?.morale??null,trust:S?.trust??null,rulesProfile:'XV adulte professionnel français 2025–2026 — abstractions du moteur historique'};
 if(S){const active=typeof aiRosterPopulationActive==='function'&&aiRosterPopulationActive(S);meta.population={version:S.aiRosterVersion??null,active,canEnable:typeof enablePopulationPolicy==='function'&&typeof aiRosterActive==='function'&&aiRosterActive()&&!active&&!S.live&&S.phase==='league'&&!Object.keys(S.economy?.talks||{}).length,requiresConfirmation:true,referenceAccessible:S.aiRoster?.population?.referenceAccessible??null,knownAccessible:typeof aiRosterAccessibleCount==='function'?aiRosterAccessibleCount(S):null,history:JSON.parse(JSON.stringify(S.aiRoster?.population?.history||[]))};}
 meta.feuilleMode=feuilleMode();
 // Repère de division de l'affichage Niveau / Potentiel (lettres relatives, 30 %) : moyenne, sur les clubs de notre division, de la
 // moyenne de leurs 15 meilleurs joueurs. Lecture seule, rien n'est écrit dans la partie ; absent si la division est inconnue.
 if(S?.worldMode?.leagues){try{
  const ligue=Object.values(S.worldMode.leagues).find(l=>Array.isArray(l?.members)&&l.members.includes(S.club));
  const moyennes=(ligue?.members||[]).map(id=>{const r=(S.clubs?.[id]?.players||[]).map(p=>p.rating).filter(Number.isFinite).sort((a,b)=>b-a).slice(0,15);return r.length?r.reduce((a,b)=>a+b,0)/r.length:null;}).filter(v=>v!==null);
  if(moyennes.length)meta.niveauDivision=Math.round(moyennes.reduce((a,b)=>a+b,0)/moyennes.length*10)/10;
 }catch{}}
 // Identité du manager choisie à la création (identite-manager.cjs) ; absente des carrières d'avant (rien n'est ajouté).
 if(S?.identiteManager)meta.identiteManager=JSON.parse(JSON.stringify(S.identiteManager));
 // Club créé par le joueur (club-cree.cjs) ; absent des autres carrières (rien n'est ajouté).
 if(S?.clubCree)meta.clubCree=JSON.parse(JSON.stringify(S.clubCree));
 if(!S)return {protocol:1,club:null,league:[],squad:[],next:null,history:[],messages:[],ledger:[],live:null,meta};
 // Direct seul (selection-direct.cjs) : le bloc `live`, sans le reste du modèle.
 // Météo seule (rencontre de la sélection, international-native.cjs) : même présentation que `next.meteo`.
 if(arguments[0]?.meteoAffiche){try{return meteoAffiche(arguments[0].meteoAffiche.meteo,arguments[0].meteoAffiche.pair);}catch(e){return null;}}
 if(arguments[0]?.directSeul)return S.live?vueDirect(S.live,club(),arguments[0].directSeul.fixture??null,arguments[0].directSeul.summary):null;
 const sorted=ranked(),divisionRankings=france?Object.fromEntries(['elite','accession'].map(id=>[id,CDFranceCompetition.ranked(S,id)])):null;
 const summary=c=>({id:c.id,name:c.name,abbr:c.abbr,color:c.color,stadium:c.stadium,cash:c.cash,goal:c.goal,points:c.points-(france&&typeof CDJiff!=='undefined'?CDJiff.deduction(S,c.id):0),rank:rankedFor(c).findIndex(x=>x.id===c.id)+1,presentation:presentation(S.customCompetition?c:CDFranceClubs.forCareer(S,c.id))});
 const own=club();
 const withdrawnReason='Négociation close jusqu’à la prochaine journée.';
 const currentNegotiation=(id,kind)=>{
  const talk=S.economy?.talks?.[talkKey(id,kind)];
  if(talk?.status==='counter'){
   const offre={status:talk.status,salary:talk.salaireHistorique??talk.demandeExterne??talk.acceptedSalary,years:talk.years,attempts:talk.attempts};
   if(talk.plafonne){
    const p=talkPlayer(id,kind);
    offre.role=talk.role;
    offre.signable=!!p&&talk.attempts<3&&talk.end>p.contractEnd&&talk.years<=careerContractYears(p)&&
     !talk.clause&&talk.fee===contractFee(p,kind)&&club().cash>=talk.fee&&
     (typeof dsContratsRefusMasse!=='function'||!dsContratsRefusMasse(p,talk.acceptedSalary));
   }
   // Conditions de la dernière offre (clé `memoriser`, gestion.cjs) : reprises par l'écran après un rechargement.
   if(talk.offreGardee)offre.offreGardee={...talk.offreGardee};
   return offre;
  }
  if(talk?.status==='withdrawn')return {status:talk.status};
  return null;
 };
 // Read-only ID projection; final order is stored, historical points are not.
 const archives={limit:15,seasons:(france?S.franceMode.yearbook:[]).slice(-15).map(y=>({season:y.season,champions:['elite','accession'].map((leagueId,i)=>({leagueId,clubId:y.champions[i]})),standings:Object.fromEntries(['elite','accession'].map(id=>[id,y.standings[id].slice()])),movement:{promoted:y.movement.promoted.slice(),relegated:y.movement.relegated.slice()}}))};
 const rankedFor=c=>france?divisionRankings[CDFranceCompetition.leagueId(S,c.id)]:sorted;
 // Vente de joueurs (vente-joueurs.cjs) : état de vente de chaque joueur (squad[].sale) ; prêts calculés une fois.
 const venteLoansVue=typeof venteVueJoueur==='function'&&S.economy?venteLoans():null;
 // Contrats en un coup d'œil (revue FM27, idée 12) : conseil du staff toute l'année (prolongations-staff.cjs) et rôle promis
 // au contrat (role-contrat.cjs) : squad[].conseilStaff {conseil, raison}, squad[].roleContrat {role, deduit, saison}.
 // Temps de jeu promis (idée 16) : squad[].tempsJeu (10 derniers matchs, seuil, humeur), renewal.roles / market[].roles
 // (salaire demandé et refus pour chaque rôle).
 const conseilsStaff=typeof dsContratsConseils==='function'?dsContratsConseils():null;
 const squad=own.players.map(source=>{
  const p=JSON.parse(JSON.stringify(source)),index=S.lineup.indexOf(p.id),bench=S.reserves.indexOf(p.id);
  let hash=2166136261;for(const ch of p.id){hash^=ch.charCodeAt(0);hash=Math.imul(hash,16777619);}const nativeId=/^p\d+-(\d+)-\d+$/.exec(p.id);
  const negotiation=currentNegotiation(p.id,'renew'),withdrawn=negotiation?.status==='withdrawn';
  // Pré-contrat signé ailleurs (calendrier-mutations.cjs) : plus de prolongation possible.
  const parti=typeof preContratRefusProlongation==='function'?preContratRefusProlongation(p.id):'';
  // Emprunté (prets-entrants.cjs) : son contrat reste à son club.
  const emprunt=typeof pretEntrantPret==='function'?pretEntrantPret(p.id):null;
  const renewal={available:!S.live&&!emprunt&&!withdrawn&&!parti&&p.contractEnd<contractBase()+2&&careerContractYears(p)>=Math.max(1,p.contractEnd-contractBase()+2),
   ...(typeof salaireMaxVue==='function'?salaireMaxVue(p,'renew'):{}),
   salary:askingWage(p,'renew'),fee:contractFee(p,'renew'),minYears:Math.max(1,p.contractEnd-contractBase()+2),maxYears:Math.min(3,careerContractYears(p)),
   ...(negotiation?{negotiation}:{}),...(withdrawn?{reason:withdrawnReason}:parti?{reason:parti}:{}),
   // Offre guidée (clauses-contrat.cjs) : prime à la signature et clause libératoire ; rôle promis (role-contrat.cjs, idée 16) : demande et refus pour chacun des quatre rôles.
   ...(typeof roleContratRoles==='function'&&Number.isInteger(source.contractEnd)&&!source.espoirLoan?{roles:roleContratRoles(source,'renew')}:{}),...(typeof clausesOffre==='function'?{offre:clausesOffre(p,'renew')}:{})};
  // Demande annoncée = salaire d'ouverture de l'agent (nego-donnant.cjs).
  if(renewal.available&&typeof negoDemandeAnnoncee==='function'){const v=negoDemandeAnnoncee(source);if(Number.isSafeInteger(v))renewal.ouverture=v;}
  return {...(p.appearanceBankVersion===undefined?{}:{appearanceBankVersion:p.appearanceBankVersion}),...(p.appearanceId===undefined?{}:{appearanceId:p.appearanceId}),rosterProfile:p.rosterProfile??null,...(p.espoirLoan?{calledUp:true}:{}),id:p.id,name:p.name,...(typeof source.rq==='string'?{releve:source.rq}:{}),...(()=>{const c=typeof CDCapsJoueurs!=='undefined'?CDCapsJoueurs.pourClub(S)[source.id]:null;return c?{cap:{sens:c.sens,crans:c.crans,de:c.de,vers:c.vers,depuis:c.depuis}}:{};})(),...(()=>{const f=typeof CDReleveQualites!=='undefined'&&typeof CDReleveQualites.fleches==='function'?CDReleveQualites.fleches(source):null;return f?{fleches:f}:{};})(),pos:p.pos,fam:p.fam,age:p.age,rating:p.rating,note:roleNote(p),potential:potentialAtRole(p),condition:p.condition,...(conditionSemaineBase(p)!==p.condition?{conditionSeance:conditionSemaineBase(p)}:{}),physicalLoad:physicalLoadValue(p),loadPlan:physicalPlan(p),loadMode:physicalModeFor(p,S.club),avisKine:avisKine(p),...(typeof intensiteAutoPour==='function'?{autoModes:Object.fromEntries(INTENSITE_AUTO_MODES.map(base=>[base,intensiteAutoPour(p,base)]))}:{}),injury:p.injury,...(p.suspension>0?{suspension:p.suspension}:{}),...(typeof valeurFragilite==='function'?{fragilite:valeurFragilite(p),risqueBlessure:Math.round((p.condition<55?7:2.5)*facteurFragilite(p)*10)/10}:{}),...(p.injury>0?{rechute:Number.isFinite(p.injuryRelapse)?Math.max(0,Math.min(100,Math.round(p.injuryRelapse*(typeof facteurFragilite==='function'?facteurFragilite(p):1)))):0}:{}),...(p.injury>0&&p.injuryType?{injuryType:p.injuryType,...(p.injuryCause?{injuryCause:p.injuryCause}:{}),...(p.injuryDate?{injuryDate:p.injuryDate}:{})}:p.injury>0&&p.commotion?.protocole?{injuryType:'commotion',injuryCause:'match',injuryDate:p.commotion.protocole.date}:{}),...(p.commotion?{commotion:{n:p.commotion.n,derniere:p.commotion.hist[p.commotion.hist.length-1].date,retour:p.commotion.protocole?.retour??p.commotion.hist[p.commotion.hist.length-1].retour,enCours:!!p.commotion.protocole}}:{}),salary:p.salary,marketValue:typeof transferValue==='function'?Math.round(transferValue(JSON.parse(JSON.stringify(source)))):null,contractEnd:p.contractEnd??null,renewal,...(emprunt?{pretEntrant:emprunt}:{}),contractLabel:p.espoirLoan?'Appelé du centre de formation':p.contractEnd==null?'Sans contrat professionnel':contractLabel(p),minutes:p.dev?.minutes??0,appearances:p.dev?.appearances??0,status:clubMatchAbsence(p)??(index>=0?'Titulaire':bench>=0?'Remplaçant':'Hors groupe'),shirtNumber:p.suspension>0?null:index>=0?index+1:bench>=0?bench+16:null,...nativePlayerAttributes(p),attributes:Object.fromEntries(Object.keys(ATTR).map(k=>[k,skill(p,k)])),portraitIndex:nativeId?Number(nativeId[1])%32:(hash>>>0)%32,...(venteLoansVue?{sale:venteVueJoueur(source,venteLoansVue),...(x=>x?{prixVente:x}:{})(typeof ventePrixRealiste==='function'?ventePrixRealiste(source):null)}:{}),...(typeof preContratVueJoueur==='function'?preContratVueJoueur(source):{}),...(conseilsStaff?.has(p.id)?{conseilStaff:conseilsStaff.get(p.id)}:{}),...(typeof roleContratJoueur==='function'&&roleContratJoueur(source)?{roleContrat:roleContratJoueur(source)}:{}),...(()=>{const t=typeof roleContratTempsJeu==='function'?roleContratTempsJeu(source):null;return t?{tempsJeu:t}:{};})(),
   // Clause signée au contrat (clauses-contrat.cjs, lecture seule) : montant, et « départ » pour la clause de départ (France).
   ...(()=>{const c=typeof clauseJoueur==='function'?clauseJoueur(source,own.id):null;return c&&c.niveau!=='ia'?{clauseContrat:{montant:c.montant,...(c.depart===true?{depart:true}:{})}}:{};})(),
   // Clauses négociées « donnant-donnant » (nego-donnant.cjs, lecture seule) : logement, primes, hausse, départ si relégation.
   ...(()=>{const a=typeof negoAvantagesJoueur==='function'?negoAvantagesJoueur(source):null;return a?{avantagesContrat:a}:{};})()};
 });
 const places=professionalPlaces(own),cash=own.cash;
 // Budget de transferts (budget-transferts.cjs) : contexte calculé une fois pour tous les devis ; null hors budget de saison.
 const transferBudget=typeof budgetTransfertsContexte==='function'?budgetTransfertsContexte():null;
 // Statut JIFF / EQP de la piste pour le club du manager (null hors championnat à quota).
 const quotaBadge=p=>typeof CDJiff!=='undefined'&&CDJiff&&typeof CDJiff.marketBadge==='function'&&S.jiff?.version===1?CDJiff.marketBadge(S,p):null;
 const calendrierFerme=typeof calendrierRefusRecrue==='function'?calendrierRefusRecrue():'';
 // Forme récente (5 dernières notes de match, adversaire et score : match-notes.cjs), null sans match noté.
 const formeRecente=id=>typeof CDMatchNotes!=='undefined'&&CDMatchNotes&&typeof CDMatchNotes.formeJoueur==='function'?CDMatchNotes.formeJoueur(id):null;
 // Prêt d'une piste du marché (rapport du recruteur, 22/11/2026) : son club le prêterait s'il a 23 ans ou moins
 // (« jeune ») ou s'il n'entre pas dans les 23 meilleures notes de son club (« hors des 23 ») ; sinon il compte
 // dans le groupe de son club (« cadre »). Piste sans club identifié : seul l'âge compte. Information seulement :
 // aucune commande de prêt entrant n'existe dans l'offre au joueur.
 const pretPiste=p=>{
  if(Number.isFinite(p.age)&&p.age<=23)return {possible:true,reason:'jeune'};
  const ci=p.population?.clubId,c=Number.isInteger(ci)?S.clubs[ci]:null;
  if(c&&Array.isArray(c.players)&&Number.isFinite(p.rating)){
   const meilleurs=c.players.filter(x=>x.id!==p.id&&Number.isFinite(x.rating)&&x.rating>p.rating).length;
   if(meilleurs>=23)return {possible:true,reason:'hors-23'};
  }
  return {possible:false,reason:'cadre'};
 };
 // Salaire auquel l'agent ouvrira (nego-donnant.cjs) : montré par l'écran à la place de `salary`, qui reste le devis du marché.
 const annonceLibre=source=>{const n=typeof negoDemandeLibre==='function'&&negoDemandeLibre(source);return n?{salaireOuverture:n}:{};};
 const market=(typeof recrueMemoAvec==='function'?recrueMemoAvec:f=>f())(()=>(typeof nativeProjectionMinimale!=='undefined'&&nativeProjectionMinimale===true?[]:S.market).map(source=>{
  const p=JSON.parse(JSON.stringify(source));
  const negotiation=currentNegotiation(p.id,'recruit'),maxYears=Math.min(3,careerContractYears(p));
  const withdrawn=negotiation?.status==='withdrawn';
  const fee=contractFee(p,'recruit'),horsBudget=transferBudget?budgetTransfertsRefus(fee,transferBudget):null;
  // Calendrier du recrutement (calendrier-mutations.cjs) : raison écrite avec la date de réouverture.
  const vedette=typeof vedetteRefus==='function'?vedetteRefus(source):'';
  // Préférences d'un très bon libre (ai-roster-cycle.js) : ici au mieux (place de titulaire promise).
  const envie=vedette||typeof aiRosterLibreRefus!=='function'?'':aiRosterLibreRefus(source,'titulaire')?.raison??'';
  const reason=S.live?'Match en cours':vedette?vedette:envie?envie:calendrierFerme?calendrierFerme:places<=0?'Effectif complet':cash<p.price?'Trésorerie insuffisante':horsBudget?horsBudget:maxYears<1?'Retraite prévue':withdrawn?withdrawnReason:'';
  const available=!S.live&&!vedette&&!envie&&!calendrierFerme&&places>0&&cash>=p.price&&!horsBudget&&maxYears>=1&&!withdrawn;
  return {...(p.appearanceBankVersion===undefined?{}:{appearanceBankVersion:p.appearanceBankVersion}),...(p.appearanceId===undefined?{}:{appearanceId:p.appearanceId}),id:p.id,name:p.name,pos:p.pos,age:p.age,rating:p.rating,...nativePlayerAttributes(p),
   // Demandes lues sur le joueur du marché (`source`), pas sur sa copie : la passe ne les calcule qu'une fois par joueur.
   ...(typeof salaireMaxVue==='function'?salaireMaxVue(source,'recruit'):{}),
   salary:askingWage(source,'recruit'),...annonceLibre(source),fee,minYears:1,maxYears,available,reason,...(vedette?{vedette:true}:{}),loan:pretPiste(p),...(typeof clausesOffre==='function'?{offre:clausesOffre(source,'recruit')}:{}),...(negotiation?{negotiation}:{}),...(quotaBadge(p)?{quota:quotaBadge(p)}:{}),...(formeRecente(p.id)?{formeRecente:formeRecente(p.id)}:{}),...(typeof roleContratRoles==='function'?{roles:roleContratRoles(source,'recruit')}:{}),...(typeof tonAgentVue==='function'?{agent:tonAgentVue(p.id)}:{})};
 }));
 const pair=nextMatch(),l=S.live;
 // Météo vue par le manager : libellé, conseil du staff (sans la phrase du vent, composée par l'écran avec
 // les noms affichés) et camp qui a le vent dans le dos à chaque période ([1re, 2e]), null sans vent orienté.
 // Déclaration de fonction (hissée) : aussi lue par le direct seul (vueDirect, directSeul), qui répond avant ce point.
 function liveMeteo(l){if(typeof meteoLibelle!=='function')return null;const actif=meteoActive(l),m=actif?l.meteo:{};
  return {libelle:meteoLibelle(l),conseil:actif?meteoConseilBase(l,m):null,pluie:m.pluie||0,vent:m.vent||0,chaleur:m.chaleur||0,terrain:m.terrain||null,
   ventDos:ventSensActif(l)?[l.meteo.sens,1-l.meteo.sens]:null};}
 // Météo annoncée {weather, pluie, vent, chaleur, terrain, sens, date} → forme de `next.meteo` (hissée : aussi lue
 // seule, `meteoAffiche`, pour la rencontre de la sélection, international-native.cjs).
 function meteoAffiche(m,pair){if(!m||typeof WEATHER_RULES==='undefined')return null;
  const f={pair,weather:m.weather,...(WEATHER_RULES?{weatherVersion:1,meteo:{pluie:m.pluie,vent:m.vent,chaleur:m.chaleur,terrain:m.terrain,sens:m.sens},...(typeof WIND_DIRECTION_RULES!=='undefined'&&WIND_DIRECTION_RULES?{windVersion:1}:{})}:{})};
  return {...liveMeteo(f),date:m.date};}
 // Météo annoncée la veille du prochain match du club (world-career.cjs), même format que `live.meteo` : la
 // rencontre fictive porte les mêmes versions de règles que celle du coup d'envoi. null avant la veille.
 const nextMeteo=()=>{try{const m=typeof CDWorldCareer!=='undefined'&&typeof CDWorldCareer.meteoAnnoncee==='function'?CDWorldCareer.meteoAnnoncee(S):null;return pair?meteoAffiche(m,pair):null;}catch(e){return null;}};
 const fixture=france?CDFranceCompetition.userFixture(S):null;
 const errors=sheetErrors(),all=[...S.lineup,...S.reserves];
 // Convoqués ou absents le jour du prochain match (tournée, congés d'un amical) : jamais proposés sur la feuille, et
 // celui qui y reste est une place à corriger, comme le compte de la feuille du moteur (world-career.cjs, feuilleStatus).
 const partis=typeof CDWorldCareer!=='undefined'&&CDWorldCareer.active(S)&&!S.live?new Set(own.players.filter(p=>CDWorldCareer.clubReleaseOn(S,p.id)).map(p=>p.id)):new Set();
 const selection={valid:errors.length===0,errors,slots:all.map((playerId,slot)=>({
  slot,
  ...(typeof nativePositionAptitudes==='undefined'?{}:{positionNumber:nativePositionAptitudes.positionNumber(slot)}),
  label:slot<15?POS[slot]:BENCH_LABELS[slot-15],
  playerId,
  eligibleIds:own.players.filter(p=>!p.injury&&!partis.has(p.id)&&(slot<15?slotEligible(p,slot):benchEligible(p,slot-15))).map(p=>p.id)
 }))};
 // Alerte de fatigue (Gabi) : titulaires de la feuille du prochain match sous 70 % de condition et remplaçants frais.
 if(!errors.length&&!l&&pair&&S.phase!=='ended'&&typeof nativePositionAptitudes!=='undefined'){const advice=nativePositionAptitudes.fatigueAdvice(own,S.lineup,S.reserves,70);if(advice)selection.fatigue=advice;}
 // Alerte de quota (Gabi) : JIFF (Top 14, Pro D2) ou EQP (Premiership) sous la trajectoire de la moyenne exigée.
 if(!errors.length&&!l&&pair&&S.phase==='league'&&typeof nativePositionAptitudes!=='undefined'&&typeof nativePositionAptitudes.quotaAdvice==='function'){const advice=nativePositionAptitudes.quotaAdvice(own,S.lineup,S.reserves);if(advice)selection.quota=advice;}
 // Avis du staff sur la feuille (match-actions.js, lot 3) : postes où il composerait autrement, avec sa raison.
 const proposee=!errors.length&&!l&&pair&&typeof staffSheetAdvice==='function'?buildSheet(club()):null;
 if(proposee){const avis=staffSheetAdvice(proposee);if(avis)selection.staffAdvice=avis;}
 // Ce qui a fait pencher le staff, place par place (Composition : choix surprenants).
 if(proposee&&typeof staffSheetReasons==='function'){
  const causes=staffSheetReasons(proposee),mots=staffReasonWords(causes);
  causes?.forEach((raisons,i)=>{if(raisons&&Object.keys(raisons).length)Object.assign(selection.slots[i],{raisons,...(mots?.[i]?{raisonsMots:mots[i]}:{})});});
 }
 // Bulle de composition de Gabi : à chaque maillot du XV, elle ne propose que des joueurs que le staff place devant.
 if(!errors.length&&!l&&pair&&typeof staffSheetBetter==='function')staffSheetBetter()?.forEach((ids,i)=>{if(ids)selection.slots[i].mieuxIds=ids;});
 if(errors.length&&!l&&S.phase!=='ended'){
  const team={...own,players:own.players.map(p=>({...p}))};
  const sheet=buildSheet(team,S.lineup,S.reserves);
  const slots=vacantMatchSlots(sheet.lineup,sheet.bench);
  if(slots.length){
   const places=professionalPlaces(own);
   const coverSalary=typeof budgetActif==='function'&&budgetActif()?budgetPlancherHebdo():COVER_WEEKLY_SALARY,quote={slots,places,weeklySalary:coverSalary,totalWeeklySalary:slots.length*coverSalary};
   if(places>=slots.length&&typeof budgetDevisRenforts==='function'&&budgetActif()&&budgetMonde()){
    quote.contracts=budgetDevisRenforts();
    quote.totalWeeklySalary=quote.contracts.reduce((sum,c)=>sum+c.salary,0);
    quote.weeklySalary=quote.contracts.every(c=>c.salary===quote.contracts[0]?.salary)?quote.contracts[0]?.salary:null;
   }
   if(!S.trained&&team.players.some(p=>p.injury===1)){
    const recovered={...team,players:team.players.map(p=>p.injury===1?{...p,injury:0}:p)};
    const after=buildSheet(recovered,S.lineup,S.reserves);
    if(vacantMatchSlots(after.lineup,after.bench).length<slots.length)quote.reviewAfterTraining=true;
   }
   // Les jeunes du centre d'abord ; les renforts en second choix, s'ils sont nettement meilleurs.
   const jeunes=typeof nativeSystems!=='undefined'?nativeSystems.domain('espoirsMatch')?.devisJeunes(S):null;
   if(jeunes?.length){
    const renforts=quote.contracts?budgetDevisRenforts(true):[];
    // Visage et âge de chaque ligne de la page « Feuille incomplète » (affichage seul).
    const viviers=[team.players,S.development?.academy||[],S.economy?.freeAgents||[],S.market||[]];
    const visage=x=>{
     const p=viviers.reduce((trouve,v)=>trouve||v.find(q=>q.id===x.id),null);
     if(!p)return x;
     let hash=2166136261;for(const ch of p.id){hash^=ch.charCodeAt(0);hash=Math.imul(hash,16777619);}const nativeId=/^p\d+-(\d+)-\d+$/.exec(p.id);
     return {...x,age:p.age,portraitIndex:nativeId?Number(nativeId[1])%32:(hash>>>0)%32,rosterProfile:p.rosterProfile??null,
      ...(p.appearanceBankVersion===undefined?{}:{appearanceBankVersion:p.appearanceBankVersion}),...(p.appearanceId===undefined?{}:{appearanceId:p.appearanceId}),
      ...(p.identity?{identity:JSON.parse(JSON.stringify(p.identity))}:{}),...(p.portraitPath?{portraitPath:p.portraitPath}:{})};
    };
    const proposes=renforts.map(visage);
    Object.assign(quote,{jeunes:jeunes.map(visage),complement:{contracts:proposes,totalWeeklySalary:proposes.reduce((sum,c)=>sum+c.salary,0)}});
   }
   selection.coverage=quote;
  }
 }
 // Feuille incomplète : jeune du centre proposé pour chaque place vide (espoirs-match.cjs), à côté du match à 22.
 if(errors.length&&!l&&S.phase!=='ended'&&typeof nativeSystems!=='undefined'){const espoirs=nativeSystems.domain('espoirsMatch')?.offers(S);if(espoirs)selection.espoirs=espoirs;}
 const tactics={attack:S.tactic,defense:S.defence||'equilibre',attacks:Object.entries(TACTICS).map(([id,[label,description]])=>({id,label,description})),defenses:Object.entries(DEFENCES).map(([id,[label,description]])=>({id,label,description})),penalty:S.live&&S.live.userSide>=0?(S.live.penaltyPolicies?.[S.live.userSide]||'auto'):'auto',penalties:Object.entries(PENALTY_POLICIES).map(([id,label])=>({id,label})),...(typeof playerRolesView==='function'?{roles:playerRolesView()}:{})};
 const row=c=>({...summary(c),played:c.played,won:c.won,drawn:c.drawn,lost:c.lost,pf:c.pf,pa:c.pa,bonus:c.bonus,form:c.form});
 const leagues=france?['elite','accession'].map(id=>({id,name:id==='elite'?'Élite — 14 clubs':'Accession — 16 clubs',phase:S.franceMode.leagues[id].phase,champion:S.franceMode.leagues[id].champion===null?null:summary(S.clubs[S.franceMode.leagues[id].champion]),finalist:S.franceMode.leagues[id].finalist===null?null:summary(S.clubs[S.franceMode.leagues[id].finalist]),rows:divisionRankings[id].map(row)})):[{id:'elite',name:'Ligue Première',rows:sorted.map(row)}];
 const leagueId=france?CDFranceCompetition.leagueId(S):'elite';
 const calendar=S.schedule.flatMap((pairs,r)=>pairs.filter(p=>p.includes(S.club)).map(p=>{const result=S.history.find(x=>x.phase==='league'&&x.round===r&&x.pair[0]===p[0]&&x.pair[1]===p[1]);return {id:result?.fixtureId||'calendar-'+r,label:'Journée '+(r+1),week:france?CDFranceCompetition.regularWeek(leagueId,r):r,home:summary(S.clubs[p[0]]),away:summary(S.clubs[p[1]]),score:result?.score||null,played:!!result,phase:'league',leagueId,neutral:false};}));
 for(const r of S.history.filter(x=>x.phase!=='league'&&x.pair.includes(S.club)))calendar.push({id:r.fixtureId||r.phase,label:r.phase,week:r.week??S.round,home:summary(S.clubs[r.pair[0]]),away:summary(S.clubs[r.pair[1]]),score:r.score,played:true,phase:r.phase,leagueId:r.leagueId||leagueId,neutral:r.neutral??['semi','final'].includes(r.phase)});
 if(fixture&&fixture.phase!=='league')calendar.push({id:fixture.fixtureId,label:label(),week:fixture.week,home:summary(S.clubs[fixture.pair[0]]),away:summary(S.clubs[fixture.pair[1]]),score:null,played:false,phase:fixture.phase,leagueId:fixture.leagueId,neutral:fixture.neutral});
 // Bloc `live` du modèle (direct en cours), aussi appelé seul : direct de la sélection dirigée (selection-direct.cjs),
 // avec ses propres résumés d’équipes (`summary`).
 function vueDirect(l,own,fixture,summary){
  const resultDecision=l?.finished?(()=>{const winner=l.winner??(l.score[0]===l.score[1]?null:l.pair[l.score[0]>l.score[1]?0:1]),kind=l.decision?.method||(winner===null?'draw':'score'),reason={tries:'au nombre d’essais',penalties:'au nombre de pénalités réussies',drops:'au nombre de drops',redCards:'au nombre d’exclusions',shootout:'aux tirs au but'}[kind];return {...(l.decision||{}),kind,winner,...(reason?{motif:reason}:{}),label:winner===null?'Match nul.':(reason?'Qualification de ':'Victoire de ')+S.clubs[winner].name+(reason?' '+reason:'')+'.'};})():null;
  const livePlayer=id=>{const p=own.players.find(x=>x.id===id);return p?{...(p.appearanceBankVersion===undefined?{}:{appearanceBankVersion:p.appearanceBankVersion}),...(p.appearanceId===undefined?{}:{appearanceId:p.appearanceId}),id:p.id,name:p.name,pos:p.pos,condition:p.condition,injury:p.injury,rating:p.rating}:null;};
  // Banc lisible (écran Équipe / match 2D) : minutes jouées et disponibilité typée de chaque joueur du XV et du banc.
  // `minutes` : entier, sh.minutes[id] (0 si absent). `dispo`, par priorité : 'exclu' (carton rouge) > 'carton'
  // (exclusion temporaire en cours) > 'blesse' (injury>0, ou sorti sur incident de match : blessure ou saignement, l.incidents) > 'hia' (choc à la tête : évaluation ou sortie sur commotion, l.hia) > 'sorti' (déjà
  // entré dans le match et plus sur le terrain : un retour tactique reste possible tant que `retoursTactiquesRestants`
  // > 0, règles révisées) > 'dispo'. Aucun poids d'effet du moteur n'est exposé (jamais l'effet exact avant d'agir).
  const livePlayerMatch=(id,l,enJeu)=>{const b=livePlayer(id);if(!b)return b;const sh=l.sheets[l.userSide],side=l.userSide,tient=h=>h.side===side&&h.id===id&&(h.etat==='en_cours'||h.etat==='definitif'),
    incidentBloque=Array.isArray(l.incidents)&&l.incidents.some(tient),hiaBloque=Array.isArray(l.hia)&&l.hia.some(tient);
   const dispo=sh.sentOff?.includes(id)?'exclu':sh.cards?.some(c=>c.id===id&&c.until>l.minute)?'carton':b.injury>0||incidentBloque?'blesse':hiaBloque?'hia':!enJeu&&sh.used?.includes(id)?'sorti':'dispo';
   return {...b,minutes:Math.max(0,Math.floor(Number(sh.minutes?.[id])||0)),dispo};};
  // XV de la fenêtre Équipe : un pilier ou talonneur en exclusion temporaire garde son poste (pastille Carton), comme tout
  // joueur exclu ; le moteur (dist/frontrow.js) vide sa place et le range sur le banc jusqu'à la mêlée qui fait entrer un
  // spécialiste. Rouge ou joueur sorti pour ce spécialiste : poste vacant, l'équipe joue vraiment à moins.
  const xvDirect=l?(()=>{const sh=l.sheets[l.userSide],on=sh.on.map((id,slot)=>id??(sh.front?.exclusions||[]).filter(e=>e.slot===slot&&e.kind==='yellow'&&!e.closed&&sh.bench.includes(e.id)).at(-1)?.id??null);return {on,bench:sh.bench.filter(id=>!on.includes(id))};})():null;
  // Sans pilotage, le banc indique qui pourra entrer une fois le match en pause.
  const changementOuvert=l&&!l.finished&&(l.pilotageVersion===1&&l.pilotage||l.paused&&!presentationPending(l));
  // Ancien direct (sans banc v1) : options de main, à l'identique ; le banc 2D garde alors son affichage de main.
  const ancienBanc=!!l&&!bancRules(l);
  const substitutions=ancienBanc?l.sheets[l.userSide].on.map((outId,i)=>({slot:i,label:POS[i],outId,inIds:changementOuvert?eligibleChanges(l,l.userSide,i).map(p=>p.id):[]})):l?.sheets[l.userSide].on.map((outId,slot)=>{
   const eligibleIds=l.finished?[]:eligibleChanges(l,l.userSide,slot).map(p=>p.id);
   return {slot,label:POS[slot],outId,inIds:changementOuvert?eligibleIds:[],...(!changementOuvert&&!l.finished?{eligibleIds}:{})};
  });
  let statsRows=[];
  if(l){const [a,b]=l.stats,total=a.possession+b.possession;statsRows=[
   ['Possession',total?Math.round(a.possession/total*100)+'%':'—',total?Math.round(b.possession/total*100)+'%':'—'],
   ['Territoire',total?Math.round(a.territory/total)+'%':'—',total?Math.round(b.territory/total)+'%':'—'],
   ['Mêlées conservées',a.scrumsWon+' / '+a.scrums,b.scrumsWon+' / '+b.scrums],
   ...(l.uncontestedScrums?.some(count=>count>0)?[['Dont non disputées',...l.uncontestedScrums]]:[]),
   // Arbitrage fin (dist/arbitrage.js) : sous le compte, une ligne courte par équipe (lancers pas droits ; pénalités par famille).
   ['Touches conservées',a.lineoutsWon+' / '+a.lineouts,b.lineoutsWon+' / '+b.lineouts,a.lineoutNotStraight||b.lineoutNotStraight?l.pair.map((ci,s)=>{const n=l.stats[s].lineoutNotStraight||0;return S.clubs[ci].abbr+' · '+(n?n+' lancer'+(n>1?'s':'')+' pas droit'+(n>1?'s':''):'aucun lancer pas droit')}):null],
   ['Pénalités concédées',a.penalties,b.penalties,typeof arbitrageResume==='function'&&a.penaltyFamilies&&b.penaltyFamilies?l.pair.map((ci,s)=>S.clubs[ci].abbr+' · '+arbitrageResume(l.stats[s])):null],['Cartons jaunes',a.yellows,b.yellows],
   // Feuille des points : essais × 5 (essai de pénalité : 7, sans transformation à tirer) + transformations × 2 +
   // pénalités × 3 + drops × 3 = le score. Essai de pénalité et drop : une ligne à eux, seulement quand il y en a.
   ['Essais',l.tries[0],l.tries[1]],
   ...(a.penaltyTries||b.penaltyTries?[['Dont essais de pénalité',a.penaltyTries||0,b.penaltyTries||0,l.pair.flatMap((ci,s)=>l.events.filter(e=>e.scene?.loi==='essai-penalite'&&e.scene.team===s).map(e=>S.clubs[ci].abbr+' · '+e.min+'′ : 7 points, sans transformation'))]]:[]),
   // Drops (dropAttempts, drops) : comptés avec les buts du moteur, retirés des tirs de pénalité affichés.
   ['Tirs de pénalité',(a.goals-(a.drops||0))+' / '+(a.goalAttempts-(a.dropAttempts||0)),(b.goals-(b.drops||0))+' / '+(b.goalAttempts-(b.dropAttempts||0))],
   ['Transformations',(a.conversions-(a.penaltyTries||0))+' / '+(a.conversionAttempts-(a.penaltyTries||0)),(b.conversions-(b.penaltyTries||0))+' / '+(b.conversionAttempts-(b.penaltyTries||0))],
   ...(a.drops||b.drops?[['Drops réussis',a.drops||0,b.drops||0]]:[])
  ].map(([label,home,away,detail])=>({label,home,away,...(detail?{detail}:{})}));}
  // Match fini : fiches des adversaires entrés en jeu (attributs toujours visibles, Léo, 01/01/2027), lues par l'après-match.
  const fichesAdverses=()=>{
   const adv=l.finished&&l.pair.includes(S.club)?l.pair[1-l.userSide]:null,fiches=adv!==null&&typeof nativeSystems!=='undefined'?nativeSystems.domain('clubSheet')?.lignesNiveau?.(S,(l.sheets[1-l.userSide]?.used||[]).map(id=>[id,adv])):null;
   return fiches&&Object.keys(fiches).length?{fichesAdverses:Object.values(fiches)}:{};
  };
  return {...fichesAdverses(),lineup:xvDirect.on.map(id=>livePlayerMatch(id,l,true)),reserves:xvDirect.bench.map(id=>livePlayerMatch(id,l,false)),remplacementsRestants:replacementsLeft(l,l.userSide),retoursTactiquesRestants:bancRules(l)?0:Math.max(0,4-(l.sheets[l.userSide].tacticalReturns||0)),substitutions,...(ancienBanc?{ancienBanc}:{}),numeros:Object.fromEntries(l.sheets.flatMap(sh=>(Array.isArray(sh.nominated)?sh.nominated:[]).map((id,i)=>[id,i+1]))),tactics:{attack:l.tactics[l.userSide],defense:l.defences?.[l.userSide]||'equilibre'},decision:resultDecision,neutral:fixture?.neutral??false,minute:l.minute,horloge:matchClock(l),period:l.flow?.period??(l.minute>40?2:1),score:l.score,tries:l.tries,paused:l.paused,finished:l.finished,halftime:l.halftime,atBreak:atHalftime(l),weather:l.weather,meteo:liveMeteo(l),pair:l.pair,teams:l.pair.map(id=>summary(S.clubs[id])),events:l.events,stats:l.stats,statsRows,...(typeof nativeSystems!=='undefined'&&nativeSystems.domain('matchIncidents')?nativeSystems.domain('matchIncidents').live(l):{}),...(typeof pilotageProjection==='function'&&l.pilotage?{pilotage:pilotageProjection(l)}:{}),...(typeof CDFinisseurs!=='undefined'?CDFinisseurs.live(l):{}),scene:CDMatch3DAdapter.normalize(matchScene(l))};
 }
 const indisponibles=new Set(squad.filter(p=>!clubMatchEligible(p)).map(p=>p.id));
 if(indisponibles.size)for(const slot of selection.slots)slot.eligibleIds=slot.eligibleIds.filter(id=>!indisponibles.has(id));
 // Les actualités et la boîte du manager gardent le même ordre de réception.
 // Un titre peut se répéter. Associer chaque corps à son occurrence dans les actualités.
 const corpsActualites={}, boite=S.manager?.inbox??[];
 let dernier=-1;
 for(const [index,titre] of S.news.entries()){
  const trouve=boite.findIndex((m,i)=>i>dernier&&m.title===titre);
  if(trouve<0)continue;
  dernier=trouve;
  if(boite[trouve].body)corpsActualites[index]=boite[trouve].body;
 }
 return {protocol:1,lineup:S.lineup.slice(),reserves:S.reserves.slice(),captain:null,kicker:typeof staffKickerId==='function'?staffKickerId():(S.playerRoles?.buteur&&S.lineup.includes(S.playerRoles.buteur)?S.playerRoles.buteur:chooseScorer(own,S.lineup)?.id)||null,selection,tactics,calendar,leagues,market,...(typeof venteVue==='function'?{sales:venteVue()}:{}),...(typeof calendrierVue==='function'?{mutations:calendrierVue()}:{}),figures:(()=>{
  // Chiffres lus par plusieurs écrans : une seule source (club-budget.cjs), jamais recalculés côté interface.
  const w=typeof chiffresMasse==='function'?chiffresMasse():{joueursHebdo:own.players.reduce((n,p)=>n+p.salary,0)};
  const c=typeof chiffresContrats==='function'?chiffresContrats():null;
  return {payroll:w,contracts:c?{season:c.saison,horizonSeason:c.horizonSaison,squadSize:c.effectif,endOfSeason:c.finDeSaison.length,byHorizon:c.horizon.length}:null};
 })(),groupHistory:Array.isArray(S.groupHistory)?S.groupHistory.map(x=>({...x})):[],finance:{cash:own.cash,wage:typeof chiffresMasse==='function'?chiffresMasse().joueursHebdo:own.players.reduce((n,p)=>n+p.salary,0),ledger:S.ledger,cashHistory:Array.isArray(S.cashHistory)?S.cashHistory.map(x=>({...x})):[],...(typeof budgetTransfertsVue==='function'?{transferBudget:budgetTransfertsVue()}:{}),...(typeof budgetSalairesVue==='function'&&S.budgetSalaires?{salaryBudget:budgetSalairesVue()}:{}),...(typeof santeClassement==='function'&&budgetActif()?{clubs:santeClassement(S.club),health:santeFiche(S.club)}:{}),...(typeof budgetActif==='function'&&budgetActif()?{notice:'Salaires dus sur 52 semaines, payés sur les '+wageForecastWeeks()+' semaines de la saison.',salaryFloor:budgetPlancherHebdo()}:{notice:'Montants fictifs. '+(france?'34 semaines payées par saison. Monde fermé sans Division fédérale française.':'29 semaines payées par saison.')})},club:summary(own),league:sorted.map(c=>({...summary(c),played:c.played,won:c.won,drawn:c.drawn,lost:c.lost,pf:c.pf,pa:c.pa,bonus:c.bonus,form:c.form})),squad,
  next:pair?{pair,home:summary(S.clubs[pair[0]]),away:summary(S.clubs[pair[1]]),label:label(),round:S.round,week:meta.week,neutral:fixture?.neutral??['semi','final'].includes(S.phase),phase:fixture?.phase??S.phase,...(()=>{const m=nextMeteo();return m?{meteo:m}:{};})()}:null,
  archives,history:S.history,messages:S.news,corpsActualites,ledger:S.ledger,
  live:l?vueDirect(l,own,fixture,summary):null,meta};
};
