'use strict';
function worldSchedule(){
 const countryTimezones={FR:'Europe/Paris',GB:'Europe/London',IE:'Europe/Dublin',IT:'Europe/Rome',ZA:'Africa/Johannesburg',
  GE:'Asia/Tbilisi',JP:'Asia/Tokyo',NZ:'Pacific/Auckland',FJ:'Pacific/Fiji'};
 const pacificTimezones={'srp:brumbies':'Australia/Canberra','srp:reds':'Australia/Brisbane',
  'srp:waratahs':'Australia/Sydney','srp:force':'Australia/Perth'};
 const timeFormats=new Map();
 function localTime(utc,timezone){
  if(!timeFormats.has(timezone))timeFormats.set(timezone,new Intl.DateTimeFormat('fr-FR',{
   timeZone:timezone,hour:'2-digit',minute:'2-digit',hourCycle:'h23'
  }));
  return timeFormats.get(timezone).format(new Date(utc));
 }
 function scheduleProof(f,registry){
  const home=registry.clubs[f.homeId];
  const timezone=f.timezone??(f.venuePolicy==='centralised-super-round'?'Pacific/Auckland':
   f.neutral&&f.venueRegion==='Europe'?'Europe/Paris':pacificTimezones[home?.key]??countryTimezones[home?.country]??'Europe/Paris');
  const kickoffUtc=f.kickoffUtc??null;
  const weekday=new Date(f.date+'T00:00:00Z').getUTCDay();
  // Amical : l'heure annoncée des semaines avant (section `amicaux`, plus bas : même valeur) reste celle du jour du match (25/12/2026 : 18:00 puis 16:00).
  const kickoffLocal=f.kickoffLocal??(kickoffUtc?localTime(kickoffUtc,timezone):f.competitionId==='amical'?'18:00':({0:'15:00',6:'16:00'}[weekday]??'19:30'));
  const kickoffSource=f.kickoffSource??(f.kickoffLocal||kickoffUtc?'published':'simulated-not-official');
  const source=f.scheduleSource??'generated-game';
  const dateSource=f.dateStatus??f.dateSource??(source==='official-snapshot-provisional'?'published-provisional':
   source.startsWith('official-')?'published':source==='game-adjusted-from-official'?'simulation-adjusted-from-published':'generated');
  return {dateSource,dateWindow:f.dateWindow??[],kickoffLocal,kickoffUtc,kickoffSource,timezone,scheduleSource:source,
   ...(f.sourceRef?{sourceRef:f.sourceRef}:{}),...(f.sourceDate?{sourceDate:f.sourceDate}:{}),
   ...(f.competitionId.startsWith('jlo-')?{dateOptions:f.dateOptions??[],leg:f.leg??null}:{})};
 }
 return scheduleProof;
}

module.exports=function worldModel(base,fixtureVenue,clubHistory,rotationPremiereLigne,scheduleProof){
 const W=CDWorldCareer,copy=x=>JSON.parse(JSON.stringify(x));
 const catalogues=new WeakMap();
 const positions=['Piliers','Talonneurs','Deuxièmes lignes','Troisièmes lignes','Demis de mêlée','Demis d’ouverture','Ailiers','Centres','Arrières'];
 const starterSlots=positions.map((_,family)=>FAMILIES.filter(slot=>slot===family).length);
 const round=value=>Math.round(value*10)/10;
 function rankLine(lanes,depth){
  let filled=0,expected=0,points=0;
  for(const lane of lanes){
   const selected=lane.ratings.slice(depth*lane.slots,(depth+1)*lane.slots);
   filled+=selected.length;
   expected+=lane.slots;
   points+=selected.reduce((sum,rating)=>sum+rating,0);
  }
  return {filled,expected,points};
 }
 function rosterProfile(players){
  const groups=positions.map((_,family)=>family===0
   ?[{position:POS[0],slots:1,ratings:[]},{position:POS[2],slots:1,ratings:[]}]
   :[{slots:starterSlots[family],ratings:[]}]);
  let forwards=0,backs=0,points=0;
  for(const player of players){
   const position=player.pos;
   const family=FAMILIES[POS.indexOf(position)];
   if(family<4)forwards++;else backs++;
   points+=player.rating;
   const lane=groups[family]?.find(row=>row.position===undefined||row.position===position);
   if(lane)lane.ratings.push(player.rating);
  }
  const byPosition=groups.map(lanes=>{
   for(const lane of lanes)lane.ratings.sort((a,b)=>b-a);
   return {starters:rankLine(lanes,0),reserves:rankLine(lanes,1)};
  });
  // Niveau du XV : les meilleurs à chaque poste de départ (le club se juge sur lui, pas sur tout l'effectif).
  const xv=byPosition.reduce((total,{starters})=>({filled:total.filled+starters.filled,points:total.points+starters.points}),{filled:0,points:0});
  return {average:players.length?round(points/players.length):null,xv:xv.filled?round(xv.points/xv.filled):null,forwards,backs,byPosition};
 }
 const compareLine=(a,b)=>b.filled-a.filled||b.points-a.points;
 function leagueRank(line,peers){
  const rank=1+peers.filter(peer=>compareLine(peer,line)<0).length;
  const tied=peers.filter(peer=>compareLine(peer,line)===0).length>1;
  return {rank,tied,filled:line.filled,expected:line.expected};
 }
 function startingRoster({average,xv,forwards,backs,byPosition},division){
  const ordered=byPosition.map((group,index)=>{
   const peers=division.map(roster=>roster.byPosition[index]);
   return {name:positions[index],detail:{
    clubs:peers.length,
    starters:leagueRank(group.starters,peers.map(peer=>peer.starters)),
    reserves:leagueRank(group.reserves,peers.map(peer=>peer.reserves)),
   }};
  });
  ordered.sort((a,b)=>{
   const left=a.detail,right=b.detail;
   const missing=line=>line.expected-line.filled;
   return missing(left.starters)-missing(right.starters)
    || (2*left.starters.rank+left.reserves.rank)-(2*right.starters.rank+right.reserves.rank)
    || left.starters.rank-right.starters.rank;
  });
  const strongest=ordered[0],weakest=ordered.at(-1);
  return {
   average,xv,forwards,backs,
   strengths:strongest?.name??'',strengthDetail:strongest?.detail??null,
   needs:weakest?.name??'',weaknessDetail:weakest?.detail??null,
  };
 }
 // Le code GB du registre couvre l'Angleterre et les clubs britanniques de l'URC.
 const urcBritishCountries={ireland:'GB-NIR','scotland-italy':'GB-SCT',wales:'GB-WLS'};
 function clubCountry(club){
  if(club.country!=='GB')return club.country;
  return club.leagueId==='urc'?urcBritishCountries[club.shield]:'GB-ENG';
 }
 // Place que le président demandera à l'arrivée : même calcul que rankTarget (club-strategy.cjs), montrée au choix du
 // club avec les mots de la carrière. Lecture seule (tests/debut-coherent.cjs vérifie l'égalité avec la carrière).
 function attente(R,club,forces){
  const membres=R.clubs.filter(c=>c.leagueId===club.leagueId).map(c=>c.id),n=membres.length;
  const top=/Top (\d+)/.exec(String(club.goal||''));
  let cible=top?+top[1]:null;
  if(cible===null){const rang=membres.sort((x,y)=>forces.get(y)-forces.get(x)||x-y).indexOf(club.id)+1;cible=rang<=Math.ceil(n/3)?rang-1:rang;}
  const sure={elite:12,accession:14,nationale:13}[club.leagueId]??n-2;
  return Math.max(1,Math.min(cible,Math.min(sure,n-1)));
 }
 function catalogue(R){
  if(!catalogues.has(R)){
   const effectifs=R.clubs.map(({id})=>W.previewRoster(R.id,id)),rosters=effectifs.map(rosterProfile),divisions=new Map();
   // Moyenne des 23 meilleurs : la force que lit l'objectif du président à la création (club-strategy.cjs, rankTarget).
   const forces=new Map(R.clubs.map(({id},i)=>{const r=effectifs[i].map(p=>p.rating).sort((x,y)=>y-x).slice(0,23);return [id,r.length?r.reduce((x,y)=>x+y,0)/r.length:0];}));
   const leagues=R.leagues.filter(league=>league.id!=='guest');
   const nationalCountries=new Map();
   for(const {id} of leagues){
    if(id==='urc'||id==='srp')continue;
    const countries=new Set(R.clubs.filter(club=>club.leagueId===id).map(clubCountry));
    if(countries.size===1)nationalCountries.set(id,countries.values().next().value);
   }
   R.clubs.forEach((club,index)=>{
    if(!divisions.has(club.leagueId))divisions.set(club.leagueId,[]);
    divisions.get(club.leagueId).push(rosters[index]);
   });
   catalogues.set(R,R.clubs.map(({players,...c},index)=>{
    const history=clubHistory[c.id];
    const country=clubCountry(c);
    const defaultDetailedLeagues=leagues.filter(({id})=>id===c.leagueId||country&&nationalCountries.get(id)===country).map(({id})=>id);
    return {
     ...c,division:c.leagueId,playable:c.leagueId!=='guest',...(c.leagueId!=='guest'?{attente:attente(R,c,forces)}:{}),startingRoster:startingRoster(rosters[index],divisions.get(c.leagueId)),
     defaultDetailedLeagues,
     ...(history?{history:{founded:history.founded,bio:history.bio,results:history.results}}:{}),
    };
   }));
  }
  return catalogues.get(R);
 }
 // Effectifs de départ : clubs complétés à 40 là où le plancher s'applique (en carrière Monde, ni le club joué ni,
 // avec CD_PLANCHER_CLUBS_GERES=0, les clubs gérés : professional-depth.cjs).
 const startingCount=R=>R.clubs.reduce((count,club)=>count+(typeof S!=='undefined'&&S&&!nativeProfessionalDepth.applies(S,club.id)?club.players.length:Math.max(nativeProfessionalDepth.minimum,club.players.length)),0);
 const database=R=>({id:R.id,version:R.version,snapshot:R.snapshot,playerCount:R.playerCount,startingPlayerCount:startingCount(R),clubCount:R.clubCount});
 // Zones de classement (world-standings-zones.json, injecté par world-vm.cjs) : qualifiés, barrages, relégation.
 // Rang dans la poule pour les coupes. Les zones de la compétition restent publiées avant la 1re journée (elles
 // décrivent l'enjeu) ; projection seulement, rien n'entre dans la sauvegarde.
 const zoneData=()=>typeof CDWorldStandingsZones==='undefined'?null:CDWorldStandingsZones;
 function withZones(league){
  const data=zoneData(),table=data?.competitions[league.id]||null;
  league.zones=table?table.zones.map(z=>({from:z.from,to:z.to,kind:z.kind,label:z.label,symbol:data.symbols[z.kind]})):[];
  league.zoneNote=table?.note??null;league.zoneShortNote=table?.shortNote??null;league.zoneScope=table?.scope??null;
  for(const row of league.rows){
   const rank=Number(row.rank),zone=Number.isInteger(rank)&&rank>0?league.zones.find(z=>rank>=z.from&&rank<=z.to):null;
   row.zone=zone?{kind:zone.kind,label:zone.label,symbol:zone.symbol}:null;
  }
  return league;
 }
 // Certitudes de classement (14/12/2026) : « Qualifié », « Maintenu », « Non qualifié », « Relégué » quand c'est
 // mathématiquement acquis (classement-certitudes.cjs), rien sinon. Projection seulement : aucun état, rien dans la
 // sauvegarde. Compétitions couvertes : championnats à zones publiées (Top 14, Pro D2, PREM, URC, Nationale, Champ) et
 // poules d'Europe (« Qualifié » aux trois premières places de la poule, seule certitude : les rangs 4 à 6 dépendent des
 // autres poules). Les autres (Super Rugby, Japon) ne sont pas vérifiées : aucune ligne n'est annotée.
 const CERT_CHAMPIONNATS=['elite','accession','prem','urc','nationale','champ'],CERT_POULES=['champions','challenge'];
 let certJoues=null;
 function withCertitudes(league){
  for(const row of league.rows)row.certitude=null;
  if(typeof CDClassementCertitudes==='undefined')return league;
  const poule=CERT_POULES.includes(league.id);
  if(!poule&&!CERT_CHAMPIONNATS.includes(league.id))return league;
  try{
   if(!certJoues)certJoues={ids:new Set(S.history.filter(r=>r.season===S.season).map(r=>r.fixtureId))};
   const phase=poule?'pool':'league',ouverts=S.worldMode.fixtures.filter(f=>f.competitionId===league.id&&f.phase===phase&&!certJoues.ids.has(f.id));
   const groupes=poule?league.pools.map(p=>p.rows):[league.rows];
   for(const rows of groupes){
    if(!rows.length||rows.some(r=>!Number.isInteger(r.rank)||r.rank<1))continue;
    const membres=new Set(rows.map(r=>r.id)),restants=ouverts.filter(f=>membres.has(f.homeId)&&membres.has(f.awayId)).map(f=>({homeId:f.homeId,awayId:f.awayId}));
    const zones=poule?[{id:'phase-finale',nature:'qualification',entree:3,sortie:rows.length,principale:true}]:CDClassementCertitudes.zonesDepuisCarte(zoneData()?.competitions[league.id]?.zones||[],rows.length);
    const mots=CDClassementCertitudes.pourClassement({lignes:rows.map(r=>({clubId:r.id,points:r.points,rang:r.rank,egaliteOuverte:!!r.unresolvedTie})),restants,zones});
    for(const r of rows)r.certitude=mots.get(r.id)??null;
   }
  }catch{for(const row of league.rows)row.certitude=null;}
  return league;
 }
 return function project(){
  certJoues=null;
  const m=base(),old=CDWorldEditions.forMode('world').registry,pacific=CDWorldEditions.forMode('world-pacific')?.registry,japan=CDWorldEditions.forMode('world-japan')?.registry,nationale=CDWorldEditions.forMode('world-nationale')?.registry,champ=CDWorldEditions.forMode('world-champ')?.registry;
  m.meta.legacyCatalogue=m.meta.catalogue;m.meta.legacyDatabase={...m.meta.database,startingPlayerCount:startingCount(CDCommonRosters)};m.meta.worldDatabase=database(old);
  m.meta.worldCatalogue=catalogue(old);m.meta.availableModes=['fiction','france','common','world'];
  if(pacific){m.meta.pacificCatalogue=catalogue(pacific);m.meta.pacificDatabase=database(pacific);m.meta.availableModes.push('world-pacific');}
  if(japan){m.meta.japanCatalogue=catalogue(japan);m.meta.japanDatabase=database(japan);m.meta.availableModes.push('world-japan');}
  if(nationale){m.meta.nationaleCatalogue=catalogue(nationale);m.meta.nationaleDatabase=database(nationale);m.meta.availableModes.push('world-nationale');}
  if(champ){m.meta.champCatalogue=catalogue(champ);m.meta.champDatabase=database(champ);m.meta.availableModes.push('world-champ');}
  if(!W.active(S))return m;
  const edition=W.edition(S),R=edition.registry,years=[2026+S.season-1,2027+S.season-1];
  const tables=Object.fromEntries([...edition.leagueIds,'guest'].map(id=>[id,W.rankedDuJour(S,id)])),summaries=new Map();
  const clubSummary=id=>{if(!summaries.has(id)){const c=S.clubs[id],{players,...source}=R.clubs[id],table=tables[W.leagueId(S,id)];summaries.set(id,{id,name:c.name,abbr:c.abbr,color:c.color,stadium:c.stadium,cash:c.cash,goal:c.goal,points:table.find(x=>x.id===id)?.points??c.points,rank:table.findIndex(x=>x.id===id)+1,standingsOpen:table.some(x=>x.played>0),presentation:(p=>typeof nativeClubCree!=='undefined'?nativeClubCree.fiche(S.clubCree,p):p)(c.name===source.name?source:{...source,name:c.name,abbr:c.abbr})});}return summaries.get(id);};
  const names={'jlo-d1-d2':'Barrage Japon D1 / D2','access-nationale':'Barrage Accession / Fédérale'},phaseLabels={'third-place':'Petite finale',promotion:'Barrage'},champPhases={quarter:'Quarts de finale',semi:'Demi-finales',final:'Finale'};
  const dateProof=f=>scheduleProof(f,R);
  const tableRow=r=>({...clubSummary(r.id),played:r.played,won:r.won,drawn:r.drawn,lost:r.lost,pf:r.pf,pa:r.pa,bonus:r.bonus,points:r.points,form:r.form,unresolvedTie:!!(r.unresolvedTie||r.sportingTie)});
  m.meta={...m.meta,mode:'world',engine:'native-rugby',catalogue:catalogue(R),database:{...database(R),active:true},week:S.round,leagueId:W.leagueId(S),seasonStartYear:SEASON_START_YEAR,seasonLabel:(typeof libelleSaison==='function'?libelleSaison:String)(S.season),competitionRules:edition.version===1?'Saison '+(typeof libelleSaison==='function'?libelleSaison:String)(S.season):'Saison '+(typeof libelleSaison==='function'?libelleSaison:String)(S.season)+' · Pacifique '+years[1],rulesProfile:edition.rules,roundLabel:W.label(S),date:W.userFixture(S)?.date||null};
  // Carrière créée avant un renommage du registre (club 17, 07/12/2026) : elle garde son ancien nom ; un pack actif
  // le remplace aussi dans les textes (media-packs.cjs). Absent des carrières aux noms du registre.
  const careerNames={};for(let i=0;i<S.clubs.length&&i<R.clubs.length;i++)if(S.clubs[i]?.name!==R.clubs[i].name)careerNames[i]=S.clubs[i].name;
  if(Object.keys(careerNames).length){m.meta.careerClubNames=careerNames;m.meta.catalogue=m.meta.catalogue.map(c=>Object.hasOwn(careerNames,c.id)?{...c,name:careerNames[c.id],abbr:S.clubs[c.id].abbr}:c);}
  m.meta.calendarToday=W.calendarToday(S);
  const confirmedResult=S.worldMode.resultConfirmed?S.live:null;
  const cadence=W.dailyStatus(S);
  if(cadence)m.meta.calendarCadence=cadence;
  const feuille=cadence?cadence.feuille:W.feuilleStatus(S);
  if(feuille)m.meta.feuille={...feuille};
  // Avant-saison (avant-saison.cjs) : la carrière commence le 13 juillet 2026, avant la semaine 0.
  if(typeof CDPreseason!=='undefined'&&CDPreseason.pending(S)){CDPreseason.decorate(S,m);m.meta.roundLabel='Avant-saison';}
  if(confirmedResult)m.live=null;
  m.club=clubSummary(S.club);m.league=tables[W.leagueId(S)].map(tableRow);
  if(edition.version>=2)m.meta.edition=edition.mode;
  // Montées et descentes Élite / Accession déjà décidées (saison finie, pas encore passée) : lues par les archives.
  m.mouvementMonde=S.worldMode.movement?{promoted:S.worldMode.movement.promoted.slice(),relegated:S.worldMode.movement.relegated.slice()}:null;
  if(edition.version>=3){m.meta.competitionRules+=' · Japon D1/D2 '+years.join('-');m.japanPromotion=copy(S.worldMode.japan);CDWorldJapanQuota.project(S,m);}
  // En D2 japonaise, le deuxième de la saison régulière est qualifié pour le barrage d'accession.
  m.leagues=edition.leagueIds.map(id=>{const l=S.worldMode.leagues[id];return{id,name:R.leagues.find(x=>x.id===id).name,phase:l.phase,champion:l.champion===null?null:clubSummary(l.champion),finalist:id==='jlo-d2'||l.finalist===null?null:clubSummary(l.finalist),rows:tables[id].map(tableRow)};});
  for(const [id,cup] of Object.entries(S.worldMode.europe)){
   const pools=W.cupTablesDuJour(S,id).map((rows,i)=>{
    const standingsOpen=rows.some(r=>r.played>0);
    return {id:i,label:'Poule '+(i+1),rows:rows.map(r=>({...tableRow({...r,id:r.clubId,form:r.form.map(x=>({W:'V',L:'D',D:'N'})[x])}),rank:r.rank,poolId:i,standingsOpen}))};
   });
   m.leagues.push({id,name:id==='champions'?'Coupe continentale Élite':'Coupe continentale Accession',phase:cup.phase,champion:cup.champion===null?null:clubSummary(cup.champion),finalist:cup.finalist===null?null:clubSummary(cup.finalist),pools,rows:pools.flatMap(p=>p.rows),seeds:cup.seeds||[],transfers:cup.transfers||[]});
  }
  const openingFixtures=new Map();
  for(const f of S.worldMode.fixtures){
   const previous=openingFixtures.get(f.competitionId);
   if(typeof f.date!=='string'||!f.date||(previous&&f.date>previous.date))continue;
   const {kickoffLocal}=dateProof(f);
   if(!previous||f.date<previous.date||kickoffLocal<previous.kickoffLocal)openingFixtures.set(f.competitionId,{date:f.date,kickoffLocal});
  }
  for(const league of m.leagues){
   const first=openingFixtures.get(league.id);
   league.openingDate=first?.date??null;
   league.openingKickoffLocal=first?.kickoffLocal??null;
   withZones(league);withCertitudes(league);
   league.bracket=CDWorldPhases.tableau(W.phaseSpec(S,league.id),S.club);
   // Clubs du tableau absents de ce classement (barrages entre divisions, reversés de coupe).
   const cites=[...league.bracket.stages.flatMap(t=>t.matches.flatMap(x=>x.sides)),...league.bracket.ties.flatMap(t=>[t.home,t.away])];
   league.bracket.clubs=[...new Set(cites.map(x=>x.clubId).filter(id=>id!==null&&!league.rows.some(r=>r.id===id)))].map(clubSummary);
  }
  // Résultats du week-end déjà comptés au classement, pas encore dans l'historique (clôture du lundi).
  const duJour=W.resultatsDuJour(S);if(duJour.length)m.resultatsDuJour=duJour;
  const venue=f=>fixtureVenue(f,S.season,S.clubs);
  m.calendar=S.worldMode.fixtures.filter(f=>f.homeId===S.club||f.awayId===S.club).map(f=>{const r=confirmedResult?.worldContext.id===f.id?confirmedResult:S.history.find(r=>r.fixtureId===f.id);return{id:f.id,label:(R.leagues.find(l=>l.id===f.competitionId)?.name||names[f.competitionId]||f.competitionId)+' · '+(f.phase==='league'||f.phase==='pool'?'J'+(f.round+1):f.phase==='promotion'?'Manche '+f.leg:phaseLabels[f.phase]||(f.competitionId==='champ'?champPhases[f.phase]:null)||f.phase),week:f.week,date:f.date,home:clubSummary(f.homeId),away:clubSummary(f.awayId),score:r?.score||null,played:!!r,phase:f.phase,leagueId:f.competitionId,competitionId:f.competitionId,neutral:f.neutral,competitionRound:f.round,...(typeof isDerby==='function'&&isDerby(S,f.homeId,f.awayId)?{derby:true}:{}),venue:venue(f),winner:r?.winner??null,...dateProof(f)};}).sort((a,b)=>a.date.localeCompare(b.date)||a.id.localeCompare(b.id));
  // Amicaux du club (reprise.cjs) : section à part, absente tant qu'aucun n'est figé.
  const amicaux=typeof CDReprise!=='undefined'?CDReprise.amicauxVus(S):[];
  // Météo annoncée (world-career.cjs fixerMeteo, dès la veille) : celle de l'amical pas encore disputé.
  const meteoAmical=a=>{const k=S.worldMode.meteo;if(a.score||k?.fixtureId!=='amical-'+a.date)return {};const x=base({meteoAffiche:{meteo:k,pair:a.dom?[S.club,a.adv]:[a.adv,S.club]}});return x?{meteo:x}:{};};
  if(amicaux.length)m.amicaux=amicaux.map(a=>{const dom=a.dom?S.club:a.adv,ext=a.dom?a.adv:S.club;return {...meteoAmical(a),id:'amical:'+a.date,competitionId:'amical',phase:'amical',label:'Amical '+a.numero+'/'+a.total,numero:a.numero,total:a.total,date:a.date,kickoffLocal:'18:00',home:clubSummary(dom),away:clubSummary(ext),neutral:false,venue:S.clubs[dom]?.stadium??null,score:a.score?(a.dom?a.score:[a.score[1],a.score[0]]):null,played:!!a.score};});
  // Prochain match de chaque club des tableaux publiés (mini-carte club au survol d'un écusson) : la première rencontre non
  // jouée du calendrier mondial, toutes compétitions confondues ; {opponent, home, neutral, date, week} par id de club.
  {const joues=new Set(S.history.map(r=>r.fixtureId));if(confirmedResult?.worldContext)joues.add(confirmedResult.worldContext.id);
   const suivis=new Set(m.leagues.flatMap(l=>(l.rows||[]).map(r=>r.id)));suivis.add(S.club);
   const resume=id=>{try{return clubSummary(id);}catch(e){const c=S.clubs[id];return c?{id,name:c.name,abbr:c.abbr,color:c.color}:{id};}};
   const prochains={};
   for(const f of S.worldMode.fixtures.filter(f=>!joues.has(f.id)&&typeof f.date==='string').sort((a,b)=>a.date.localeCompare(b.date)||String(a.id).localeCompare(String(b.id))))
    for(const [id,autre,dom] of [[f.homeId,f.awayId,true],[f.awayId,f.homeId,false]])
     if(suivis.has(id)&&!(id in prochains))prochains[id]={opponent:resume(autre),home:dom&&!f.neutral,neutral:!!f.neutral,date:f.date,week:f.week};
   m.clubNext=prochains;
   // Page « Dans le monde » (idée FM27 n° 30, choix de Léo du 23/11/2026) : transferts entre clubs adverses
   // (calendrier-mutations.cjs, S.mondeTransferts), cadres adverses blessés (3 semaines et plus, parmi les 15 meilleurs de
   // leur club) et journalistes des médias du jeu par compétition (banque de presse : région du championnat, presse
   // européenne pour les coupes). Apparence jointe pour les portraits.
   const apparence=p=>{const o={};for(const k of ['sourcePlayerId','appearanceId','appearanceAge','appearanceBankVersion','appearanceBuild'])if(p[k]!==undefined)o[k]=p[k];return o;};
   const blessures=[];
   for(const c of S.clubs){
    if(c.id===S.club||!suivis.has(c.id))continue;
    for(const p of c.players.slice().sort((a,b)=>(Number(b.rating)||0)-(Number(a.rating)||0)).slice(0,15))
     if((p.injury|0)>=3)blessures.push({id:p.id,name:p.name,pos:p.pos,age:p.age,rating:Math.round(Number(p.rating)||0),clubId:c.id,weeks:p.injury|0,...apparence(p)});
   }
   blessures.sort((a,b)=>b.rating-a.rating||String(a.id).localeCompare(String(b.id)));
   const Q=typeof CDPressQuestionBank!=='undefined'?CDPressQuestionBank:null,presse={};
   if(Q)for(const l of m.leagues){
    const premier=(l.rows||[])[0]?.id,liste=['champions','challenge'].includes(l.id)?Q.journalists.filter(j=>j.region==='eu'):premier==null?[]:Q.journalistsFor(Q.regionFor(S,premier));
    presse[l.id]=liste.map(j=>({id:j.id,name:j.name,outlet:j.outlet,style:j.style}));
   }
   m.monde={transferts:(Array.isArray(S.mondeTransferts)?S.mondeTransferts:[]).slice(0,30).map(x=>({...x})),blessures:blessures.slice(0,10),presse};}
  // Derby : rivalité (tension >= seuil du moteur) entre les deux clubs de la rencontre ; champ absent sinon (jamais pour un match ordinaire).
  const derbyOf=f=>{if(typeof derbyTension!=='function'||typeof DERBYS==='undefined')return {};const t=derbyTension(S,f.homeId,f.awayId);return t>=DERBYS.seuil?{derby:{tension:t}}:{};};
  const f=confirmedResult?null:W.matchFixture(S);m.next=f?{pair:[f.homeId,f.awayId],home:clubSummary(f.homeId),away:clubSummary(f.awayId),label:W.label(S),round:f.round,week:S.round,date:f.date,neutral:f.neutral,phase:f.phase,leagueId:f.competitionId,competitionId:f.competitionId,venue:venue(f),...derbyOf(f),...dateProof(f),...(m.next?.meteo&&m.next.meteo.date===f.date?{meteo:m.next.meteo}:{}),...(()=>{const c=!f.neutral&&typeof CDWorldStadiumCapacities!=='undefined'?CDWorldStadiumCapacities[S.clubs[f.homeId]?.id??f.homeId]:undefined;return Number.isInteger(c)?{capacity:c}:{};})()}:null;
  // Prochaine rencontre du club, avant-saison comprise : la même pour le Bureau, la Tactique, l'Entraînement et les Compétitions.
  m.figures={...m.figures,nextFixtureId:(m.calendar.find(x=>!x.played)||{}).id??null};
  if(S.national?.role?.club!==false){
   m.selection.frontRowRotation=rotationPremiereLigne({today:m.meta.calendarToday,clubId:S.club,calendar:m.calendar,
    squad:m.squad,selection:m.selection,roster:S.clubs[S.club].players,tour:CDReprise.absentees(S),
    releaseOn:(id,date)=>W.clubReleaseOn(S,id,date),assignFront:nativePositionAptitudes.assignFront,currentFixtureId:f?.id??null});
  }
  const vacantNumber=CDNationaleReducedBench?.vacancy(S);
  if(vacantNumber)m.selection.reducedBench={size:22,vacantNumber};
  if(m.live&&S.live?.nationaleReducedBench)m.live.nominationSize=22;
  // Jours avant la prochaine rencontre (dates du calendrier, comme « Dans N j » de la barre du haut) : l'indice de semaine du moteur, lui, ne suit pas les jours de présaison ; `weeksUntil` reste le nombre de semaines à faire avancer.
  const joursJusqua=date=>{const j=Math.round((Date.parse(String(date).slice(0,10)+'T12:00:00Z')-Date.parse(String(m.meta.calendarToday||'').slice(0,10)+'T12:00:00Z'))/86400000);return Number.isFinite(j)&&j>=0?j:null;};
  if(edition.version>=2&&m.meta.leagueId==='srp'&&!m.next&&!confirmedResult){const upcoming=m.calendar.find(x=>!x.played&&x.week>S.round);if(upcoming)m.meta.pacificPreparation={nextWeek:upcoming.week,nextDate:upcoming.date,weeksUntil:upcoming.week-S.round,daysUntil:joursJusqua(upcoming.date)};}
  if(edition.version>=3&&['jlo-d1','jlo-d2'].includes(m.meta.leagueId)&&!m.next&&!confirmedResult){const upcoming=m.calendar.find(x=>!x.played&&x.week>S.round);if(upcoming)m.meta.japanPreparation={nextWeek:upcoming.week,nextDate:upcoming.date,weeksUntil:upcoming.week-S.round,daysUntil:joursJusqua(upcoming.date)};}
  if(edition.version>=4){m.meta.competitionRules+=' · Division fédérale';m.nationalePromotion=copy(S.worldMode.nationale);const cards=f?CDWorldNationaleCards.project(S,{...f,season:years[0]},[...S.lineup,...S.reserves]):null;if(cards)m.selection.nationaleQualification=cards;}
  if(edition.version===5){
   m.meta.competitionRules+=' · Accession anglaise';m.champBoundary=copy(S.worldMode.champ);
   if(m.meta.leagueId==='champ'&&!m.next&&!confirmedResult){const upcoming=m.calendar.find(x=>!x.played&&x.week>S.round);if(upcoming)m.meta.champPreparation={nextWeek:upcoming.week,nextDate:upcoming.date,weeksUntil:upcoming.week-S.round,daysUntil:joursJusqua(upcoming.date)};}
  }
  m.archives={limit:15,seasons:S.worldMode.yearbook.map(y=>({...copy(y),champions:Object.entries(y.champions).map(([leagueId,clubId])=>({leagueId,clubId}))}))};m.finance.notice='La saison couvre '+W.sizing(S).rounds+' semaines de gestion.';
  if(S.worldMode.annualResults)m.archives.annualResults=copy(S.worldMode.annualResults);
  // Récap de la saison passée (season-recap.cjs) : à l'arrêt de fin de saison seulement, calculé depuis S sans rien y écrire.
  m.seasonRecap=S.phase==='ended'&&!S.live&&typeof nativeSeasonRecap!=='undefined'?nativeSeasonRecap.project(m,id=>{let c;try{c=clubSummary(id);}catch(e){const x=S.clubs[id]||{};c={id,name:x.name,abbr:x.abbr,color:x.color,presentation:null};}return {id:c.id,name:c.name,abbr:c.abbr,color:c.color,presentation:c.presentation};}):null;
  if(m.live)m.live.teams=m.live.pair.map(clubSummary);
  // Le bilan du retour précède la validation du résultat. Appliquer le départage officiel aux deux manches.
  const liveFixture=S.live?.worldContext;
  if(m.live?.finished&&liveFixture?.competitionId===CDWorldJapan.promotionId&&liveFixture.leg===2){
   const promotion=S.worldMode.japan,{pair,score,tries,stats}=S.live;
   const pairing=promotion?.pairs.find(({upperId,lowerId})=>pair.includes(upperId)&&pair.includes(lowerId));
   if(pairing){
    const returnLeg={fixtureId:liveFixture.id,pair,score,tries,conversions:stats.map(s=>s.conversions)};
    m.live.promotionWinner=CDWorldJapan.promotionDecision(pairing,[...promotion.legs,returnLeg])?.winner??null;
   }
  }
  return m;
 };
};
module.exports.schedule=worldSchedule;
