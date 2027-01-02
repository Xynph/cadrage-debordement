'use strict';
// Prototype bridge: local private stdio only. Never load browser UI, the source
// identity catalogue, the test harness, a network server, or protocol-supplied code.
const fs=require('node:fs'),path=require('node:path'),vm=require('node:vm'),readline=require('node:readline'),{randomUUID,createHash}=require('node:crypto');
const projection=require('./model.cjs'),gestion=require('./gestion.cjs'),common=require('./common-rosters.cjs'),mediaPacks=require('./media-packs.cjs'),pressIdentities=require('./press-identities.cjs'),staff=require('./staff.cjs'),decisions=require('./decisions.cjs'),seasonRecap=require('./season-recap.cjs'),recitSaison=require('./recit-saison.cjs'),succesCarriere=require('./succes-carriere.cjs'),systems=require('./native-systems.cjs');
const playerAttributes=require('./player-attributes.cjs');
const managerPlanning=require('./manager-planning.cjs');
// Réactivité (lot 19) : sections lourdes reprises d'une réponse à l'autre, versions des sections de la carrière.
const projectionSections=require('./projection-sections.cjs'),stateVersions=require('./state-versions.cjs'),modelDelta=require('./model-delta.cjs');
const playerKnowledge=require('./player-knowledge.cjs'),knowledgeProjection=playerKnowledge.factory();
const positionAptitudes=require('./position-aptitudes.cjs');
const careerVariation=require('./career-variation.cjs');
const potentialEvolution=require('./potential-evolution.cjs'),potentialEvolutionValidation=potentialEvolution();
const inSeasonDevelopment=require('./in-season-development.cjs');
const clubTransfers=require('./club-transfers.cjs'),clubDirections=require('./club-directions.cjs'),boardNames=require('./staff-completion.cjs');
const profileSafetyFactory=require('./profile-safety.cjs');
const profilSecours=require('./profil-secours.cjs');
const saveCompression=require('./save-compression.cjs');
const makePlayerFacts=require('./player-facts.cjs');
const nomsNationalite=require('./noms-nationalite.cjs');
const berceaux=require('./berceaux.cjs'),berceauxTable=require('./berceaux.json');
const makePortraitLooks=require('./portrait-looks.cjs').createLooks;
const makeNational=require('./international-native.cjs');
const continuer=require('./continuer.cjs');const effectifJuillet=require('./effectif-juillet.cjs');
const horloge=require('./horloge.cjs');
const actionJournal=require('./action-journal.cjs');
const filetAntiBlocage=require('./filet-anti-blocage.cjs');
// Règles des dettes au journal : 0 avant la correction du principal, 1 avec sa première correction.
const REGLES_DETTES_JOURNAL=2;
// Règles du marché IA au journal (`vMarche`) : 0 (ligne sans marque, moteur de main) avant l'indemnité plafonnée
// avant l'arbitrage, le second acheteur examiné et les renouvellements publiés ensemble ; 1 depuis. Posées le temps de chaque ligne
// rejouée (nativeReglesMarcheJournal, lu par ai-roster-cycle.js, club-directions.cjs et club-budget.cjs).
const REGLES_MARCHE_JOURNAL=1;
// Demande d'une recrue au journal (`vRecrue`) : 0 (ligne sans marque, moteur de main) : liste « Entre clubs » à actuel × 1,05,
// agent sans plancher ; 1 depuis la demande unique (04/12/2026). Posée le temps de chaque ligne rejouée
// (nativeReglesRecrueJournal, lu par club-budget.cjs, affaires-transferts.cjs, interclub-market.cjs, recherche-ciblee.cjs et
// calendrier-mutations.cjs).
const REGLES_RECRUE_JOURNAL=1;
// Date écrite par une affaire, un accord ou un événement de transfert (`vDate`) : 0 (ligne sans marque, moteur de main) : jour du calendrier
// d'ouverture (17 août) même pendant l'avant-saison ; 1 : jour de l'avant-saison, celui de la barre (nativeReglesDateJournal, lu par vente-joueurs.cjs).
const REGLES_DATE_JOURNAL=1;
// Prêts de pros sortants au journal (`vPrets`, prets-pros.cjs) : commandes pret_pro_* acceptées seulement sous ce marqueur.
// Posé en jeu depuis l'onglet Effectif › Prêts (08/12/2026) ; option pretsPros:false : commandes refusées (essais).
const REGLES_PRETS_JOURNAL=1;
// Observer la région (`vRegion`, 08/12/2026) : 0 (ligne sans marque, moteur de main) : les trois premiers jeunes de la région, sans
// estimation ; 1 : jeunes sans estimation puis à affiner, estimation du staff, refus sans débit s'il n'y a plus rien à apprendre
// (nativeReglesRegionJournal, lu par academy.cjs).
const REGLES_REGION_JOURNAL=1;
// Salaire maximum proposable au journal (`vSalaireMax`) : 0 (ligne sans marque, moteur de main) : 100 000 € par semaine
// partout ; 1 : maximum selon le club dans les championnats sans plafond salarial (nativeReglesSalaireMaxJournal, lu par
// club-budget.cjs, salaireMaxProposable). Écrite sur les seules commandes qui proposent un salaire.
const REGLES_SALAIRE_MAX_JOURNAL=1;
const {factory:internationalCallups}=require('./international-callups.cjs');
const factsFile=path.join(__dirname,'player-real-facts.json');
const playerFactsCatalogue=fs.existsSync(factsFile)?JSON.parse(fs.readFileSync(factsFile,'utf8')):{};
const professionalDepth=require('./professional-depth.cjs');
const epcrPreparation=require('./epcr-preparation.cjs'),clubPreview=require('./club-preview.cjs'),statsCompetition=require('./stats-competition.cjs');
// Cérémonies de tirage au sort, lecture seule des poules déjà tirées (native/engine/tirages-projection.cjs).
const tiragesProjection=require('./tirages-projection.cjs');
const competitionEditor=require('./competition-editor.cjs');
const leagueDetail=require('./league-detail.cjs');
const defisDepart=require('./defis-depart.cjs');
const journalMarques=require('./journal-marques.cjs');
const identiteManager=require('./identite-manager.cjs');
const clubCree=require('./club-cree.cjs');
const {calendarContext}=require('./calendar-clock.cjs');
const franceCalendar=require('./france-calendar-cadence.cjs');
const confirmMatchResult=require('./match-result.cjs');
const matchDirect=require('./match-direct.cjs'),matchRecit=require('./match-recit.cjs');
const matchBonus=require('./match-bonus.cjs');
const calendarPlanning=require('./calendar-planning.cjs'),calendarMail=require('./calendar-mail.cjs');
const rotationPremiereLigne=require('./rotation-premiere-ligne.cjs');
const jsonCopy=require('./json-copy.cjs'),worldVm=require('./world-vm.cjs'),worldModel=require('./world-model.cjs'),publishedVenue=require('./world-venues.cjs'),worldRegistry=require('./world-registry.json');
const clubHistory=require('./club-history.json');
const clubPalmares=require('./club-palmares.cjs'),histoireClub=require('./histoire-club.cjs'),ceQuiAttend=require('./ce-qui-attend.cjs'),recordsClub=require('./records-club.cjs'),legendesClub=require('./legendes-club.cjs'),devenusClub=require('./devenus-club.cjs'),gabiRepliques=require('./gabi-repliques.cjs'),causeriesVariete=require('./causeries-variete.cjs'),motGabiVariete=require('./mot-gabi-variete.cjs'),friseSaison=require('./frise-saison.cjs'),enjeuMatch=require('./enjeu-match.cjs'),parcoursJoueur=require('./parcours-joueur.cjs');
const precedemment=require('./precedemment.cjs');
const ceSoir=require('./ce-soir.cjs');
const {createWorldEditions}=require('./world-editions.cjs');
const {extendWorldRegistry,extendJapanRegistry,extendNationaleRegistry,extendChampRegistry}=require('./world-pacific-registry.cjs');
const pacificSource=path.join(__dirname,'world-pacific-extension.json');
const pacificRegistry=extendWorldRegistry(worldRegistry,fs.existsSync(pacificSource)?JSON.parse(fs.readFileSync(pacificSource,'utf8')):null);
const japanSource=path.join(__dirname,'world-japan-extension.json');
const japanRegistry=extendJapanRegistry(pacificRegistry,fs.existsSync(japanSource)?JSON.parse(fs.readFileSync(japanSource,'utf8')):null);
const nationaleSource=path.join(__dirname,'world-nationale-extension.json');
const nationaleRegistry=extendNationaleRegistry(japanRegistry,fs.existsSync(nationaleSource)?JSON.parse(fs.readFileSync(nationaleSource,'utf8')):null);
const champSource=path.join(__dirname,'world-champ-extension.json');
const champRegistry=extendChampRegistry(nationaleRegistry,fs.existsSync(champSource)?JSON.parse(fs.readFileSync(champSource,'utf8')):null);
const worldEditions=createWorldEditions(worldRegistry,pacificRegistry,japanRegistry,nationaleRegistry,champRegistry);
const referenceClubs=(champRegistry??nationaleRegistry??japanRegistry??pacificRegistry??worldRegistry).clubs;
// Nation d'un club : découpage commun avec les noms inventés (noms-nationalite.cjs).
const clubCountry=nomsNationalite.nationDuClubRegistre;
const factClubs=Object.fromEntries(referenceClubs.map(club=>[club.id,clubCountry(club)]));
const factOrigins=Object.fromEntries(referenceClubs.flatMap(club=>club.players.map(player=>[player.id,factClubs[club.id]])));
// Éligibilité anglaise (EQP) des joueurs non documentés, club par club : native/engine/eqp_eligibilite.json.
const eqpEligibilite=JSON.parse(fs.readFileSync(path.join(__dirname,'eqp_eligibilite.json'),'utf8'));
const factHomes=Object.fromEntries(referenceClubs.flatMap(club=>club.players.map(player=>[player.id,club.id])));
const nationalFacts=makePlayerFacts(playerFactsCatalogue,factOrigins,factClubs,{regles:eqpEligibilite,homes:factHomes});
const portraitLooks=makePortraitLooks(nationalFacts);
const visagesClubs=require('./visages-clubs.cjs');
const visagesJeunes=require('./visages-jeunes.cjs');
const visagesPersonnes=require('./visages-personnes.cjs');
const MODULES=['season-label.js','storage.js','world-data.js','rugby.js','frontrow.js','restarts.js','matchflow.js','playbook.js','manager.js','manager-squad.js','tactical-plans.js','arbitrage.js','match-actions.js','match-pilotage.js','match2d.js','match-v61-advisor.js','match-cockpit.js','economy.js','development.js','finance-planning.js','board-planning.js','academy-planning.js','transfer-planning.js','career-history.js','career-integration.js','club-ai.js','reputation.js','coach-market.js','coach-opportunities.js','facilities.js','rugby-world.js','financial-recovery.js','world-career.js','ai-roster-cycle.js','v39.js','manager-mobility.js','saves.js','opposition.js','match-preparation.js','france-clubs.js','rugby-common-rosters.js','rugby-roster-foundation.js','lnr-v11-aging.js','france-competition.js','france-knockout.js','france-career.js','france-save-validation.js','match3d/scene-adapter.js','game.js'];
MODULES.splice(MODULES.indexOf('game.js'),0,...systems.files.filter(name=>!MODULES.includes(name)));
const SYSTEM_COMMANDS=new Set(systems.commands);
const repriseStarts=require('./reprise.cjs').STARTS;
const PRESEASON_OPENERS=new Set(['finish_round','begin_match','train','next_season','advance_pacific_preparation','advance_japan_preparation','advance_champ_preparation']);
const IMPORT_LIMIT_BYTES=8*1024*1024,WORLD_IMPORT_LIMIT_BYTES=16*1024*1024,REQUEST_LIMIT_BYTES=17*1024*1024,WORLD_REQUEST_LIMIT_BYTES=34*1024*1024,EXTENDED_IMPORT_LIMIT_BYTES=20*1024*1024,EXTENDED_REQUEST_LIMIT_BYTES=42*1024*1024,CHAMP_IMPORT_LIMIT_BYTES=24*1024*1024,CHAMP_REQUEST_LIMIT_BYTES=50*1024*1024;
// Mode unique « Monde » (décision de Léo, 13/11/2026) : le joueur ne crée et ne charge que des
// carrières du Monde complet. Les anciens modes (fiction 14 clubs, France 30 clubs « common »/« france »,
// compétition personnalisée, éditions partielles du Monde) restent accessibles en interne aux seuls
// tests non encore migrés, par le drapeau explicite legacyModes de createBridge ou CD_MODES_HERITES=1
// (déclaré en tête de chaque fichier de test concerné, et pour les recettes Godot).
const WORLD_ONLY_MODE='world-champ';
const LEGACY_CAREER_MESSAGE='Cette carrière a été créée dans un ancien mode de jeu, qui n’existe plus : seul le mode Monde est disponible.';
const LEGACY_PURGE_NOTICE='Les carrières des anciens modes de jeu ont été retirées : seul le mode Monde existe désormais.';
// Clés du profil qui portent une carrière (jamais les réglages, packs ou préférences du joueur).
// bdt-backup-development et bdt-backup-economy sont des copies complètes de la carrière : examinées une à une.
const CAREER_STATE_KEYS=['bdt-v1','bdt-backup-v1','bdt-before-import','bdt-recovery-invalid','bdt-backup-development','bdt-backup-economy'];
const CAREER_SIDE_KEYS=['bdt-matchday-pending','bdt-exported-at'];
const PRESS_PROGRESSION=new Set(['advance_day','begin_match','finish_round','next_season','advance_pacific_preparation','advance_japan_preparation','advance_champ_preparation']);
const COMMANDS=new Set([...SYSTEM_COMMANDS,'recap_contract','population_enable','academy_groups_preview','academy_groups_enable','competition_editor_preview','epcr_preview','club_sheet','succes_carriere','match_sheet','prets_sheet','prets_entrants_sheet','base_joueurs','effectif_juillet','set_collective_focus','set_opponent_level','set_delegation','set_development_focus','promote_academy','scout_mission','snapshot','new_career','train','auto_lineup','begin_match','tick','pause','delegate','advance_day','finish_round','advance_pacific_preparation','advance_japan_preparation','advance_champ_preparation','save','import','export','shutdown','set_lineup','set_tactics','set_penalty_policy','set_consignes','appliquer_staff','set_role_direct','cri','set_player_load','set_intensite_auto','appliquer_avis_kine','recruit','extend_contract','next_season','substitute','promote_cover','sale_list','sale_answer','precontract_offer','recover_profile','pack_inspect','pack_install','pack_select','advance_until_event']);
COMMANDS.add('observe_player');
// Rallonge demandée au conseil (budget-transferts.cjs) : contrôleur dans gestion.cjs.
COMMANDS.add('transfer_budget_extension');
COMMANDS.add('salary_budget_shift');
COMMANDS.add('salary_budget_extension');
COMMANDS.add('league_benchmark');
COMMANDS.add('club_preview');
COMMANDS.add('competition_stats');
COMMANDS.add('start_challenges');
COMMANDS.add('restore_checkpoint');
COMMANDS.add('remove_checkpoint');
COMMANDS.add('measure_checkpoint');
COMMANDS.add('calendar_template');
COMMANDS.add('calendar_mail_decide');
// Remplacer une seule séance d'un jour (Entraînement › Mois, fiche de séance ; calendar-planning.cjs swapSession).
COMMANDS.add('calendar_session');
// Calendrier à deux lignes AVANTS / TROIS-QUARTS : poser, retirer, déplacer une séance, suivre l'adjoint.
['calendar_session_add','calendar_session_remove','calendar_session_move','calendar_follow_assistant','calendar_week_copy'].forEach(command=>COMMANDS.add(command));
const CALENDAR_CAMPS={calendar_session_add:'addSession',calendar_session_remove:'removeSession',calendar_session_move:'moveSession',calendar_follow_assistant:'followAssistant',calendar_week_copy:'copyWeek'};
// national_set_sheet, national_set_feuille_mode : feuille de match de la sélection et son réglage propre (international-native.cjs, 04/12/2026).
// national_set_groupe : remplacer un convoqué (22/12/2026).
// national_apply : candidature à un poste de sélectionneur (international-native.cjs, 07/12/2026).
const NATIONAL_COMMANDS=['national_take_job','national_leave_job','national_apply','national_play_match','national_set_sheet','national_set_feuille_mode','national_set_groupe'];
// Décisions courantes de la feuille de sélection (comme set_lineup) : réponse d'abord, écriture différée.
const NATIONAL_SHEET_COMMANDS=new Set(['national_set_sheet','national_set_feuille_mode','national_set_groupe']);
NATIONAL_COMMANDS.forEach(command=>COMMANDS.add(command));
COMMANDS.add('national_edition');
// XV d'une sélection (fiche nationale) : lecture seule.
COMMANDS.add('national_xv');
// Groupe de la sélection dirigée et joueurs appelables : lecture seule.
COMMANDS.add('national_groupe');
// Champs de la ligne du joueur utiles au seul calcul du Niveau : retirés après la frontière de connaissance.
const NATIONAL_XV_KEYS=['id','name','pos','fam','age','rating','renfort','clubId','niveauCalcule','knowledge','portrait','portraitIndex','portraitPath','identity','appearanceId','appearanceBuild','appearanceBankVersion','playerFacts'];
// Retour en club (14/12/2026) : le sélectionneur seul postule aux clubs par les candidatures de mobilité (manager-career.cjs) ;
// le suivi de joueurs du recrutement (manager_recruitment_watch) reste réservé au manager d'un club.
const NATIONAL_ONLY_COMMANDS=new Set(['new_career','import','save','advance_day','next_season',...NATIONAL_COMMANDS,'manager_career_activate','manager_career_apply','manager_career_accept','manager_career_decline','manager_career_cancel']);
// Avant-saison d'un sélectionneur seul : l'avance par semaine ou jusqu'à l'ouverture lui est aussi permise.
const NATIONAL_ONLY_PRESEASON='preseason_advance';
const FULL_VALIDATION=new Set(['new_career','import','finish_round','next_season']);
const BLOCKED_AFTER_RESULT=new Set(['begin_match','tick','pause','delegate','train','auto_lineup','substitute','next_season','match_incident_choice']);
function applicationRoot(engineDirectory=__dirname){
 // The only supported layouts are repo/native/engine and bundle/engine/core.
 const isDevelopment=path.basename(path.dirname(engineDirectory))==='native'&&!fs.existsSync(path.join(engineDirectory,'core'));
 return path.resolve(engineDirectory,isDevelopment?'../..':'..');
}
function physicalLocation(location){
 const suffix=[];let existing=path.resolve(location);
 while(!fs.existsSync(existing)){
  const parent=path.dirname(existing);if(parent===existing)throw Error('Racine de stockage introuvable.');
  suffix.unshift(path.basename(existing));existing=parent;
 }
 return path.resolve(fs.realpathSync.native(existing),...suffix);
}
function inside(root,target){const relative=path.relative(root,target);return relative===''||relative!=='..'&&!relative.startsWith('..'+path.sep)&&!path.isAbsolute(relative);}
// Valeur posée dans `meta` après la projection : avec une carrière ouverte, le modèle porte déjà des textes joints,
// seule source de l'encodeur différentiel de Godot. Sans ce raccord, la valeur n'arrive jamais à l'écran.
function joindreMeta(model,key){
 const meta=model[modelDelta.TEXTS]?.items.get('meta');
 if(!meta)return;
 if(!meta.texts.has(key))meta.keys.push(key);
 meta.texts.set(key,JSON.stringify(model.meta[key]));
}
function createBridge(options={}){
 if(typeof options.dataDir!=='string'||!path.isAbsolute(options.dataDir))throw Error('Dossier de données absolu requis.');
 if(options.matchHighlights!==undefined&&options.matchHighlights!==null&&!matchDirect.NIVEAUX.includes(options.matchHighlights))throw Error('Niveau de temps forts inconnu.');
 if(options.legacyModes!==undefined&&typeof options.legacyModes!=='boolean')throw Error('Drapeau des anciens modes invalide.');
 if(options.deferredCommits!==undefined&&typeof options.deferredCommits!=='boolean')throw Error('Drapeau d’écriture différée invalide.');
 if(options.journal!==undefined&&typeof options.journal!=='boolean')throw Error('Drapeau du journal d’actions invalide.');
 if(options.savePolicy!==undefined&&!actionJournal.POLICIES.includes(options.savePolicy))throw Error('Fréquence de sauvegarde inconnue.');
 const legacyModes=options.legacyModes??process.env.CD_MODES_HERITES==='1';
 const dataDir=path.resolve(options.dataDir,path.basename(options.dataDir)==='PrototypeGodot'?'':'PrototypeGodot');
 const appRoot=physicalLocation(applicationRoot());
 if(inside(appRoot,physicalLocation(dataDir)))throw Error('Le profil PrototypeGodot doit être hors du dossier de l’application.');
 fs.mkdirSync(dataDir,{recursive:true});
 if(inside(appRoot,fs.realpathSync.native(dataDir)))throw Error('Le profil PrototypeGodot doit être hors du dossier de l’application.');
 const file=path.join(dataDir,'donnees.json'),lock=path.join(dataDir,'profil.lock');
 const gate=path.join(dataDir,'profil.acquisition'),gateOwner=path.join(gate,'owner');
 // Every acquisition, stale recovery, and release uses the same independent
 // exclusive gate. La garde note le numéro du programme qui la tient : après une coupure, elle est reprise
 // seulement quand ce programme n'existe plus ou a démarré après elle (numéro redonné par le système). Sans numéro
 // lisible (ancienne version, coupure avant la signature), elle est reprise une fois vieille d'une minute : la garde
 // ne se tient que le temps d'ouvrir ou de rendre le verrou.
 function abandonedGate(){
  let stat,text='';try{stat=fs.statSync(gate);}catch{return true;}
  try{text=fs.readFileSync(gateOwner,'utf8');}catch{}
  const pid=Number(text.split('\n')[1]||NaN);
  let abandoned;
  if(Number.isSafeInteger(pid)&&pid>0){let written=stat.mtimeMs;try{written=fs.statSync(gateOwner).mtimeMs;}catch{}abandoned=!profilSecours.proprietaireVivant(pid,written);}
  else abandoned=Date.now()-stat.mtimeMs>60000;
  if(!abandoned)return false;
  // Renommage atomique : un seul programme retire la garde ; si ce n'est plus celle qu'on a jugée, elle est remise.
  const aside=gate+'.abandon-'+randomUUID();
  try{fs.renameSync(gate,aside);}catch{return false;}
  let taken='';try{taken=fs.readFileSync(path.join(aside,'owner'),'utf8');}catch{}
  if(taken!==text){try{fs.renameSync(aside,gate);}catch{}return false;}
  fs.rmSync(aside,{recursive:true,force:true});return true;
 }
 function exclusive(operation){
  const token=randomUUID()+'\n'+process.pid;
  try{fs.mkdirSync(gate);}catch(e){if(e.code!=='EEXIST'||!abandonedGate())throw e;fs.mkdirSync(gate);}
  fs.writeFileSync(gateOwner,token,{flag:'wx'});
  try{return operation();}finally{
   if(fs.readFileSync(gateOwner,'utf8')!==token)throw Error('Le garde d’acquisition n’appartient plus à ce processus.');
   fs.unlinkSync(gateOwner);fs.rmdirSync(gate);
  }
 }
 const ownership=JSON.stringify({pid:process.pid,owner:randomUUID()});let lockFd,identity;
 try{exclusive(()=>{
   try{lockFd=fs.openSync(lock,'wx');}catch(e){
    if(e.code!=='EEXIST')throw e;
    const prior=fs.readFileSync(lock,'utf8');let priorPid=Number(prior),dead=false;
    if(!Number.isSafeInteger(priorPid)){try{priorPid=JSON.parse(prior).pid;}catch{}}
    // Numéro vivant mais programme démarré après l'écriture du verrou : ce n'est pas l'ancien jeu (profil-secours.cjs).
    if(Number.isSafeInteger(priorPid)&&priorPid>0)dead=!profilSecours.proprietaireVivant(priorPid,fs.statSync(lock).mtimeMs);
    if(!dead)throw e;
    fs.unlinkSync(lock);lockFd=fs.openSync(lock,'wx');
   }
   fs.writeFileSync(lockFd,ownership);identity=fs.fstatSync(lockFd,{bigint:true});
  });
 }catch(e){if(lockFd!==undefined)fs.closeSync(lockFd);throw Error(e.code==='EEXIST'?'Le jeu est déjà ouvert sur cet ordinateur. Ferme l’autre fenêtre, puis relance-le.':'Ta sauvegarde est inaccessible pour le moment. Ferme les autres fenêtres du jeu, puis relance-le.');}
 let closed=false,store={},seed=(options.seed??Math.floor(Math.random()*0xffffffff))>>>0,clock=options.now??Date.now();
 let flushBeforeClose=()=>{},libererTextes=()=>{};
 const close=()=>{
  if(closed)return;
  // Écriture différée (voir plus bas) : la dernière décision en attente est écrite avant de rendre le verrou.
  try{flushBeforeClose();}catch{}
  closed=true;
  // Textes de la dernière sauvegarde (plusieurs dizaines de Mo) : inutiles une fois la carrière fermée.
  try{libererTextes();}catch{}
  try{exclusive(()=>{
   const current=fs.lstatSync(lock,{bigint:true});
   if(current.isSymbolicLink()||current.dev!==identity.dev||current.ino!==identity.ino||fs.readFileSync(lock,'utf8')!==ownership)throw Error('Le verrou de profil n’appartient plus à ce processus.');
   fs.unlinkSync(lock);
  });}finally{fs.closeSync(lockFd);}
 };
 let profileError='',recoveryBackup=null,loadedProfile=null;
 // Pourquoi il n'y a pas de carrière à ouvrir, quand le fichier n'est pas abîmé : l'accueil le dit (meta.recoveryCause).
 let recoveryCause='';
 // Sauvegarde principale refusée : la précédente (donnees-precedentes.json), si elle est lisible, est proposée
 // (meta.previousSave) et reprise par la commande `restore_previous` (profil-secours.cjs). Lue une seule fois.
 let previousSeen;const previousSave=(absent=false)=>profileError||absent?(previousSeen??=profilSecours.precedente(dataDir)):null;
 // Carrière contenue dans `donnees.json` et `donnees-precedentes.json`, par fichier (numéro, taille, date : gardés par un
 // renommage ou un lien) : la sauvegarde précédente n'est lue qu'à la première écriture de la partie.
 let contenus=new Map();const secoursCouverts=new Set();
 const signatureFichier=cible=>{const s=fs.lstatSync(cible,{bigint:true});return [s.dev,s.ino,s.size,s.mtimeNs].join(':');};
 const contenuDe=cible=>{try{return contenus.get(signatureFichier(cible))??profilSecours.etat(dataDir,path.basename(cible));}catch{return {etat:'verrouillee',identite:null};}};
 const contenuEnMemoire=()=>typeof store['bdt-v1']==='string'?{etat:'lisible',identite:profilSecours.identite(store['bdt-v1'])}:{etat:'sans-carriere',identite:null};
 const noterContenu=(cible,contenu)=>{try{contenus.set(signatureFichier(cible),contenu);}catch{}};
 // L'ancienne sauvegarde précédente ne s'efface que si le fichier qui la remplace contient la même carrière (ou si elle n'en
 // contient aucune, ou qu'une copie de sécurité vient d'en être faite). Au moindre doute, elle est gardée.
 const remplacable=(ancien,nouveau)=>ancien.etat==='sans-carriere'||ancien.etat==='lisible'&&(nouveau.etat==='lisible'&&ancien.identite===nouveau.identite||secoursCouverts.has(ancien.identite));
 // Profil tel qu'il est sur disque (lu au chargement ou écrit par persistNow) : graine, horloge, magasin et identité du
 // fichier. Sert à `handle.publieIntact` (career-slots.cjs) : la carrière en mémoire est exactement celle du disque,
 // la sauvegarde complète avant un changement de carrière n'écrirait rien de nouveau.
 let publie=null;
 function imageMagasin(source){const out=new Map();for(const key of Object.keys(source)){const v=source[key];out.set(key,typeof v==='string'?v:JSON.stringify(v));}return out;}
 function statFichierProfil(){try{const s=fs.lstatSync(file,{bigint:true});return s.isFile()?[s.dev,s.ino,s.size,s.mtimeNs,s.ctimeNs].join(':'):'';}catch{return '';}}
 function noterPublie(){publie={seed,clock,magasin:imageMagasin(store),fichier:statFichierProfil()};}
 function memeQuePublie(){
  if(!publie||seed!==publie.seed||clock!==publie.clock||statFichierProfil()!==publie.fichier)return false;
  const keys=Object.keys(store);if(keys.length!==publie.magasin.size)return false;
  for(const key of keys){const v=store[key];if(!publie.magasin.has(key)||publie.magasin.get(key)!==(typeof v==='string'?v:JSON.stringify(v)))return false;}
  return true;
 }
 // Journal d'actions (native/engine/action-journal.cjs) : option journal (activée par le jeu) ; CD_JOURNAL=0 le coupe.
 // Les décisions ne réécrivent plus le profil : une ligne par commande, sauvegarde complète selon la fréquence choisie.
 const journalMode=options.journal===true&&process.env.CD_JOURNAL!=='0';
 const journal=journalMode?actionJournal.createJournal(dataDir):null;
 const savePolicyOverride=options.savePolicy??(actionJournal.POLICIES.includes(process.env.CD_SAUVEGARDE_AUTO)?process.env.CD_SAUVEGARDE_AUTO:undefined);
 let loadedSha=null,journalNotice=null,unvalidated=false,lastSavedKey=null,savedNow=false;
  let pauseReprise=false;
 const profileSafety=profileSafetyFactory.createStore(dataDir);
 let deferredDelegateActive=false,deferredDelegateRead=false;
 // Décision différée : les save() internes du moteur pendant la commande ne sérialisent pas la carrière (la
 // sauvegarde finale le fait) ; une lecture de la carrière enregistrée pendant ce temps la sérialise d'abord.
 let savesDeferred=false,realSave=null,deferringSave=null;
 let legacyPurgeNotice='';
 // Mode unique Monde (Léo, 13/11/2026) : les carrières des anciens modes n'étaient que des essais. Au
 // chargement, elles sont supprimées sans rien demander (profil, fichier précédent, copies de sécurité) ;
 // réglages, packs et préférences restent intacts. Une ligne d'information est montrée une fois.
 // Seule une carrière d'un ancien mode, lisible et valide, est retirée : une carrière Monde abîmée (marqueurs
 // discordants, édition inconnue) reste sur disque et passe en récupération.
 const careerOf=value=>value&&typeof value==='object'&&value.state&&typeof value.state==='object'?value.state:value;
 function purgeLegacyCareers(active,validateLegacy){
  const legacyEdition=state=>{
   if(!Array.isArray(state?.clubs))return false;
   const edition=worldEditions.forState(state);
   return state.worldMode===undefined||!!edition&&edition.mode!==WORLD_ONLY_MODE;
  };
  const obsoleteState=state=>{
   if(!legacyEdition(state))return false;
   try{validateLegacy(state);return true;}catch{return false;}
  };
  const obsoleteText=text=>{try{return typeof text==='string'&&obsoleteState(careerOf(JSON.parse(text)));}catch{return false;}};
  // Un même profil peut contenir des copies de plusieurs carrières.
  const obsoleteCopies=values=>CAREER_STATE_KEYS.slice(1).every(key=>!Object.hasOwn(values,key)||obsoleteText(values[key]));
  const obsoleteStore=values=>obsoleteText(values?.['bdt-v1'])&&obsoleteCopies(values);
  let changed=false;
  // Journal d'actions en attente, lié à l'empreinte du profil lu : réécrire le profil le rendrait étranger (décisions
  // confirmées perdues). Les secours d'anciens modes d'une carrière Monde attendent alors que le journal soit repris.
  // Démarrage sans journal (CD_JOURNAL=0) : le journal du disque attend toujours son profil, il est lu de même.
  const pendingJournal=(()=>{try{
   const reader=journal||actionJournal.createJournal(dataDir);
   if(!reader.exists())return false;
   const status=reader.read(journal?loadedSha:createHash('sha256').update(fs.readFileSync(file)).digest('hex')).status;
   return status!=='absent'&&status!=='vide';
  }catch{return true;}})();
  const activeObsolete=legacyEdition(active)&&obsoleteCopies(store);
  if(activeObsolete){for(const key of [...CAREER_STATE_KEYS,...CAREER_SIDE_KEYS])delete store[key];changed=true;}
  else if(!pendingJournal)for(const key of CAREER_STATE_KEYS.slice(1))if(obsoleteText(store[key])){delete store[key];changed=true;}
  if(changed&&fs.existsSync(file)){
   // Échec (disque plein, verrou) : le profil sur disque reste celui lu, la carrière en mémoire est déjà nettoyée et la
   // prochaine sauvegarde complète l'écrit. Réussite sans journal en attente : le journal suit le profil réécrit.
   const temp=path.join(dataDir,'donnees.tmp-'+randomUUID()),text=JSON.stringify({protocol:1,seed,clock,store});
   try{fs.writeFileSync(temp,text);fs.renameSync(temp,file);if(journal&&!pendingJournal)loadedSha=actionJournal.sha256(text);}
   catch{try{fs.unlinkSync(temp);}catch{}}
  }
  const previous=path.join(dataDir,'donnees-precedentes.json');
  try{if(fs.existsSync(previous)&&obsoleteStore(JSON.parse(profileSafety.readProfile(previous)).store)){fs.unlinkSync(previous);changed=true;}}catch{}
  try{if(profileSafety.purge(obsoleteState,obsoleteStore).length)changed=true;}catch{}
  if(changed)legacyPurgeNotice=LEGACY_PURGE_NOTICE;
  return activeObsolete;
 }
 const deferredReadError=new Error('Lecture storage pendant une délégation différée.');
 try{
  // Rangement ou réouverture d'une carrière coupés au milieu : finis avant de lire le profil (career-slots.cjs).
  try{require('./career-slots.cjs').finirRangements(dataDir);}catch{}
  if(fs.existsSync(file)){
   // Empreinte du fichier tel qu'il est sur disque (la lecture peut rendre une copie d'avant import compactée).
   try{const hash=journalMode?createHash('sha256'):null;loadedProfile=profilSecours.patienter(()=>profileSafety.readProfile(file,hash));if(hash)loadedSha=hash.digest('hex');const saved=JSON.parse(loadedProfile.toString('utf8'));
   if(saved.protocol!==1||!Number.isInteger(saved.seed)||!Number.isFinite(saved.clock)||!saved.store||typeof saved.store!=='object'||Array.isArray(saved.store))throw Error('le fichier ne contient pas de carrière reconnue.');
   store=saved.store;seed=saved.seed>>>0;clock=saved.clock;noterContenu(file,contenuEnMemoire());
   // Lecture compactée (copie d'avant import écartée) : la mémoire n'est pas le fichier, la sauvegarde restera due.
   if(loadedProfile.length===fs.statSync(file).size)noterPublie();}catch(e){profileError=profilSecours.profilIllisible(e);store={};}
  // Fichier principal disparu, sauvegarde précédente intacte : elle est proposée, au lieu d'un accueil vide dont la
  // première carrière créée finirait par l'effacer.
  // Secours présent mais illisible (tenu par un autre programme, abîmé) : même arrêt, il est peut-être la seule copie.
  }else if(previousSave(true)){recoveryCause='disparue';profileError='Sauvegarde introuvable : le fichier principal a disparu.';}
  else if(['verrouillee','abimee'].includes(profilSecours.etat(dataDir).etat)){recoveryCause='disparue';profileError='Sauvegarde introuvable : le fichier principal a disparu et la sauvegarde précédente ne se lit pas pour le moment. Relance le jeu pour réessayer.';}
  class EngineDate extends Date{constructor(...args){super(...(args.length?args:[clock]));}static now(){return clock;}}
  const storage={offline:true,directory:dataDir,getItem:key=>{if(deferredDelegateActive){deferredDelegateRead=true;throw deferredReadError;}if(savesDeferred&&key==='bdt-v1'&&realSave)realSave();return store[key]??null;},setItem:(key,value)=>{store[key]=String(value);},removeItem:key=>{delete store[key];}};
  const memoDomains=options.memoDomains!==false&&process.env.CD_MEMO_DOMAINES!=='0';
  const graineSuivante=n=>(Math.imul(n,1664525)+1013904223)>>>0;
  function creerSimulation(storage,lireGraine,random,poserGraine){
  const math=Object.create(Math);math.random=random;
  const element={innerHTML:'',textContent:'',style:{}};
  // Formats numériques réutilisés (même résultat) : le jeu crée un Intl.NumberFormat à chaque montant affiché (money,
  // ~120 demandes salariales par réponse) ; sa création coûte ~50 µs. Prototype et méthodes statiques gardés.
  const numberFormats=new Map();
  const NumberFormat=function NumberFormat(locales,options){const key=JSON.stringify([locales??null,options??null]);let format=numberFormats.get(key);if(!format){format=new Intl.NumberFormat(locales,options);if(numberFormats.size<64)numberFormats.set(key,format);}return format;};
  NumberFormat.prototype=Intl.NumberFormat.prototype;NumberFormat.supportedLocalesOf=Intl.NumberFormat.supportedLocalesOf.bind(Intl.NumberFormat);
  const engineIntl=Object.create(Intl,{NumberFormat:{value:NumberFormat,writable:true,configurable:true}});
  const ctx=vm.createContext({console:{log(){},warn(){},error(){}},Intl:engineIntl,Math:math,Date:EngineDate,Set,JSON,CDNativeHeadless:true,document:{querySelector:()=>element},window:{CDNativeHeadless:true,CDOfflineStorage:storage,CDOfflineError:true},localStorage:storage,setTimeout:()=>0,clearTimeout(){},setInterval:()=>0,clearInterval(){},nativeDataDirectory:dataDir});
  ctx.nativeReglesDettesJournal=REGLES_DETTES_JOURNAL;
  // Harnais de test (testVm) : les commandes lourdes (relecture des sections, passage de saison) dépassent 15 s sur un runner lent.
  // Harnais testVm : garde contre une boucle sans fin seulement (carriere-monde-fin-de-saison et carriere-chrono la relèvent déjà à 600 s) ; un « Saison suivante » sur un runner chargé dépassait 120 s.
  // Jeu : garde contre une boucle sans fin, pas un chronomètre. À 15 s, une clôture de semaine sur un PC lent (≈ 15 s sur
  // le runner Windows de la recette, 29/11/2026) coupait la commande en plein calcul (« Script execution timed out ») :
  // 120 s, « Continuer » montrant déjà son attente.
  const vmLimit=options.testVm===true?600000:120000;
  const run=(source,filename)=>vm.runInContext(source,ctx,filename?{timeout:vmLimit,filename}:{timeout:vmLimit});
  // Visage affiché d'un joueur (même calcul que la projection des portraits) : repris tel quel par la reconversion en staff.
  ctx.nativePortraitLook=process.env.CD_PORTRAIT_CARRURE==='0'?undefined:(player,world)=>{
    if(portraitLooks.hasRealPhoto(player))return null;
    const upgrade=world===true&&player.appearanceBankVersion===undefined,r=portraitLooks.resolve(player,upgrade);
    return {appearanceId:r.appearanceId,appearanceBuild:r.appearanceBuild,bank:upgrade||player.appearanceBankVersion===2?2:1};
  };
  // Lecture ou bascule immédiate de l'état (aucune boucle, aucun calcul) : sans minuterie de garde. Sa mise en place (un
  // fil par appel) coûtait ~0,1 à 1 ms à chaque appel, soit plusieurs ms par réponse.
  const peek=source=>vm.runInContext(source,ctx);
  // Lecture sans tirage du flux unique : graine des flux séparés des championnats suivis de loin.
  ctx.nativeRandomPeek=lireGraine;
  ctx.nativeRandomPreview=calculate=>{const before=lireGraine();try{return calculate();}finally{poserGraine(before);}};
  ctx.nativeMandatoryPress=options.mandatoryPress===true;
  // Prêts de pros (prets-pros.cjs) : ouverts en jeu (Effectif › Prêts).
  ctx.nativeReglesPretsJournal=options.pretsPros===false?undefined:REGLES_PRETS_JOURNAL;
  // Semaine de doublon (semaine-doublon.cjs) : active dans le jeu. Chaque ligne du journal, sauf set_tactics, porte la
  // marque `semaineDoublon`, reprise au rejeu.
  ctx.nativeSemaineDoublon=options.semaineDoublon===true;
  // Essais seulement : plafond d'export abaissé pour exercer la réduction sans perte des grands exports.
  if(Number.isInteger(options.saveBytes)&&options.saveBytes>0)ctx.nativeSaveBytes=options.saveBytes;
  // Simulations seulement (harnais testVm) : projection minimale, sans les domaines lourds que le harnais ne lit pas ni la liste du marché.
  if(options.testVm===true&&options.projectionMinimale===true)ctx.nativeProjectionMinimale=true;
  // Export compressé sans perte (exportVersion 4, dist/saves.js) : gzip + base64 quand le document dépasse le plafond.
  saveCompression.install(ctx);
  ctx.nativeLegacyModes=legacyModes;ctx.nativeLegacyCareerMessage=LEGACY_CAREER_MESSAGE;
  const calendarState=(source='S')=>JSON.parse(run(`JSON.stringify({planning:${source}?.calendarPlanning,mail:${source}?.calendarMail,vraisChoix:${source}?.choixFormation===1})`));
  function validateCalendarState(state){
   if(calendarPlanning.validateState(state.planning)===false||calendarMail.validate(state.mail)===false)throw Error('Planification du calendrier invalide.');
  }
  ctx.nativeKnowledgeValidate=knowledgeProjection.validate;
  ctx.nativeVerifySections=options.verifyCleanCopy===true||process.env.CD_VERIFIER_COPIE==='1';
  // Mémoire des projections par domaine (native-systems.cjs, projectText) : CD_MEMO_DOMAINES=0 (ou memoDomains:false)
  // la coupe ; CD_VERIFIER_MEMO=1 (ou verifyMemo:true, tests) recalcule chaque domaine repris et exige le même texte.
  ctx.nativeMemoDomains=memoDomains;ctx.nativeVerifyMemo=options.verifyMemo===true||process.env.CD_VERIFIER_MEMO==='1';
  ctx.nativePotentialEvolutionValidate=potentialEvolutionValidation.validate;
  const dist=options.distDir?path.resolve(options.distDir):fs.existsSync(path.join(__dirname,'core'))?path.join(__dirname,'core'):path.resolve(__dirname,'../../dist');
  // Libellé de saison : la même fonction (dist/season-label.js) sert au processus Node (projection du modèle) et à la VM.
  if(typeof globalThis.libelleSaison!=='function')globalThis.libelleSaison=require(path.join(dist,'season-label.js')).libelleSaison;
  for(const name of MODULES)run(fs.readFileSync(path.join(dist,name),'utf8'),'core/'+name);
  // Découpage des longues courses du moteur (présentation du journal, docs/match-courses-20261112.md) :
  // CD_MATCH_COURSES=0 (ou l'option matchCourses:false) rend l'ancien journal, un seul fait jusqu'à la ligne.
  if(options.matchCourses===false||process.env.CD_MATCH_COURSES==='0')ctx.MATCH_COURSES_DECOUPEES=false;
  // Notes de match : CD_NOTES_EFFETS=0 (ou l'option notesEffets:false) garde les notes sans leurs effets (mesure d'équilibre).
  if(options.notesEffets===false||process.env.CD_NOTES_EFFETS==='0')ctx.CDNotesEffets=false;
  // Pas de domaine des notes du tout (option notes:false) : référence des tests « aucun résultat changé ».
  if(options.notes===false)ctx.CDNotesAbsentes=true;
  // Carrières aux salaires liés au niveau : plancher des discussions de contrat, avant tout habillage de la validation.
  ctx.nativeStaffWageBudget=require('./club-budget.cjs');run(ctx.nativeStaffWageBudget.VALIDATION);
  // Prolongations confiées au directeur sportif (prolongations-staff.cjs) : réglages et décisions vérifiés à la sauvegarde.
  ctx.nativeProlongations=require('./prolongations-staff.cjs');
  ctx.nativeCalendrierMutations=require('./calendrier-mutations.cjs');
  run(`function nativeCorrigerContrats(){
   if(!S)return false;
   const manuels=corrigerContratsRejoues(S);
   const differes=nativeCalendrierMutations.corrigerEngagements(S,CONTRACT_MAX_WEEKLY_WAGE);
   return !!(manuels||differes);
  }`);
  run('{const dsValidationV1=validateCareer;validateCareer=function(s){const r=dsValidationV1(s);if(s&&typeof s==="object"&&s.manager)nativeProlongations.valider(s.manager,s.season);return r;};}');
  // Staff du club joué renouvelé par le directeur sportif (staff-renouvellement.cjs) : bureau vérifié à la sauvegarde.
  ctx.nativeStaffRenouvellement=require('./staff-renouvellement.cjs');
  run('{const dsStaffValidationV1=validateCareer;validateCareer=function(s){const r=dsStaffValidationV1(s);if(s&&typeof s==="object"&&s.manager)nativeStaffRenouvellement.valider(s.manager,s.season);return r;};}');
  ctx.nativeWorldRegistryText=JSON.stringify(worldRegistry);
  if(pacificRegistry)ctx.nativeWorldPacificRegistryText=JSON.stringify(pacificRegistry);
  if(japanRegistry)ctx.nativeWorldJapanRegistryText=JSON.stringify(japanRegistry);
  if(nationaleRegistry)ctx.nativeWorldNationaleRegistryText=JSON.stringify(nationaleRegistry);
  if(champRegistry)ctx.nativeWorldChampRegistryText=JSON.stringify(champRegistry);
  run(`const nativeJsonCopy=(${jsonCopy.toString()})();render=()=>{};toast=()=>{};startTimer=()=>{};save=()=>{if(S&&!validatingStartup){gameStorage.setItem('bdt-v1',nativeSaveText(S));lastSaveError=false;}};
   /* Sauvegarde incrémentale : le texte de la carrière est assemblé section par section (premier niveau de S),
      identique à JSON.stringify(S) ; ces textes servent ensuite à la validation (sections inchangées) et à
      l'écriture du profil (encodage des seules sections modifiées). */
   var nativeSaveSections=null,nativeSafeTreeArmed=null,nativeSafeTreeCache=new Map();
   /* Sections à jour pour la projection : vrai seulement quand le moteur sait que S n'a pas changé depuis le dernier
      nativeSaveText (projection en cours, sauvegarde suivie de la validation d'une décision). Toute commande qui peut
      modifier la carrière le remet à faux avant de s'exécuter ; une carrière remplacée (S d'une autre identité) n'est
      jamais reprise. */
   var nativeSectionsFresh=false;
   function nativeCurrentSections(){
    if(!S)return null;
    if(nativeSectionsFresh&&nativeSaveSections?.state===S){
     if(nativeVerifySections&&JSON.stringify(S)!==nativeSaveSections.whole)throw Error('Sections de projection périmées.');
     return nativeSaveSections.texts;
    }
    nativeSaveText(S);nativeSectionsFresh=true;return nativeSaveSections.texts;
   }
   /* Écriture différée d'une décision : le texte assemblé pour la projection décrit encore exactement la carrière. */
   function nativeSaveCurrent(){
    if(S&&!validatingStartup&&nativeSectionsFresh&&nativeSaveSections?.state===S){
     if(nativeVerifySections&&JSON.stringify(S)!==nativeSaveSections.whole)throw Error('Sections de sauvegarde périmées.');
     gameStorage.setItem('bdt-v1',nativeSaveSections.whole);lastSaveError=false;return;
    }
    save();
   }
   function nativeSaveText(state){
    const texts=new Map(),parts=[];
    let clubs=null;
    for(const key of Object.keys(state)){
     let text;
     /* Clubs : texte assemblé club par club (identique à JSON.stringify d'un tableau sans toJSON), gardé pour la
        projection (state-versions.cjs, clubs~others) qui n'a alors plus à resérialiser les autres clubs. */
     const v=state[key];
     if(key==='clubs'&&Array.isArray(v)&&typeof v.toJSON!=='function'){clubs=new Array(v.length);for(let i=0;i<v.length;i++)clubs[i]=JSON.stringify(v[i])??'null';text='['+clubs.join(',')+']';}
     else text=JSON.stringify(v);
     if(text===undefined)continue;texts.set(key,text);parts.push(JSON.stringify(key)+':'+text);}
    const whole='{'+parts.join(',')+'}';
    if(nativeVerifySections&&whole!==JSON.stringify(state))throw Error('Sauvegarde par sections différente du texte complet.');
    nativeSaveSections={state,texts,keys:[...texts.keys()],whole,clubs};return whole;
   }
   function nativeSafeTreeSections(root){
    if(!root||root!==nativeSafeTreeArmed||nativeSaveSections?.state!==root)return null;
    if(nativeVerifySections&&JSON.stringify(root)!==nativeSaveSections.whole)throw Error('Sections de sauvegarde périmées avant la validation.');
    return {texts:nativeSaveSections.texts,cache:nativeSafeTreeCache};
   }
   function nativeValidateSaved(full){nativeSafeTreeArmed=full?null:S;try{return validateCareer(S);}finally{nativeSafeTreeArmed=null;}}validatingStartup=false;const nativeCareerVariation=(${careerVariation.toString()})();const nativeDepthOptions=${JSON.stringify({managedFloor:process.env.CD_PLANCHER_CLUBS_GERES!=='0'})};const nativeProfessionalDepth=(${professionalDepth.toString()})();${worldVm.bootstrap()}const nativePositionAptitudes=(${positionAptitudes.toString()})();nativePositionAptitudes.installHooks();const CDCommonCareer=(${common.toString()})(CDWorldSeniorCalibration);const nativeAttributeStore=(${playerAttributes.toString()})();const nativeFacts=(${makePlayerFacts.toString()})(${JSON.stringify(playerFactsCatalogue)},${JSON.stringify(factOrigins)},${JSON.stringify(factClubs)},${JSON.stringify({regles:eqpEligibilite,homes:factHomes})});const nativeNomsNationalite=(${nomsNationalite.toString()})(${JSON.stringify(factClubs)},id=>nativeFacts.origin(id),${JSON.stringify(nomsNationalite.reservesDeBase(dist))});const nativeNomsCreation=${JSON.stringify(process.env.CD_NOMS_NATIONALITE!=='0')};const nativeBerceaux=(${berceaux.toString()})(${JSON.stringify(berceauxTable)},id=>nativeFacts.origin(id),code=>nativeFacts.nations[code]?.[0]);
   const nativeCallups=(${internationalCallups.toString()})();
   const nativeInternationalStatus=new WeakMap();
   // Jour d'amical (reprise.cjs) : les internationaux encore en tournée d'été sont retenus en sélection, comme des convoqués.
   let nativeTournee=null;
   const nativeEnTournee=id=>{
    // Sortie rapide hors avant-saison : plus aucun amical à disputer.
    if(!S?.reprise?.amicaux?.matchs?.some(m=>!m.r)||typeof CDReprise==='undefined'||!CDWorldCareer.active(S))return false;
    const f=CDReprise.rencontre(S);
    if(!f)return false;
    const tour=CDReprise.tourists(S),effectifs=S.clubs[f.homeId].players.length+':'+S.clubs[f.awayId].players.length;
    if(nativeTournee?.s!==S||nativeTournee.id!==f.id||nativeTournee.tour!==tour||nativeTournee.effectifs!==effectifs)nativeTournee={s:S,id:f.id,tour,effectifs,ids:new Set(CDReprise.absentsAmical(S,f.date).flatMap(a=>a.playerIds))};
    return nativeTournee.ids.has(id);
   };
   const nativePlayerAttributes=p=>{
    const career=S?.national?.career;
    // Avant-saison : « En sélection » suit le jour du jeu, pas la date (ouverture) de la carrière internationale.
    const today=career&&S?.preseason!==undefined&&typeof CDPreseason!=='undefined'&&CDPreseason.pending(S)&&CDPreseason.opening(S)===career.date?CDPreseason.pending(S).today:undefined;
    // État gardé d'un joueur à l'autre : ses entrées sont relues à chaque fois, pour le relevé des lectures (state-versions.cjs).
    if(career){void career.date;void career.callups;void career.appearances;void career.archivedCaps;}
    let status=career&&nativeInternationalStatus.get(career);
    if(career&&(!status||status.today!==today)){status={...nativeCallups.internationalStatus(career,CDWorldCareer.active(S)?camp=>CDWorldCareer.clubReleaseFrom(S,camp):undefined,today),today};nativeInternationalStatus.set(career,status);}
    return {...nativeAttributeStore.project(p),...nativePositionAptitudes.project(p),playerFacts:{...nativeFacts.project(p.id,status?.caps.get(p.id),p),onInternationalDuty:(status?.released.has(p.id)??false)||nativeEnTournee(p.id),listeElite:nativeSystems.domain('doublons').isListed(S,p.id)}};
   };
   const nativePublishedVenue=(${publishedVenue.factory.toString()})(${JSON.stringify(publishedVenue.data)});
   const nativeWorldVenue=(${publishedVenue.resolve.toString()}).bind(null,nativePublishedVenue);
   const nativeWorldSchedule=(${worldModel.schedule.toString()})();
    const nativeClubCree=(${clubCree.factory.toString()})();
   const nativeBaseModel=${projection.toString()};const nativeModel=(${worldModel.toString()})(nativeBaseModel,nativeWorldVenue,${JSON.stringify(clubHistory)},${rotationPremiereLigne.toString()},nativeWorldSchedule);const nativeDecisions=${decisions.toString()};const nativeRecitSaison=(${recitSaison.toString()})();const nativeSeasonRecap=(${seasonRecap.toString()})();const nativeSuccesCarriere=(${succesCarriere.toString()})();const nativeGestion=${gestion.toString()};const nativeContratSigner=${gestion.contratSigner.toString()};`,'native-bootstrap');
  ctx.nativeStaffCareerSourcesText=JSON.stringify(Object.fromEntries([run('CDCommonRosters.id'),...worldEditions.entries.map(e=>e.id)].map(id=>[id,staff.forDatabase(id).registry.clubs])));
  run(systems.bootstrap(),'native-systems');delete ctx.nativeStaffCareerSourcesText;
  run(`const nativeClubTransfers=(${clubTransfers.toString()})();nativeClubTransfers.installHooks();`);
  // Directions des clubs gérés (carrières mondiales créées avec elles) ; validation de leur état.
  run(`const nativeClubDirections=(${clubDirections.toString()})(nativeClubTransfers,(${boardNames.factory.toString()})());
   const nativeClubDirectionsValidator=validateCareer;validateCareer=state=>{const result=nativeClubDirectionsValidator(state);nativeClubDirections.validate(state);return result;};`);
  run(`const nativeInSeasonDevelopment=(${inSeasonDevelopment.toString()})();nativeInSeasonDevelopment.installHooks();
   const ageDevelopmentPlayerWithoutPotentialReview=ageDevelopmentPlayer;
   const nativePotentialEvolution=(${potentialEvolution.toString()})();nativePotentialEvolution.installHooks();`);
  run(`const nativeKnowledge=(${playerKnowledge.factory.toString()})();nativeKnowledge.installHooks();
   const nativeKnowledgeValidator=validateCareer;validateCareer=state=>{const result=nativeKnowledgeValidator(state);nativeKnowledge.validate(state);return result;};`);
  run(`const nativeFranceCalendar=(${franceCalendar.toString()})(CDFranceCompetition.userFixture);
   const nativeValidateDaily=validateCareer;
   validateCareer=state=>{const result=nativeValidateDaily(state);nativeFranceCalendar.validate(state);return result;};
   const nativeDailyStatus=()=>CDWorldCareer.active(S)?CDWorldCareer.dailyStatus(S):nativeFranceCalendar.project(S)?.calendarCadence??null;
   function nativeEnableDailyCalendar(){
    if(!S)return;
    CDWorldCareer.enableDaily(S);
    if(S.franceCalendar!==undefined)return;
    const calendar=nativeFranceCalendar.project(S,true);
    if(calendar)S.franceCalendar={day:calendar.calendarCadence.day};
   }
   const nativeConfirmMatchResult=(${confirmMatchResult.toString()});`);
  // Match en temps forts (mode de base ; repli CD_MATCH_TEMPS_FORTS=0) : lecture seule du match en cours.
  run(`const nativeMatchRecit=(${matchRecit.releve.toString()});`);
  run(`const nativeMatchDirect=(${matchDirect.lecteur.toString()})();`);
  // Rapport de l'analyste vidéo après le match (match-direct.cjs analyseVideo) : calculé hors de la VM sur le journal du
  // match terminé (lecture seule, aucun tirage), gardé dans `S.lastReport.analyse` à la clôture de la journée
  // (captureReport) ; avant la clôture, lu sur le direct terminé (decisions.cjs). Contrôlé à chaque validation.
  ctx.nativeAnalyseVideoHote=texte=>JSON.stringify(matchDirect.analyseVideo(JSON.parse(texte)));
  run(`const nativeAnalyseVideo=(()=>{
    let cle=null,valeur=null;
    const calculer=l=>{
     if(!l||!l.finished||!Array.isArray(l.events)||!l.events.length)return null;
     const k=String(l.pair)+'|'+String(l.score)+'|'+l.events.length;
     if(k!==cle){try{valeur=JSON.parse(nativeAnalyseVideoHote(JSON.stringify(l.events)));}catch(e){valeur=null;}cle=k;}
     return valeur?JSON.parse(JSON.stringify(valeur)):null;
    };
    const entier=(n,a,b)=>Number.isInteger(n)&&n>=a&&n<=b;
    const paire=(x,max)=>Array.isArray(x)&&x.length===2&&x.every(n=>entier(n,0,max));
    const valider=a=>{
     const ok=a&&typeof a==='object'&&!Array.isArray(a)&&a.version===${matchDirect.ANALYSE_VERSION}
      &&Array.isArray(a.domination)&&a.domination.length<=120&&a.domination.every(n=>entier(n,-100,100))
      &&(a.miTemps===null||entier(a.miTemps,0,120))&&a.zone22&&paire(a.zone22.entrees,200)&&paire(a.zone22.points,400)&&paire(a.zone22.secondes,7200)
      &&Array.isArray(a.occasions)&&a.occasions.length<=200&&a.occasions.every(o=>Array.isArray(o)&&o.length===2&&entier(o[0],0,120)&&(o[1]===0||o[1]===1));
     if(!ok)throw Error('Rapport de l’analyste vidéo invalide.');
    };
    return {calculer,valider};
   })();
   const nativeCaptureReportSansAnalyse=captureReport;
   captureReport=function(){const l=S.live;nativeCaptureReportSansAnalyse();if(l&&S.lastReport&&String(S.lastReport.pair)===String(l.pair)){const a=nativeAnalyseVideo.calculer(l);if(a)S.lastReport.analyse=a;}};
   const nativeValidateAnalyse=validateCareer;
   validateCareer=state=>{const result=nativeValidateAnalyse(state);if(state?.lastReport&&state.lastReport.analyse!==undefined)nativeAnalyseVideo.valider(state.lastReport.analyse);return result;};`);
  // Dilemme du bonus en fin de match (match-bonus.cjs) : barème lu dans les classements, décision des clubs IA.
  run(`const nativeMatchBonus=(${matchBonus.factory.toString()})();nativeMatchBonus.installHooks();`);
  return {ctx,run,peek,calendarState,validateCalendarState};
  }
  const {ctx,run,peek,calendarState,validateCalendarState}=creerSimulation(storage,()=>seed,()=>(seed=graineSuivante(seed))/4294967296,n=>{seed=n;});
  // Posée ici, pour la seule partie jouée : posée dans creerSimulation, la copie de l'arrêté du club l'écrasait et restait
  // retenue entière en mémoire (≈ 400 Mo) après son calcul ; le moteur dépassait alors ses 2 Go en fin de saison.
  libererTextes=()=>peek('nativeSaveSections=null;nativeSectionsFresh=false;nativeSafeTreeCache.clear()');
  function brancherBudget(ctx,run,budget){
   ctx.nativeClubBudget=budget;
   ctx.nativeStartingSalaries=require('./starting-salaries.cjs');
   ctx.nativeLeagueEconomy=require('./league-economy.cjs');
   run(budget.BRANCHEMENT);run('nativeSystems.domain("staffEmployment").installPayrollHook(true)');
   ctx.nativeClubHealth=require('./club-finance-health.cjs');run(ctx.nativeClubHealth.BRANCHEMENT);
   ctx.nativeClubOwner=require('./club-owner.cjs');run(ctx.nativeClubOwner.BRANCHEMENT);
   ctx.nativeClubInvestments=require('./club-investments.cjs');run(ctx.nativeClubInvestments.BRANCHEMENT);
   run(ctx.nativeProlongations.BRANCHEMENT);run(ctx.nativeStaffRenouvellement.BRANCHEMENT);
   ctx.nativeA2R=require('./a2r.cjs');run(ctx.nativeA2R.BRANCHEMENT);
   ctx.nativePresidentReprise=require('./president-reprise.cjs');run(ctx.nativePresidentReprise.BRANCHEMENT);
   ctx.nativeBudgetTransferts=require('./budget-transferts.cjs');run(ctx.nativeBudgetTransferts.BRANCHEMENT);
   ctx.nativeVenteJoueurs=require('./vente-joueurs.cjs');run(ctx.nativeVenteJoueurs.BRANCHEMENT);
   run(ctx.nativeCalendrierMutations.BRANCHEMENT);
   // Dernier jour des transferts (dernier-jour-mutations.cjs) : actif seulement sous le marqueur posé à la création.
   ctx.nativeDernierJour=require('./dernier-jour-mutations.cjs');run(ctx.nativeDernierJour.BRANCHEMENT);
   ctx.nativeBudgetSalaires=require('./budget-salaires.cjs');run(ctx.nativeBudgetSalaires.BRANCHEMENT);
   ctx.nativePoidsLeviers=require('./poids-leviers.cjs');run(ctx.nativePoidsLeviers.BRANCHEMENT);
   ctx.nativeFenetrePromu=require('./fenetre-promu.cjs');run(ctx.nativeFenetrePromu.BRANCHEMENT);
  }
  // La décision de prolonger dépend du groupe après vieillissement, des transferts et de la
  // caisse disponible à cet instant. Exécuter la même bascule en mémoire jusqu'à l'arrêté du club.
  // Mémoire du dernier bilan : clé = état + graine, sans les mémos du budget (la projection les remplit elle-même,
  // la clé changeait donc à chaque appel). Choix du directeur (04/12) : bilan servi = recalcul à froid, contrôlé sur
  // 2 graines (mémos du 1er appel ou remplis) ; tests/recap-arrete-cache.cjs. Les mémos restent posés dans la copie.
  let dernierArrete=null;
  ctx.nativeArreteClub=(etat)=>{
   const texte=JSON.stringify(etat);
   const empreinte=createHash('sha256').update(texte).digest('hex');
   // Clé : état, graine et règles financières en vigueur (la copie les suit, voir plus bas).
   const regles=ctx.nativeReglesDettesJournal;
   if(dernierArrete?.empreinte===empreinte&&dernierArrete.graine===seed&&dernierArrete.regles===regles)return dernierArrete.bilan;
   const memos=peek(memosBudgetReprise()+'.lire()');
   let graine=seed,bilan;
   const copie=creerSimulation({offline:true,getItem:()=>null,setItem(){},removeItem(){}},()=>graine,()=>(graine=graineSuivante(graine))/4294967296,n=>{graine=n;});
   const budget=ctx.nativeClubBudget,fin=Symbol('arrêté du club');
   brancherBudget(copie.ctx,copie.run,{...budget,cloture(params){
    const r=budget.cloture(params);
    if(!params.joue)return r;
    bilan={cash:r.ecritures.reduce((n,e)=>n+e.amount,params.tresorerie),
     recettes:params.compte.recettes+r.prime,charges:params.compte.charges+r.amende,resultat:r.resultat};
    throw fin;
   }});
   // Compte déjà clos, ou carrière sans budget de saison : la clôture du club joué n'a rien à écrire. L'arrêté est alors la caisse
   // au moment où s'ouvre le financement de la saison suivante, primes de prolongation et amende de quota réglées.
   copie.ctx.nativeFinArrete=cash=>{bilan??={cash};throw fin;};
   copie.run("{const suite=ledgerEntry;ledgerEntry=function(titre){if(titre!=='Financement de début de saison')return suite.apply(this,arguments);const caisse=club().cash;if(budgetActif())suite.apply(this,arguments);return nativeFinArrete(caisse);};}");
   copie.ctx.nativeEtatCloture=texte;
   copie.ctx.nativeMemosCloture=memos;
   // Règles financières en vigueur dans la partie (journal rejoué ou non) : la copie suit les mêmes.
   copie.ctx.nativeReglesDettesJournal=ctx.nativeReglesDettesJournal;
   graine=seed;
   try{copie.run('S=JSON.parse(nativeEtatCloture);'+memosBudgetReprise()+'.poser(nativeMemosCloture);advanceSeason();');}
   catch(e){if(e!==fin)throw e;}
   if(!bilan)throw Error('Financement international hors intersaison.');
   dernierArrete={empreinte,graine:seed,regles,bilan};
   return bilan;
  };
  let matchHighlights=options.matchHighlights??null;
  const leanModel=options.testVm===true&&options.leanModel===true;let leanBroken=false;const LEAN_UNDO=new Set(['begin_match','delegate','interclub_negotiate','academy_groups_preview','extend_contract','agent_confirm','new_career','import','restore_checkpoint']);
  // Chorégraphe des temps forts (présentation seule, éteint par défaut) : CD_MATCH_CHOREGRAPHE=1.
  const matchChoreography=options.matchChoreography??process.env.CD_MATCH_CHOREGRAPHE==='1';
  const matchDirectReader={profils:ids=>JSON.parse(run('JSON.stringify(nativeMatchDirect.profils('+JSON.stringify(ids)+'))')),scenes:indices=>JSON.parse(run('JSON.stringify(nativeMatchDirect.scenes('+JSON.stringify(indices)+'))')),transformation:(index,made)=>JSON.parse(run('JSON.stringify(nativeMatchDirect.transformation('+Number(index)+','+(made===true)+'))')),drop:index=>JSON.parse(run('JSON.stringify(nativeMatchDirect.drop('+Number(index)+'))')),etat:()=>JSON.parse(run('JSON.stringify(nativeMatchDirect.etat())')),
   // Multiplex de la journée et classement en direct à la minute montrée (match-multiplex.cjs).
   journee:(minute,fini,score,essais,deroule)=>JSON.parse(run('JSON.stringify(nativeSystems.domain("multiplex").journee('+JSON.stringify([minute,fini,score,essais,Array.isArray(deroule)?deroule:[]]).slice(1,-1)+'))')),
   // Attributs des joueurs de la rencontre (feuille de statistiques, match-stats.cjs).
   attributs:()=>JSON.parse(run('JSON.stringify((()=>{const l=S.live,o={};if(!l)return o;l.sheets.forEach((sh,s)=>{for(const id of new Set([...sh.on,...(sh.bench||[]),...(sh.used||[])])){if(id==null)continue;const p=matchPlayer(l,s,id);if(p&&p.skills)o[id]={skills:p.skills}}});return o})())')),
   // Rencontre d'avant le banc v1 : l'entracte compte ses cartons comme la feuille finale (match-stats.cjs, feuilleMontree).
   ancienBanc:()=>run('nativeMatchDirect.ancienBanc()')===true};
   // Stades des clubs français (ids 0 à 29) et étrangers (30 à 57) : une partie plus ancienne reprend au chargement le nom actuel du jeu.
   // Un pack d'identités remplace ensuite ce nom à l'affichage seulement.
   // Partie du joueur reprise sans réglage de feuille (sauvegarde d'avant la composition « comme FM ») : elle passe en
  // « Je fais moi-même », ou garde le staff si la composition lui était déjà confiée ; la feuille en place ne bouge pas.
  // Staff si et seulement si le joueur avait coché la délégation permanente (delegation.lineup, faux par défaut).
  // Un match délégué ne la pose à vrai que le temps de son coup d'envoi (begin_match la remet à sa valeur durable dans
  // son finally) : une partie enregistrée en plein match porte donc déjà la valeur durable, matchLineup n'y compte pas.
  // Les carrières de test (createBridge sans partieJoueur) restent « historique ».
  run(`function nativeFeuilleReprise(){const d=S?.manager?.delegation;if(${options.partieJoueur===true}&&d&&d.feuille===undefined)reglerFeuille(d.lineup===true?'staff':'manuel');}`);
  // Centre de formation toujours activé dans la partie du joueur ; tests : `centreActif: true`.
  const centreVoulu=()=>options.centreActif??(options.partieJoueur===true&&process.env.CD_CENTRE_ACTIF!=='0');
  run('function nativeStadesDuJeu(s){if(!s?.worldMode)return;for(const c of s.clubs){const r=c.id<58&&CDWorldRegistry.clubs[c.id];if(r&&c.id!==s.clubCree?.clubId)c.stadium=r.stadium;}}');
  // Seule la lecture du profil (ou son import) atteste que l'offre sans marque était déjà annoncée.
  run('function nativeReprendreOffresVente(s){for(const o of s.economy?.offers||[])if(o.plafondIndemnite===undefined)o.plafondIndemnite=false;}');
  // Deux clubs renommés (ids 34 et 81) : la sauvegarde exige les noms de l'édition, une partie plus ancienne les reprend.
  run('{const verifier=validateCareer;validateCareer=s=>{if(s?.worldMode&&Array.isArray(s.clubs)){const clubs=CDWorldCareer.edition(s)?.registry.clubs;for(const id of [34,81]){const c=s.clubs[id],r=clubs?.[id];if(c&&r&&id!==s.clubCree?.clubId){c.name=r.name;c.abbr=r.abbr;}}}return verifier(s);};}');
  try{
   run("if(loadSaveFailure)throw Error(loadSaveFailure);if(S){nativeSystems.domain('press').repairArchivedDelegations(S);validateCareer(S);}");
   // Une carrière abîmée passe directement en récupération, avant toute suppression (purgeLegacyCareers).
   if(!legacyModes&&!profileError&&purgeLegacyCareers(peek('S'),state=>{
    ctx.nativeLegacyCandidate=state;
    try{run('validateCareer(nativeLegacyCandidate)');}finally{delete ctx.nativeLegacyCandidate;}
   }))run('S=null;loadedSaveText=null;');
   run("if(S){if(S.lnrMode)throw Error('Cette édition de carrière n’est pas prise en charge.');if(!nativeLegacyModes&&CDWorldEditions.forState(S)?.mode!=='world-champ')throw Error(nativeLegacyCareerMessage);if(normalizeAcademyPotential(S))validateCareer(S);nativeStadesDuJeu(S);nativeFeuilleReprise();nativeReprendreOffresVente(S);nativeProfessionalDepth.fill(S);nativeAttributeStore.complete(S);if(S.live&&!S.live.finished)S.live.paused=true;if(S.national?.role?.club!==false)nativeSystems.domain('press').observeInvitation();}");validateCalendarState(calendarState());run("{const clubWorld=nativeSystems.domain('clubWorld');if(clubWorld.recoverHistory(S))clubWorld.validate(S);}");
  }catch(e){profileError=profilSecours.profilIllisible(e);run('S=null;');}
  // Sauvegarde principale sans carrière (réglages seuls, ancien mode retiré) alors que la précédente en contient une : elle
  // est proposée, au lieu d'un accueil vide.
  if(loadedProfile&&!profileError&&!peek('!!S')&&previousSave(true)){recoveryCause='sans-carriere';profileError='La sauvegarde principale ne contient plus de carrière ; la sauvegarde précédente en contient une.';}
  // Harnais de test (07/12/2026) : une carrière de test (createBridge sans `partieJoueur`, ou `posteDirect: true`) prend
  // encore un poste libre de sélectionneur sans offre ; le jeu (partieJoueur) passe toujours par une candidature.
  const national=makeNational(run,ctx,nationalFacts,options.internationalCareer===true,peek,
   {posteDirect:options.posteDirect===undefined?options.partieJoueur!==true:options.posteDirect===true});
  // Avant-saison d'un sélectionneur seul (avant-saison.cjs) : les sélections suivent le jour du jeu.
  ctx.nativeNationalTo=date=>national.advanceTo(date);ctx.nativeNationalToward=date=>national.advanceToward(date);ctx.nativeNationalAvantSaison=()=>national.avantSaison();
  // Récap de fin de saison (season-recap.cjs) : même règle que « saison suivante » grisée (international-native.cjs),
  // pour une sélection dans l'intersaison du club (date ≥ jour du club : seul cas admis au chargement, initialize).
  // Une date restée avant le jour du club (état recomposé) garde le récap, comme main.
  ctx.nativeSaisonEnAttente=()=>national.attenteReouverture()&&peek("(S?.national?.career?.date??'')>=CDWorldCareer.calendarToday(S)");
  // Sans club (renvoi-manager.cjs) : réponses aux lettres du conseil et des clubs.
  const sansClubPermise=(command,payload)=>{ctx.nativeSansClub=[command,payload];try{return run("nativeSystems.domain('renvoiManager').permise(...nativeSansClub)")===true;}finally{delete ctx.nativeSansClub;}};
  // Conférence d'arrivée convoquée dès la création (28/12/2026) : carrières de la partie du joueur ; tests : `presseArrivee: true`.
  // CD_HARNAIS_PRESSE_ARRIVEE=0 (ci/suite-tmp.sh) : suites écrites avant la règle.
  const presseArrivee=()=>options.presseArrivee??(options.partieJoueur===true&&process.env.CD_HARNAIS_PRESSE_ARRIVEE!=='0');
  // Visages jeunes des moins de 20 ans (visages-jeunes.cjs, 02/01/2027) : carrières créées dans la partie du joueur ; marque
  // `visagesJeunes` sur la ligne de création. Tests : `visagesJeunes: true`.
  const jeunesVoulus=()=>(options.visagesJeunes??options.partieJoueur===true)&&process.env.CD_VISAGES_JEUNES!=='0';
  // Un visage par personne, du choix du club au staff (visages-personnes.cjs, 02/01/2027) : même porte ; marque `visagesUnis` sur la
  // ligne de création. Tests : `visagesUnis: true`.
  const unisVoulus=()=>(options.visagesUnis??options.partieJoueur===true)&&process.env.CD_VISAGES_UNIS!=='0'&&process.env.CD_VISAGES_CLUB!=='0';
  const conseilVisages=()=>JSON.parse(peek("JSON.stringify(typeof nativeClubDirections!=='undefined'?nativeClubDirections.boardPeople(S.club):[])"));
  const visagesStaff=()=>visagesPersonnes.assurer(peek("typeof S==='undefined'?null:S"),conseilVisages);
  // Lettres d'arrivée dans un club (courrier-arrivee.cjs, 02/01/2027) : partie du joueur, y compris une carrière déjà commencée (à son
  // prochain changement de club) ; marque `arriveeClub`. Tests : `arriveeClub: true`. CD_HARNAIS_ARRIVEE_CLUB=0 (ci/suite-tmp.sh) :
  // suites écrites avant la règle.
  const arriveeClub=()=>options.arriveeClub??(options.partieJoueur===true&&process.env.CD_HARNAIS_ARRIVEE_CLUB!=='0');
  // Lettre du prédécesseur à six voix (courrier-arrivee.cjs, 02/01/2027) : marque `voixPredecesseur` ; `voixPredecesseur: false` (tests) écrit comme avant.
  const voixPredecesseur=()=>options.voixPredecesseur!==false;
  const updatePressPolicy=()=>{ctx.nativeMandatoryPress=options.mandatoryPress===true&&!national.isNationalOnly();};
  try{if(options.dailyCalendar)run('nativeEnableDailyCalendar()');national.initialize(seed);updatePressPolicy();}
  catch(e){profileError=profilSecours.profilIllisible(e);run('S=null;');}
  let resumeCheckpoint=null;
  const captureResumeCheckpoint=()=>({profile:loadedProfile,replaySeed:seed,replayClock:clock,
   state:run('JSON.stringify(S)'),...JSON.parse(run('JSON.stringify({club:S.clubs[S.club].name,season:S.season,round:S.round??0})'))});
  if(loadedProfile&&!profileError&&peek('!!S')){
   const original=JSON.parse(loadedProfile.toString('utf8')).store['bdt-v1'];
   if(original!==run('JSON.stringify(S)'))resumeCheckpoint=captureResumeCheckpoint();
  }
  const exportResume=(state,replaySeed,replayClock)=>{
   const currentSeed=seed,currentClock=clock;
   seed=replaySeed;clock=replayClock;
   ctx.nativeResumeText=state;
   try{return run('JSON.stringify(createSaveDocument(JSON.parse(nativeResumeText)))');}
   finally{delete ctx.nativeResumeText;seed=currentSeed;clock=currentClock;}
  };
  // Copie de reprise de la carrière ouverte avant son remplacement. L'import compresse ce même texte pour
  // « bdt-before-import » et réutilise ainsi le document déjà créé.
  const protectCurrent=(reason,replaySeed=seed,replayClock=clock)=>{
   if(!peek('!!S')||!fs.existsSync(file))return null;
   const text=saveDocumentText();
   // Pendant un match, la copie décrit la carrière d'avant le coup d'envoi (celle du profil sur le disque).
   if(preMatch){replaySeed=preMatch.seed;replayClock=preMatch.clock;}
   profileSafety.checkpoint({profile:profileSafety.readProfile(file),replaySeed,replayClock,text,reason,...JSON.parse(run('JSON.stringify({club:S.clubs[S.club].name,season:S.season,round:S.round??0})'))});
   // Cette carrière est gardée en entier : sa sauvegarde précédente pourra être remplacée par celle de la suivante.
   secoursCouverts.add(profilSecours.identite(store['bdt-v1']));
   return text;
  };
  const legacyDatabase=JSON.parse(run('JSON.stringify(CDCommonRosters)')),packs=mediaPacks.createStore(dataDir,legacyDatabase,worldRegistry,pacificRegistry,japanRegistry,nationaleRegistry,champRegistry,pressIdentities.catalogue(JSON.parse(run('JSON.stringify(CDPressQuestionBank.journalists)'))),options.testVm===true&&options.venueRegistry?require('./venue-identities.cjs').catalogue(options.venueRegistry):null,Object.assign(()=>peek("({directions:S?.clubDirections?.clubs,people:S?.staffCareer?.people,firstDismissal:nativeClubDirections.firstDismissal})"),{nomsNationalite:()=>peek("S?.nomsNationaliteVersion===1")}));
  const creationKey=mode=>mode==='world-champ'?'identity-pack-champ-creation':mode==='world-nationale'?'identity-pack-nationale-creation':mode==='world-japan'?'identity-pack-japan-creation':mode==='world-pacific'?'identity-pack-pacific-creation':mode==='world'?'identity-pack-world-creation':'identity-pack-creation';
  const creation=(mode='common')=>store[creationKey(mode)]||'base';
  const edition=mode=>{if(mode==='common')return legacyDatabase.id;const e=worldEditions.forMode(mode);if(!e)throw Error('Édition de fichier invalide.');return e.id;};
  const compatiblePack=(id,databaseId)=>{const pack=packs.get(id);return pack?.meta.databaseId===databaseId?pack:null;};
  const currentEdition=()=>run("CDWorldCareer.edition(S)?.mode||'common'");
  // Programme de la semaine en vigueur (séances, risque de blessure, moral : calendar-planning.cjs weekEffects), lu par
  // trainWeek dans la VM (programme-semaine.cjs, entrainement-cible.cjs) pour le club du manager, seulement pour cette
  // saison et cette semaine. Fonction de la carrière seule, même calcul que la projection du calendrier (projectCalendar),
  // mais sans construire le modèle : le programme est posé au début de chaque commande qui peut modifier la carrière
  // (handleCommand, chaque jour d'une avance « Continuer »), jamais par la présentation. Avant le 30/11/2026, la
  // projection le posait : une semaine jouée sans affichage (jours d'une avance, simulations) s'entraînait sans lui, et
  // un simple snapshot changeait la suite de la carrière (blessures, progression, résultats).
  // Contexte du calendrier lu dans la VM : les champs du modèle Monde (world-model.cjs, avant-saison.cjs) dont
  // calendarContext, calendarPlanning et calendarMail ont besoin ; null hors carrière Monde.
  const PROGRAMME_CONTEXTE=`(()=>{if(typeof S==='undefined'||!S||typeof CDWorldCareer==='undefined'||!CDWorldCareer.active(S))return null;
   const W=CDWorldCareer,confirmed=S.worldMode.resultConfirmed?S.live:null,joues=new Set(S.history.map(r=>r.fixtureId));
   if(confirmed?.worldContext)joues.add(confirmed.worldContext.id);
   const id=x=>({id:x});
   let today=W.calendarToday(S);
   if(typeof CDPreseason!=='undefined'&&CDPreseason.pending(S))today=CDPreseason.pending(S).today;
   const calendar=S.worldMode.fixtures.filter(f=>f.homeId===S.club||f.awayId===S.club).map(f=>({id:f.id,week:f.week,date:f.date,home:id(f.homeId),away:id(f.awayId),played:joues.has(f.id),phase:f.phase,neutral:f.neutral}))
    .sort((a,b)=>a.date.localeCompare(b.date)||a.id.localeCompare(b.id));
   return {club:id(S.club),live:S.live&&!confirmed?true:null,calendar,meta:{mode:'world',season:S.season??null,week:S.round,calendarToday:today,date:W.matchFixture(S)?.date||null},...(typeof CDPreSaison!=='undefined'&&CDPreSaison.contexteManager(S)?{preSaison:CDPreSaison.contexteManager(S)}:{})};
  })()`;
  function programmeDeLaCarriere(){
   const model=peek('!!S')?JSON.parse(run('JSON.stringify('+PROGRAMME_CONTEXTE+')')):null;
   if(!model)return null;
   {const over=national.calendarOverride();if(over){if(over.today)model.meta.calendarToday=over.today;if(over.empty)model.calendar=[];}}
   const {fixtures,today,simulatedDates}=calendarContext(model);
   if(simulatedDates)return null;
   const stored=calendarState();
   const mail=today?calendarMail.observe(fixtures,stored.mail,{today,clubId:model.club.id,season:model.meta.season}):stored.mail;
   const semaine=calendarPlanning.project({...model,calendar:fixtures},stored.planning,today,{anchors:calendarMail.anchors(mail),vraisChoix:stored.vraisChoix}).week;
   return semaine?JSON.parse(JSON.stringify({...semaine,season:model.meta.season,round:model.meta.week})):null;
  }
  // Ancien comportement (avant le 30/11/2026), pour les tests seulement (testVm, ancienProgrammeSemaine) : programme posé
  // par la projection, jamais au début d'une commande. Sert à écrire un journal tel que l'ancien jeu l'écrivait (jours
  // d'un « Continuer » avec les séances d'une semaine passée), repris ensuite par le moteur actuel.
  const ancienProgramme=options.testVm===true&&options.ancienProgrammeSemaine===true;
  // Échec du calcul : aucun programme (semaine standard) dans le jeu ; erreur levée dans les tests (testVm).
  const lireProgrammeCourant=()=>{try{return programmeDeLaCarriere();}catch(error){if(options.testVm===true)throw error;return null;}};
  // Séances confiées à l'adjoint (responsabilites.cjs, delegation.seances) : sa semaine est posée une seule fois, quand la
  // semaine n'est pas encore composée ; les retouches du manager restent. Planning hors de la VM, comme « Suivre l'adjoint ».
  function semaineConfiee(refaire=false){
   if(!peek("!!S&&S.manager?.delegation?.seances===true&&!S.live&&S.phase!=='ended'"))return;
   const model=JSON.parse(run('JSON.stringify('+PROGRAMME_CONTEXTE+')'));
   if(!model)return;
   {const over=national.calendarOverride();if(over){if(over.today)model.meta.calendarToday=over.today;if(over.empty)model.calendar=[];}}
   const {fixtures,today,simulatedDates}=calendarContext(model);
   if(simulatedDates||!today)return;
   const stored=calendarState(),lundi=calendarPlanning.weekStart(today);
   const posee=stored.planning?.season===model.meta.season?stored.planning.weeks?.[lundi]:null;
   // Changer d'adjoint recompose la semaine que le staff avait posée.
   if(posee&&!(refaire&&posee.adjoint===true))return;
   const mail=calendarMail.observe(fixtures,stored.mail,{today,clubId:model.club.id,season:model.meta.season});
   let planning;
   // Semaine qui ne se compose plus (séance passée, jour de match) : l'adjoint reprend à la suivante.
   try{planning=calendarPlanning.followAssistant({...model,calendar:fixtures},stored.planning,{weekStart:lundi},today,{anchors:calendarMail.anchors(mail),trained:peek('S.trained===true'),staff:adjointChoisi(lundi)});}
   catch(error){return;}
   validateCalendarState({planning,mail:stored.mail});
   ctx.nativeCalendarState=JSON.parse(JSON.stringify(planning));
   try{run('S.calendarPlanning=nativeCalendarState;');}finally{delete ctx.nativeCalendarState;}
  }
  function adjointChoisi(lundi){
   const staff=adjointEntrainement().staff,lv=peek("typeof nativeResponsableNiveau==='function'?nativeResponsableNiveau('seances'):null");
   if(lv===null||lv===undefined)return staff;
   return {...staff,niveau:lv,brouillon:peek('nativeResponsableBrouillon('+JSON.stringify(String(lundi))+')')===true};
  }
  const poserProgrammeCourant=()=>{if(ancienProgramme)return;try{ctx.nativeProgrammeEffets=lireProgrammeCourant();}catch(error){ctx.nativeProgrammeEffets=null;throw error;}};
  // Le Bilan peut s'ouvrir après la clôture ou un import, quand le programme des commandes est périmé.
  ctx.nativeProgrammeBilan=()=>ancienProgramme?undefined:lireProgrammeCourant();
  // Adjoint retenu pour l'entraînement (calendar-planning.cjs chooseAssistant) : sa fiche pour l'écran (sans chiffre) et
  // ce dont sa semaine tient compte. Sans staff de carrière : le staff du club, sans nom.
  function adjointEntrainement(){
   const r=JSON.parse(run('JSON.stringify(nativeSystems.domain("weekProgram").releveAdjoint())'));
   const p=calendarPlanning.chooseAssistant(r.people,r.club,r.season);
   return {vue:p?{id:String(p.id),nom:p.name,role:p.roleLabel}:{id:null,nom:null,role:'Staff du club'},
    staff:{niveau:p?.level??60,fatigue:r.fatigue}};
  }
  function projectCalendar(model, operation){
   if(ancienProgramme)ctx.nativeProgrammeEffets=null;
   if(!model.club)return;
   const {fixtures,today,simulatedDates}=calendarContext(model);
   const stored=calendarState();
   const preSaison=JSON.parse(peek("JSON.stringify(typeof CDPreSaison!=='undefined'&&typeof S!=='undefined'&&S?CDPreSaison.contexteManager(S):null)"));
   const planningModel={...model,calendar:fixtures,...(preSaison?{preSaison}:{})};
   let planning=stored.planning,mail=stored.mail;
   if(today&&!simulatedDates){
    mail=calendarMail.observe(fixtures,mail,{today,clubId:model.club.id,season:model.meta.season});
   }
   if(operation?.command==='calendar_template'){
    if(!today||model.live)throw Error('La planification est indisponible.');
    planning=calendarPlanning.applyTemplate(planningModel,planning,operation.payload,today,{anchors:calendarMail.anchors(mail)});
   }else if(operation?.command==='calendar_session'){
    if(!today||model.live)throw Error('La planification est indisponible.');
    planning=calendarPlanning.swapSession(planningModel,planning,operation.payload,today,{anchors:calendarMail.anchors(mail),trained:model.meta?.trained===true});
   }else if(Object.hasOwn(CALENDAR_CAMPS,operation?.command??'')){
    if(!today||simulatedDates||model.live)throw Error('La planification est indisponible.');
    planning=calendarPlanning[CALENDAR_CAMPS[operation.command]](planningModel,planning,operation.payload,today,{anchors:calendarMail.anchors(mail),trained:model.meta?.trained===true,
     ...(operation.command==='calendar_follow_assistant'?{staff:adjointChoisi(operation.payload?.weekStart)}:{})});
   }else if(operation?.command==='meme_semaine'){
    // Séances de la semaine d'avant recopiées sur la semaine en cours quand c'est possible (sinon le calendrier reste tel quel).
    if(today&&!simulatedDates&&!model.live&&model.meta?.trained!==true){
     try{planning=calendarPlanning.copyWeek(planningModel,planning,{weekStart:calendarPlanning.weekStart(today)},today,{anchors:calendarMail.anchors(mail),trained:false});}catch(e){/* aucune séance à recopier */}
    }
   }else if(operation?.command==='calendar_mail_decide'){
    if(!today||simulatedDates||model.live)throw Error('La planification est indisponible.');
    const anchors=calendarMail.anchors(mail);
    const decision=calendarMail.decide(mail,operation.payload);
    mail=decision.state;
    if(decision.change&&operation.payload.choice==='recalibrate'){
     planning=calendarPlanning.reschedule(planningModel,planning,decision.change,today,{anchors});
    }
   }
   model.calendarPlanning={
    ...calendarPlanning.project(planningModel,planning,today,{anchors:calendarMail.anchors(mail),vraisChoix:stored.vraisChoix}),
    ...(fixtures===model.calendar ? {} : {fixtures}),simulatedDates
   };
   if(!leanModel&&!simulatedDates&&today&&peek('!!S')){
    // Bilan des séances faites (bilan-seance.cjs) : une phrase vraie, ou rien.
    const debut=new Date(Date.parse(today)-14*864e5).toISOString().slice(0,10),faites=(model.calendarPlanning.sessions||[]).filter(x=>x.date<today&&x.date>=debut);
    if(faites.length){
     ctx.nativeSeancesFaites=JSON.stringify(faites.map(x=>({id:x.id,date:x.date,kind:x.kind,q:calendarPlanning.qualitesCamp(x)})));
     try{const bilans=JSON.parse(run("JSON.stringify(nativeSystems.domain('bilanSeance').lire(S,JSON.parse(nativeSeancesFaites),"+JSON.stringify(today)+"))"));for(const x of faites)if(bilans[x.id])x.bilan=bilans[x.id];}
     finally{delete ctx.nativeSeancesFaites;}
    }
    const camps=calendarPlanning.vueCamps(planningModel,planning,today,{anchors:calendarMail.anchors(mail),trained:model.meta?.trained===true});
    if(camps)model.calendarPlanning.camps={...camps,adjoint:adjointEntrainement().vue};
    // Adjoint des stages et bilans de séance : ajoutés après le pack, présentés comme le reste.
    model.calendarPlanning=packs.projectExtra(model.calendarPlanning);
   }
   if(preSaison&&model.clubLife?.weekProgram)model.clubLife={...model.clubLife,weekProgram:calendarPlanning.joursPreSaison(planningModel,model.clubLife.weekProgram,model.calendarPlanning.sessions)};
   model.calendarMail=calendarMail.project(mail);
   // Programme de la semaine (séances) : posé par la carrière (programmeDeLaCarriere), jamais par la présentation.
   if(ancienProgramme){const semaine=model.calendarPlanning.week;ctx.nativeProgrammeEffets=semaine&&!simulatedDates?JSON.parse(JSON.stringify({...semaine,season:model.meta?.season,round:model.meta?.week})):null;}
   if(operation&&(JSON.stringify(mail)!==JSON.stringify(stored.mail)||JSON.stringify(planning)!==JSON.stringify(stored.planning))){
    validateCalendarState({planning,mail});
    ctx.nativeCalendarState=JSON.parse(JSON.stringify({planning,mail}));
    try{
     run('if(nativeCalendarState.planning)S.calendarPlanning=nativeCalendarState.planning;if(nativeCalendarState.mail)S.calendarMail=nativeCalendarState.mail;save();');
    }finally{delete ctx.nativeCalendarState;}
   }
  }
  function projectFranceCalendar(model){
   const calendar=JSON.parse(run('JSON.stringify(nativeFranceCalendar.project(S))'));
   if(!calendar)return;
   Object.assign(model.meta,calendar);
   if(model.next)Object.assign(model.next,{
    date:run('nativeFranceCalendar.date(S.season,S.franceMode.week)'),dateSimulated:true,
    kickoffLocal:'15:00',kickoffSource:'simulated-not-official',timezone:'Europe/Paris'
   });
   if(calendar.calendarCadence.resultConfirmed){
    const fixture=model.calendar.find(f=>f.week===model.meta.week&&!f.played);
    if(fixture&&model.live){fixture.score=model.live.score;fixture.played=true;}
    model.next=null;model.live=null;
   }
  }
  // VM projections contain state only; parse a fresh detached copy per reader.
  const projectionCache=new Map();let allowProjectionCache=false;
  const readProjection=(expression,text=false)=>{
   const source=text?expression:'JSON.stringify('+expression+')';
   if(!allowProjectionCache||options.cacheProjections===false)return JSON.parse(run(source));
   if(!projectionCache.has(source))projectionCache.set(source,run(source));
   return JSON.parse(projectionCache.get(source));
  };
  // Mémoire de la connaissance par domaine (voir projectKnowledge) ; en vérification (CD_VERIFIER_MEMO=1), tout est
  // reparcouru et comparé au texte mémorisé.
  const KNOWLEDGE_MEMO=['interclubMarket','staffCareer','coachNotebook','regenScouting','managerCareer','youthDevelopment'];
  const knowledgeMemo=new Map(),knowledgeMemoOn=memoDomains,knowledgeVerify=options.verifyMemo===true||process.env.CD_VERIFIER_MEMO==='1';
  // Joueurs de la carrière par identifiant (lus en place, jamais modifiés) : le visage de chaque ligne projetée vient d'eux.
  // Index bâti à la première ligne cherchée de la projection.
  const careerPlayers=()=>{let index=null;return id=>{
    if(!index){index=new Map();const S=peek("typeof S==='undefined'?null:S");
      // Visages jeunes : la génération qui se présente et les autres centres aussi (le visage posé dans la carrière, partout).
      const centres=S?.visagesJeunes===1?[S.academyIntake?.players,...(S.aiRoster?.academies??[]).map(a=>a?.players),...(S.nativeAcademy?.centers??[]).map(c=>c?.players)]:[];
      for(const list of [...(S?.clubs??[]).map(c=>c?.players),S?.economy?.freeAgents,S?.market,S?.development?.academy,...centres])
        for(const p of list??[])if(p&&typeof p.id==='string'&&!index.has(p.id))index.set(p.id,p);}
    return index.get(id);
  };};
  // Modèle réduit des simulations (harnais testVm, option leanModel) : la frontière de connaissance (portraits, fourchettes,
  // tendances, planification) n'est pas appliquée au modèle rendu, ni la présentation faite hors de la VM (carrière
  // internationale, staff, packs d'identité, préparation européenne). Le reste de la projection est gardé tel quel : le relevé
  // des décisions, le direct du match et les domaines de la vie du club remplissent des mémoires du moteur (budget,
  // dossier d'avant-match) que la suite de la carrière relit ; sans eux, elle diverge (mesures du 24/11/2026).
  const projectKnowledge=model=>{
   horodater(model);
   if(leanModel)return model;
   if(projectionState?.result===model&&projectionState.sections)return projectKnowledgeSections(model);
   // Cibles du carnet personnel (tous les joueurs du monde : identifiant, nom, poste, disponibilité) : elles ne
   // portent aucune note ni aucun potentiel et l'écran du carnet n'en lit que le nom. Les tenir hors des parcours
   // de portraits et de connaissance évite de leur greffer fiches de recrutement et fourchettes (~6 Mio de modèle
   // en carrière Monde, recalculés, comparés et recopiés par l'interface à chaque réponse). CD_CARNET_CIBLES=complet
   // rétablit l'ancien modèle.
   // Gros domaines de la vie du club (marché entre clubs, staff, carnet…) : leur version vue par le joueur (portraits,
   // fourchettes de connaissance) ne dépend que de leur texte projeté, de la frontière de connaissance et du mode.
   // Quand ces trois textes sont ceux de la réponse précédente, elle est reprise telle quelle au lieu d'être
   // reparcourue ; ces domaines sont mis de côté pendant le parcours du reste du modèle puis remis à leur place (même
   // ordre des clés). En vérification (CD_VERIFIER_MEMO=1), tout est reparcouru et comparé au texte mémorisé.
   const life=knowledgeMemoOn&&model?.clubLife&&typeof model.clubLife==='object'?model.clubLife:null;
   const visibilityText=run('JSON.stringify(nativeKnowledge.visibility(S))'),mode=String(model?.meta?.mode??'');
   const aside=new Map(),before=new Map();
   if(life)for(const key of KNOWLEDGE_MEMO){
    if(!Object.hasOwn(life,key))continue;
    const text=JSON.stringify(life[key]);if(text===undefined)continue;before.set(key,text);
    const hit=knowledgeMemo.get(key);
    if(!knowledgeVerify&&hit&&hit.before===text&&hit.visibility===visibilityText&&hit.mode===mode){aside.set(key,JSON.parse(hit.text));life[key]=null;}
   }
   if(!life)knowledgeMemo.clear();
   const notebook=process.env.CD_CARNET_CIBLES!=='complet'?model?.clubLife?.coachNotebook:null,targets=Array.isArray(notebook?.targets)?notebook.targets:null;
   if(targets)notebook.targets=[];
   try{
   // Portraits cohérents avec la carrure et l'origine (copie projetée seulement : la sauvegarde n'est pas touchée).
   if(process.env.CD_PORTRAIT_CARRURE!=='0')sub('portraits',()=>portraitLooks.apply(model,undefined,careerPlayers()));
   sub('knowledge',()=>knowledgeProjection.project(model,JSON.parse(visibilityText)));
   }finally{if(targets)notebook.targets=targets;for(const [key,value] of aside)life[key]=value;}
   for(const [key,text] of before){
    if(aside.has(key))continue;
    const after=JSON.stringify(life[key]),hit=knowledgeMemo.get(key);
    if(knowledgeVerify&&hit&&hit.before===text&&hit.visibility===visibilityText&&hit.mode===mode&&hit.text!==after)throw Error('Mémoire de connaissance périmée : '+key+'.');
    knowledgeMemo.set(key,{before:text,visibility:visibilityText,mode,text:after});
   }
   const trends=readProjection('Object.fromEntries((S?.clubs[S.club]?.players||[]).map(p=>[p.id,nativePotentialEvolution.project(S,p.id)]))');
   for(const p of model.squad||[])if(p.knowledge?.owned&&trends[p.id])p.potentialDevelopment=trends[p.id];
   model.managerPlanning=sub('planning',()=>managerPlanning.project(model));
   return model;
  };
  // Connaissance en mode « sections » (projection-sections.cjs) : mêmes étapes que projectKnowledge ; les sections
  // reprises sont des sentinelles que portraits et connaissance ne parcourent pas, puis la planification du manager lit
  // leur présentation mémorisée ; enfin le texte de chaque section est joint au modèle.
  const projectKnowledgeSections=model=>{
   const state=projectionState;projectionState=null;
   const notebook=process.env.CD_CARNET_CIBLES!=='complet'?model?.clubLife?.coachNotebook:null,targets=Array.isArray(notebook?.targets)?notebook.targets:null;
   if(targets)notebook.targets=[];
   try{
    if(process.env.CD_PORTRAIT_CARRURE!=='0')sub('portraits',()=>portraitLooks.apply(model,undefined,careerPlayers()));
    sub('knowledge',()=>knowledgeProjection.project(model,visibleOf(state.visibility)));
   }finally{if(targets)notebook.targets=targets;}
   const trends=readProjection('Object.fromEntries((S?.clubs[S.club]?.players||[]).map(p=>[p.id,nativePotentialEvolution.project(S,p.id)]))');
   for(const p of model.squad||[])if(p.knowledge?.owned&&trends[p.id])p.potentialDevelopment=trends[p.id];
   const keptPlanning=state.live?sectionMemo.keep('managerPlanning'):null;
   if(keptPlanning)model.managerPlanning=keptPlanning;
   else{sectionMemo.reveal(model);model.managerPlanning=sub('planning',()=>managerPlanning.project(model));sectionMemo.note('managerPlanning');}
   return sub('textes',()=>sectionMemo.finish(model));
  };
  // Une projection lit l'état sans le modifier : le dossier d'avant-match (feuille adverse
  // complète) y est calculé une seule fois puis partagé. Hors projection, chaque appel
  // recalcule comme avant. CD_ENGINE_MEMO=0 coupe ce partage (contrôle d'identité).
  const projectionMemo=process.env.CD_ENGINE_MEMO!=='0';
  if(projectionMemo)run(`{const original=matchDossier;let active=false,cached;let serial=0;globalThis.nativeProjectionMemo=on=>{active=on;cached=undefined;if(on)serial++;};globalThis.nativeProjectionActive=()=>active?serial:0;globalThis.nativeProjectionMemoBypass=fn=>{const was=active;active=false;try{return fn();}finally{active=was;}};matchDossier=function(){if(!active)return original();if(cached===undefined)cached=original();return cached;};}`);
  // Vie du club avec la mémoire par domaine ; si la mémoire elle-même échoue (hors vérification), calcul complet comme
  // avant : une réponse n'est jamais perdue à cause d'elle.
  const projectClubLife=()=>{
   try{return readProjection('nativeSystems.projectText(nativeCurrentSections())',true);}
   catch(error){if(ctx.nativeVerifyMemo)throw error;run('nativeSystems.clearMemo();nativeSectionsFresh=false;');return readProjection('nativeSystems.project()');}
  };
  // Palmarès connu dès le jour 1 (club-history.json) fusionné aux saisons archivées : club du manager et fiche club.
  // Écran Club > Histoire (histoire-club.cjs, docs/histoire-club-contrat.md) : salle des trophées et frise des saisons,
  // mémoire du club comprise (clubLife.memoireClub, memoire-club.cjs) ; noms de joueurs présentés comme le reste (pack).
  // Saison close, pas encore passée : son résultat (titres, finales, rang) compte déjà au palmarès, avec la forme d'une
  // saison archivée (le Monde ne l'archive qu'au passage). Lecture seule.
  const saisonClose=model=>model.meta?.phase==='ended'&&!model.live;
  const archivesAJour=model=>{
   if(!saisonClose(model))return model.archives;
   const annee=JSON.parse(run(`JSON.stringify((()=>{const w=S.worldMode,de=(o,k)=>Object.fromEntries(Object.entries(o||{}).map(([id,x])=>[id,x[k]]));return{season:S.season,champions:de(w.leagues,'champion'),finalists:de(w.leagues,'finalist'),europe:Object.fromEntries(Object.entries(w.europe||{}).map(([id,c])=>[id,{champion:c.champion,finalist:c.finalist}]))};})())`));
   const league=(model.leagues||[]).find(l=>l?.id===model.meta.leagueId);
   annee.standings=Array.isArray(league?.rows)?{[league.id]:league.rows.map(r=>r.id)}:{};
   return {...model.archives,seasons:[...(model.archives?.seasons||[]),annee]};
  };
  const attachHistoire=model=>{
   const id=model.club.id,league=(model.leagues||[]).find(l=>l?.id===model.meta.leagueId)??null;
   // Aucun rang tant que le championnat n'a pas commencé (ordre d'attente du classement).
   const commence=Array.isArray(league?.rows)&&league.rows.some(r=>r?.played>0);
   const h=histoireClub.build({palmares:model.club.palmares,history:clubCree.histoire(model.meta.clubCree,model.club.id,clubHistory[id]),archives:model.archives,memoire:model.clubLife?.memoireClub??null,clubId:id,season:model.meta.season,
    courante:typeof model.meta.leagueId==='string'?{leagueId:model.meta.leagueId,rang:commence&&Number.isSafeInteger(model.club.rank)&&model.club.rank>0?model.club.rank:null,nbClubs:Array.isArray(league?.rows)?league.rows.length:null,titre:league?.champion?.id===id,finale:league?.finalist?.id===id,terminee:saisonClose(model)}:null,
    identities:model.meta.competitionIdentities||{}});
   for(const s of h.saisons){if(s.capitaine)s.capitaine=packs.projectExtra(s.capitaine);if(s.marqueur)s.marqueur=packs.projectExtra(s.marqueur);}
   return h;
  };
  // Écran Club > Histoire > Records (records-club.cjs, docs/records-club-contrat.md) : relevé de la carrière
  // (clubLife.recordsClubReleve) et records d'avant carrière ; recalculé seulement quand le relevé change.
  let recordsMemo=null;
  const attachRecords=model=>{
   const releve=model.clubLife?.recordsClubReleve??null;
   if(!releve)return;
   const pretes=[...(model.clubLife?.memoireJoueurs?.pretes??[]),...(model.clubLife?.memoireJoueurs?.centre??[])];
   const cle=JSON.stringify([releve,pretes]);
   if(recordsMemo?.cle!==cle){
    const nomClub=id=>{try{return JSON.parse(run(`JSON.stringify(S.clubs?.[${Number(id)}]?.name??null)`));}catch{return null;}};
    recordsMemo={cle,valeur:JSON.stringify(recordsClub.build({releve,nomClub,pretes}))};
   }
   const valeur=JSON.parse(recordsMemo.valeur);
   if(valeur)model.recordsClub=packs.projectExtra(valeur);
  };
  // Écrans Club > Histoire > Légendes et Anciens et recrues (legendes-club.cjs, devenus-club.cjs ; docs/legendes-contrat.md,
  // docs/devenus-contrat.md) : mémoire des joueurs (clubLife.memoireJoueurs), totaux de carrière (recordsClubReleve),
  // capitaines (memoireClub) et titres des saisons archivées ; recalculés seulement quand ces entrées changent. Portraits et
  // noms présentés comme le reste du modèle.
  let memoireJoueursMemo=null;
  const attachMemoireJoueurs=model=>{
   const releve=model.clubLife?.memoireJoueurs??null;
   if(!releve)return;
   const id=releve.club,titres=new Map();
   for(const l of clubPalmares.fromArchives(model.archives,id))if(l.kind==='titre'&&Number.isSafeInteger(l.year))titres.set(l.year-2026,(titres.get(l.year-2026)??0)+1);
   const records=model.clubLife?.recordsClubReleve??null,memoire=model.clubLife?.memoireClub??null;
   const feuille=Array.isArray(model.lineup)?model.lineup:[];
   const cle=JSON.stringify([releve,records,memoire?.saisons??null,[...titres],feuille]);
   if(memoireJoueursMemo?.cle!==cle){
    let noms=[];try{noms=JSON.parse(run('JSON.stringify((S.clubs||[]).map(c=>c?.name??null))'));}catch{noms=[];}
    const nomClub=i=>Number.isSafeInteger(i)?noms[i]??null:null;
    const nation=pid=>{try{return nationalFacts.origin(pid)??null;}catch{return null;}};
    const sortie={legendes:legendesClub.build({releve,records,memoire,titres,nation,nomClub,feuille}),devenus:devenusClub.build({releve,nomClub}),parcours:parcoursJoueur.build({releve,memoire,titres})};
    // Visages : même calcul que les joueurs du modèle (portrait-looks.cjs) ; clés nom/poste (comme les records) pour que la
    // connaissance des joueurs ne greffe rien sur ces lignes d'histoire (Niveau déjà réduit à ce que sait le staff).
    const upgrade=/^world/.test(String(model.meta?.mode??''));
    const visages=o=>{if(!o||typeof o!=='object')return;if(Array.isArray(o)){o.forEach(visages);return;}
     if(typeof o.id==='string'&&typeof o.poste==='string'&&typeof o.nom==='string'){const p={id:o.id,name:o.nom,pos:o.poste,age:Number.isFinite(o.age)?o.age:25,...(o.appearanceId?{appearanceId:o.appearanceId}:{}),...(o.appearanceBankVersion?{appearanceBankVersion:o.appearanceBankVersion}:{})};
      portraitLooks.patch(p,upgrade);for(const k of ['appearanceId','appearanceBuild','appearanceBankVersion'])if(p[k]!==undefined)o[k]=p[k];}
     for(const v of Object.values(o))if(v&&typeof v==='object')visages(v);};
    visages(sortie);
    memoireJoueursMemo={cle,valeur:JSON.stringify(sortie)};
   }
   const valeur=JSON.parse(memoireJoueursMemo.valeur);
   if(valeur.legendes)model.legendesClub=packs.projectExtra(valeur.legendes);
   if(valeur.devenus)model.devenusClub=packs.projectExtra(valeur.devenus);
   // Parcours des joueurs du club (fiche joueur, onglet Parcours) : seulement les joueurs qui ont des faits.
   if(valeur.parcours)model.parcoursClub=valeur.parcours;
  };
  // Soirée de fin de saison : cap du président et « Ce qui t'attend » (ce-qui-attend.cjs), d'après les sections déjà présentées.
  const attachSoiree=model=>{
   const recap=model.seasonRecap;if(!recap?.soiree)return;
   model.seasonRecap={...recap,soiree:{...recap.soiree,cap:model.clubLife?.capPresident??null,attend:ceQuiAttend.build(recap,model.recordsClub)}};
  };
  const attachPalmares=model=>{if(model?.club&&model.meta?.mode==='world'&&Number.isSafeInteger(model.club.id)){model.club.palmares=clubPalmares.build({history:clubCree.histoire(model.meta.clubCree,model.club.id,clubHistory[model.club.id]),archives:archivesAJour(model),clubId:model.club.id,clubName:model.club.name});model.histoireClub=attachHistoire(model);}if(model?.meta?.mode==='world'){attachRecords(model);attachMemoireJoueurs(model);attachSoiree(model);}if(model?.club&&model.meta?.hasCareer)model.gabi=gabiRepliques.choisir(model);if(model?.meta?.mode==='world')model.frise=friseSaison.build(model);if(model?.meta?.mode==='world')model.enjeu=enjeuMatch.build(model);if(model?.club&&model.meta?.mode==='world'){model.precedemment=precedemment.contenu(model,(()=>{try{return JSON.parse(run('JSON.stringify(S.live&&S.live.finished?{pair:S.live.pair,score:S.live.score,tries:S.live.tries}:null)'));}catch(e){return null;}})());model.ceSoir=ceSoir.contenu(model);}
   // Mots qui tournent d'un match à l'autre, sur le modèle rendu seulement (31/12/2026).
   if(model?.club&&model.meta?.mode==='world'){causeriesVariete.varier(model,l=>JSON.parse(run('JSON.stringify('+JSON.stringify(l)+'.map(t=>accordTexte(t)))')));motGabiVariete.varier(model);}return model;};
  // Réactivité (lot 19) : sections lourdes du modèle reprises d'une réponse à l'autre (projection-sections.cjs) et
  // versions des sections de la carrière à la place de leur texte pour la mémoire des domaines (state-versions.cjs).
  // CD_SECTIONS_PROJECTION=0 (ou projectionSections:false, ou sans mémoire des domaines) : projection complète d'avant.
  // CD_VERIFIER_PROJECTION=1 (ou verifyProjection:true, tests) : aucune section n'est reprise ; chaque section qui
  // l'aurait été est recalculée et comparée à la mémoire, et toutes les sections de la carrière sont relues pour
  // vérifier les déclarations de state-versions.cjs.
  const sectionsOn=memoDomains&&options.projectionSections!==false&&process.env.CD_SECTIONS_PROJECTION!=='0';
  const verifyProjection=options.verifyProjection===true||process.env.CD_VERIFIER_PROJECTION==='1';
  const sectionMemo=projectionSections.createSectionMemo();
  if(sectionsOn){run(stateVersions.SOURCE,'native-state-versions');run(projectionSections.CATALOGUE_SOURCE,'native-catalogue-sections');}
  const memoDomainKeys=sectionsOn?JSON.parse(run('JSON.stringify(nativeSystems.memoDomains())')):[];
  // Direct du match (tick, pause, consignes, remplacements, causeries pendant la rencontre) : seul l'état utile au
  // direct est recalculé ; les grands domaines de la vie du club (marché, staff, carnet, centre…) et la carrière
  // internationale gardent leur présentation de la dernière réponse complète jusqu'au coup de sifflet final ou à la
  // première commande hors du direct. Les sections lourdes de la carrière touchées pendant le direct sont relues à
  // la projection complète suivante.
  const LIVE_COMMANDS=new Set(['tick','pause','set_tactics','set_penalty_policy','set_consignes','appliquer_staff','set_role_direct','cri','substitute','file_arret','finisseurs_direct','match_talk_decide','match_talk_continue','match_incident_choice']);
  // Sélectionneur sans club : coup d'envoi le jour de son match, puis commandes de ce direct (bulle, selection-direct.cjs).
  const directSeul=command=>command==='begin_match'?!!national.directDuJour():
   (command==='delegate'||command==='finish_round'||LIVE_COMMANDS.has(command))&&run("typeof CDSelectionDirect!=='undefined'&&CDSelectionDirect.actif()");
  let projectionState=null,versionsSynced=false;
  // Versions des sections de la carrière pour cette projection (state-versions.cjs), avant toute lecture mémorisée.
  const refreshVersions=operation=>{
   const command=operation?.command??'snapshot',declared=stateVersions.untouched(command,operation?.payload),live=projectionState.live;
   if(live)run('nativeStateVersions.markDirty('+JSON.stringify(stateVersions.HEAVY.filter(key=>!declared.includes(key)))+')');
   // Décision sur un joueur du club (state-versions.cjs, OWN_CLUB) : seul le club du manager est relu dans `clubs`.
   const own=!live&&stateVersions.ownClubOnly(command,operation?.payload)?['clubs']:[];
   run('nativeStateVersions.refresh('+JSON.stringify(live?stateVersions.HEAVY:declared)+','+(verifyProjection&&!live)+','+JSON.stringify(own)+')');
   versionsSynced=true;
  };
  // Frontière de connaissance (~6 Mo) : relue une fois par texte (même chaîne = même carte, jamais modifiée).
  let visibleText=null,visibleMap=null;
  const visibleOf=text=>{if(text!==visibleText){visibleMap=JSON.parse(text);visibleText=text;}return visibleMap;};
  // Début d'une projection par sections : réglages globaux de la présentation (mode, frontière de connaissance…).
  // La frontière (~6 Mo) entre dans les réglages globaux par un numéro, changé seulement quand son texte change (même
  // chaîne reprise de la mémoire : comparaison immédiate) : ni jointure ni comparaison de 6 Mo à chaque réponse.
  let globalVisibility=null,globalVisibilityId=0;
  const beginSections=m=>{
   const visibility=run('nativeStateVersions.memoText("visibility",state=>nativeKnowledge.visibility(state))');
   if(visibility!==globalVisibility){globalVisibility=visibility;globalVisibilityId++;}
   sectionMemo.begin({globals:[String(m.meta?.mode??''),String(m.meta?.database?.id??''),'frontiere#'+globalVisibilityId,process.env.CD_PORTRAIT_CARRURE!=='0',process.env.CD_CARNET_CIBLES??'',creation(),creation('world'),creation('world-pacific'),creation('world-japan'),creation('world-nationale'),creation('world-champ')].join('\u0001'),bypass:projectionState.bypass,verify:verifyProjection});
   projectionState.visibility=visibility;
  };
  // Décisions du manager (decisions.cjs) : fonction de la carrière seule, reprises tant que les parties lues n'ont pas
  // changé (relevé fin, state-versions.cjs). Le dossier d'avant-match, partagé pendant une projection, est recalculé
  // dans le relevé pour que ses lectures y soient notées. En vérification, recalculées et comparées.
  // Mémoire périmée : calcul direct, relevé fait après la réponse (flushStep, warmPending).
  const DECISIONS_MEMO=projectionMemo?'nativeStateVersions.memoTextLater("decisions",()=>nativeProjectionMemoBypass(()=>nativeDecisions()),nativeDecisionParts.stringify)':'nativeStateVersions.memoTextLater("decisions",()=>nativeDecisions(),nativeDecisionParts.stringify)';
  // Décisions par sections (clé de premier niveau de decisions) : chacune est reprise telle que présentée à la réponse
  // précédente quand son texte brut et les réglages globaux sont les mêmes (projection-sections.cjs) ; les rapports
  // d'observation, joints à `recruitment`, font partie de son entrée. Pendant le direct, `development` garde sa
  // présentation de la dernière réponse complète.
  // Texte des décisions assemblé clé par clé (même texte que JSON.stringify pour un objet simple sans toJSON) : ses
  // parties sont gardées avec lui, sans relire le texte.
  if(sectionsOn)run(`globalThis.nativeDecisionParts=(()=>{let last,parts=null;
   const split=d=>d&&typeof d==='object'&&!Array.isArray(d)&&Object.getPrototypeOf(d)===Object.prototype&&typeof d.toJSON!=='function'?Object.keys(d).map(k=>[k,JSON.stringify(d[k])]).filter(x=>x[1]!==undefined):null;
   const out=text=>{if(text!==last){const d=JSON.parse(text);parts=split(d)??(d===null?null:[[null,text]]);last=text;}return parts;};
   out.stringify=d=>{const list=split(d);if(!list)return JSON.stringify(d);const text='{'+list.map(([k,t])=>JSON.stringify(k)+':'+t).join(',')+'}';last=text;parts=list;return text;};
   return out;})();`);
  const projectDecisionSections=()=>{
   const parts=run('nativeDecisionParts('+DECISIONS_MEMO+')');
   if(!warmPending&&peek('nativeStateVersions.hasLater()'))warmPending=true;
   if(parts===null)return null;
   if(parts.length===1&&parts[0][0]===null)return JSON.parse(parts[0][1]);
   const out={};
   for(const [key,text] of parts){
    const path='decisions.'+key;
    if(key==='development'&&projectionState.live){out[key]=JSON.parse(text);liveSection(out,key,path);continue;}
    if(key==='recruitment'&&text.charCodeAt(0)===123){
     const reports=sub('reports',()=>run('nativeStateVersions.memoText("reports",state=>nativeKnowledge.reports(state))'));
     const kept=sectionMemo.take(path,[text,reports]);
     if(kept){out[key]=kept;continue;}
     const value=JSON.parse(text);value.reports.push(...JSON.parse(reports));out[key]=value;continue;
    }
    out[key]=sectionMemo.take(path,text)||JSON.parse(text);
   }
   return out;
  };
  // Carrière internationale (international-native.cjs, projectCareer) : reprise tant que ses entrées sont les mêmes
  // (carrière internationale, effectifs vus par les sélections, club, phase, absents de la tournée d'été). En
  // vérification, recalculée et comparée.
  // Sa présentation (section `international` du modèle) est elle-même reprise quand son texte brut et les réglages
  // globaux sont ceux de la réponse précédente (projection-sections.cjs) ; `nationalRaw` note qu'elle est suivie ainsi.
  let nationalMemo=null,nationalRaw=null;
  // La réputation du manager (confiance, classement, parole donnée à la presse) et les chances des postes s'ajoutent à la
  // section après ce calcul (international-native.cjs) : la présentation reprise doit aussi en dépendre.
  const nationalKey=text=>[text,run("typeof managerMobilityProfile==='function'&&S&&Number.isInteger(S.club)?managerMobilityProfile():null")];
  const memoNational=compute=>{
   const roster=run('nativeStateVersions.memoText("roster",()=>nativeInternationalRoster())');
   const inputs=run(`JSON.stringify([S?.national??null,S?.club??null,S?.phase??null,S?.manager?.delegation?.feuille??null,(()=>{try{return typeof CDReprise!=='undefined'?CDReprise.absentees(S):null}catch(e){return 'indisponible'}})(),S?.preseason?.today??null])`);
   // Niveau des convoqués (lignes de la fiche de leur club, international-native.cjs) : leurs qualités changent sans changer
   // l'effectif lu ; relues pour les mêmes convoqués et comparées.
   const hit=nationalMemo&&nationalMemo.roster===roster&&nationalMemo.inputs===inputs&&nationalMemo.niveaux===national.lignesNiveauTexte(nationalMemo.convoques)?nationalMemo:null;
   if(hit&&!verifyProjection){nationalRaw=hit.text;return {...hit.out,international:sectionMemo.take('international',nationalKey(hit.text))||JSON.parse(hit.text)};}
   const out=compute(),text=JSON.stringify(out.international);
   if(hit&&text!==hit.text)throw Error('Mémoire de projection périmée : international.');
   nationalMemo={roster,inputs,convoques:out.convoques,niveaux:out.niveaux,text,out:{date:out.date,current:out.current,managedClub:out.managedClub}};
   if(text!==undefined){nationalRaw=text;const kept=sectionMemo.take('international',nationalKey(text));if(kept)return {...out,international:kept};}
   return out;
  };
  // Catalogues de création (projection-sections.cjs, CATALOGUES) : repris tels que présentés à la réponse précédente
  // quand leur jeton (même catalogue mémorisé dans la VM) et les réglages globaux n'ont pas changé ; sinon relus.
  const carryCatalogues=(m,tokens)=>{
   for(const [key,token] of Object.entries(tokens)){
    const kept=projectionState?sectionMemo.take('meta.'+key,token):null;
    m.meta[key]=kept||JSON.parse(run('nativeCatalogueSections.text('+JSON.stringify(key)+')'));
   }
  };
  // Direct du match : sections gardées telles que présentées à la dernière réponse complète (sinon recalculées et notées).
  const liveSection=(container,key,path)=>{
   if(!projectionState||!container||typeof container!=='object'||!Object.hasOwn(container,key))return;
   const kept=projectionState.live?sectionMemo.keep(path):null;
   if(kept)container[key]=kept;else sectionMemo.note(path);
  };
  // Parties de la vie du club lues par une autre étape avant la présentation finale (reprise impossible : la
  // sentinelle serait lue à leur place) : presse (répliques de Gabi), compétition personnalisée (nom du championnat),
  // mémoire du club (frise de Club > Histoire, attachHistoire), liste européenne validée (epcrPreparation.project), programme
  // de la semaine (séances de pré-saison ajoutées par projectCalendar, joursPreSaison), cap du président (soirée de fin de
  // saison, attachSoiree).
  // Les autres parties, mémorisables ou non, sont reprises quand leur texte brut et les réglages globaux sont les mêmes.
  const LIFE_READ_EARLY=new Set(['press','customCompetition','memoireClub','recordsClubReleve','memoireJoueurs','listeEurope','weekProgram','capPresident']);
  const projectLifeSections=(m,operation)=>{
   const live=projectionState.live;
   const staffKey=JSON.stringify(m.meta?.catalogue??null)+'\u0001'+JSON.stringify(m.meta?.database??null);
   let skip=null;
   if(live){skip=memoDomainKeys.filter(key=>!LIFE_READ_EARLY.has(key)&&sectionMemo.available('clubLife.'+key));if(!sectionMemo.available('staff'))skip=skip.filter(key=>key!=='staffCareer');}
   const parts=run('nativeSystems.projectParts(nativeStateVersions.current(),'+(skip?'new Set('+JSON.stringify(skip)+')':'null')+')');
   const life={};
   for(const [key,text] of parts){
    const path='clubLife.'+key;
    if(text===null){life[key]=sectionMemo.keep(path);if(key==='staffCareer')projectionState.staff=sectionMemo.keep('staff');continue;}
    if(key==='staffCareer'&&memoDomainKeys.includes(key)){const [career,team]=sectionMemo.takeAll([[path,text],['staff',[text,staffKey]]]);life[key]=career||JSON.parse(text);projectionState.staff=team;continue;}
    life[key]=(!LIFE_READ_EARLY.has(key)&&sectionMemo.take(path,text))||JSON.parse(text);
   }
   return life;
  };
  const snapshotRaw=(operation,bypass=true)=>{
   if(sectionsOn&&!bypass)sectionMemo.abort();
   const attempt=allow=>{if(!projectionMemo)return attachPalmares(snapshotProjection(operation,allow));peek('nativeProjectionMemo(true)');try{return attachPalmares(snapshotProjection(operation,allow));}finally{peek('nativeProjectionMemo(false)');}};
   try{return attempt(bypass);}
   catch(error){
    // Pack d'identité dont les remplacements de noms ont changé : projection refaite sans reprise de section.
    if(error?.code!==projectionSections.RETRY)throw error;
    sectionMemo.abort();return attempt(false);
   }
  };
  // Match de la sélection dirigée : posé après le pack d'identités, présenté comme le reste.
  const presenterSelection=model=>{
   if(!model.meta?.selectionDirect)return;
   for(const key of ['next','live','squad'])if(model[key])model[key]=packs.projectExtra(model[key]);
   if(model.clubLife?.avantMatch)model.clubLife.avantMatch=packs.projectExtra(model.clubLife.avantMatch);
  };
  // Entrée/sortie de la bulle du direct de la sélection (selection-direct.cjs) pour la projection du direct : fonctions nommées,
  // sans littéral dans la ligne de snapshotProjection (tests/textes-jeu-base.cjs lit les littéraux par parité de guillemets).
  const bulleEntrer=()=>run('CDSelectionDirect.entrer()'),bulleSortir=()=>run('CDSelectionDirect.sortir()');
  const snapshotProjection=(operation,bypass=true)=>{updatePressPolicy();projectionState=null;const [m,catalogueTokens]=sub('model',()=>sectionsOn?JSON.parse(run('nativeCatalogueSections.read()')):[readProjection('nativeModel()'),null]);if(sectionsOn&&peek('!!S'))projectionState={sections:true,bypass,live:!!operation&&LIVE_COMMANDS.has(operation.command)&&(!!m.live&&!m.live.finished||peek("typeof CDSelectionDirect!=='undefined'&&CDSelectionDirect.actif()"))&&!(operation.command==='match_talk_continue'&&operation.payload?.phase==='post'),staff:null,result:null};if(projectionState){sub('versions',()=>refreshVersions(operation));sub('visibility',()=>beginSections(m));}if(catalogueTokens)sub('catalogues',()=>carryCatalogues(m,catalogueTokens));sub('france',()=>projectFranceCalendar(m));if(projectionState)m.decisions=sub('decisions',()=>projectDecisionSections());else{m.decisions=sub('decisions',()=>readProjection('nativeDecisions()'));if(m.decisions?.recruitment)sub('reports',()=>m.decisions.recruitment.reports.push(...readProjection('nativeKnowledge.reports(S)')));}if(projectionState){try{m.clubLife=sub('clubLife',()=>projectLifeSections(m,operation));}catch(error){if(ctx.nativeVerifyMemo||verifyProjection)throw error;/* Repli : calcul complet comme avant (la mémoire ne fait jamais perdre une réponse). */sectionMemo.abort();projectionState=null;run('nativeSystems.clearMemo();nativeStateVersions.reset();');m.decisions=readProjection('nativeDecisions()');if(m.decisions?.recruitment)m.decisions.recruitment.reports.push(...readProjection('nativeKnowledge.reports(S)'));m.clubLife=readProjection('nativeSystems.project()');}}else m.clubLife=sub('clubLife',()=>memoDomains?projectClubLife():readProjection('nativeSystems.project()'));
   const keptInternational=projectionState?.live?sectionMemo.keep('international'):null;if(leanModel){}else if(keptInternational)m.international=keptInternational;else{nationalRaw=null;sub('national',()=>national.project(m,projectionState?{roster:()=>JSON.parse(run('nativeStateVersions.memoText("roster",()=>nativeInternationalRoster())')),memo:memoNational}:{}));if(projectionState&&m.international!==undefined&&nationalRaw===null)sectionMemo.note('international');}m.meta.profileError=profileError;m.meta.legacyPurgeNotice=legacyPurgeNotice;m.meta.matchResumeNotice=matchResumeNotice;m.meta.legacyModes=legacyModes;m.meta.recoveryRequired=!!profileError;m.meta.recoveryBackup=recoveryBackup;if(profileError&&recoveryCause)m.meta.recoveryCause=recoveryCause;m.meta.previousSave=previousSave();m.meta.profileSafety=profileSafety.project();if(journal)m.meta.autosave=autosaveMeta();m.meta.academyGroupPolicy=peek('S?.academyGroupPolicy??0');m.meta.repriseCreation=JSON.parse(run('JSON.stringify(CDReprise.creation())'));m.meta.careerVariation=JSON.parse(peek('JSON.stringify(S?.careerVariation??null)'));const result=leanModel?m:sub('packs',()=>packs.project(sub('staff',()=>projectionState?.staff?{...m,staff:projectionState.staff}:staff.project(m)),JSON.parse(peek('JSON.stringify(S?.identityPack||null)')),creation(),creation('world'),creation('world-pacific'),creation('world-japan'),creation('world-nationale'),creation('world-champ'),projectionState?{nested:modelDelta.NESTED,carriedOf:sectionMemo.carriedOf,recordCarried:sectionMemo.recordCarried,signature:sectionMemo.packSignature}:null,JSON.parse(peek('JSON.stringify(S?.clubCree?{cree:S.clubCree,origine:(({name,stadium})=>({name,stadium}))(CDWorldCareer.edition(S).registry.clubs[S.clubCree.clubId])}:null)'))));if(projectionState)projectionState.result=result;if(!(leanModel))sub('presentation',()=>staff.applyCareerPresentation(result,peek("typeof S==='undefined'?null:S"),conseilVisages));const custom=result.clubLife?.customCompetition;if(custom&&result.leagues?.length===1){result.leagues[0].name=custom.name;result.leagues[0].notice=custom.notice;}if(!(leanModel))result.epcrPreparation=sub('coupes',()=>packs.projectExtra(epcrPreparation.project(result)));if(!(leanModel))result.tirages=sub('tirages',()=>packs.projectExtra(tiragesProjection.project(result,JSON.parse(peek("JSON.stringify(typeof S!=='undefined'&&S&&typeof CDWorldCareer!=='undefined'&&typeof CDWorldCareer.tirageEurope==='function'?CDWorldCareer.tirageEurope(S):null)")))));sub('calendar',()=>projectCalendar(result,operation));/* Direct de la sélection dirigée (international-native.cjs, directProjection) : rencontre du jour, direct de la bulle, cadence. */const bulle=!leanModel&&peek('!!S')&&sub('selection',()=>{national.directProjection(result,{international:()=>sectionMemo.kept('international')?sectionMemo.finalCopy('international'):result.international,remplace:path=>sectionMemo.release(path)});/* Match de la sélection : posé après le pack d'identités, présenté comme le reste. */presenterSelection(result);return peek("CDSelectionDirect.actif()");});if(matchHighlights&&result.live){/* Présentation seule : si la projection échoue, le match reste jouable dans le direct d'origine et la raison est jointe. */if(bulle)bulleEntrer();try{result.live.direct=sub('direct',()=>packs.projectExtra(matchDirect.project(result,matchHighlights,matchDirectReader,{choregraphe:matchChoreography})));}catch(error){result.live.directError=String(error?.message||error);}finally{if(bulle)bulleSortir();}}return result;};
  // Raw models stay private; every protocol path still applies the final
  // knowledge boundary after attaching receipts, previews or export metadata.
  const snapshot=operation=>{const m=snapshotRaw(operation);continuePlan(m);return projectKnowledge(m);};
  const backup=path.join(dataDir,'donnees-precedentes.json');
  let committedFiles='';
  // Texte de la dernière sauvegarde publiée tant que la carrière en mémoire n'a pas changé depuis ;
  // null sinon (démarrage, annulation d'origine inconnue, récupération). CD_VERIFIER_COPIE=1 (tests)
  // recalcule l'état pour vérifier cette égalité à chaque commande.
  let cleanSave=null,lastFlushMs=0;
  const verifyCleanCopy=options.verifyCleanCopy===true||process.env.CD_VERIFIER_COPIE==='1';
  const copyStore=source=>{const out={};for(const key of Object.keys(source)){const value=source[key];if(typeof value==='string'){out[key]=value;continue;}const text=JSON.stringify(value);if(text!==undefined)out[key]=JSON.parse(text);}return out;};
  const sameStore=(a,b)=>{const keys=Object.keys(a);if(keys.length!==Object.keys(b).length)return false;for(const key of keys)if(!Object.hasOwn(b,key)||(typeof a[key]==='string'?a[key]!==b[key]:JSON.stringify(a[key])!==JSON.stringify(b[key])))return false;return true;};
  const profileFilesVersion=()=>{
   try{
    const entries=[file,backup].map(target=>fs.lstatSync(target,{bigint:true}));
    if(entries.some(entry=>!entry.isFile()))return '';
    return entries.map(entry=>[entry.dev,entry.ino,entry.size,entry.mtimeNs,entry.ctimeNs].join(':')).join('|');
   }catch{return '';}
  };
  // Encodage JSON du profil, avec compression de l'ancienne copie brute avant import si elle est présente.
  // Chaque valeur du magasin (la carrière fait ~22 Mo) n'est réencodée que si elle a changé. Le texte est rendu en
  // morceaux, écrits l'un après l'autre : ni la carrière encodée ni le profil complet (~40 Mo chacun, en double octet)
  // ne sont assemblés en mémoire à chaque écriture.
  const storeEncoding=new Map(),sectionEscapes=new Map();
  // Encodage JSON (chaîne dans la chaîne) de la carrière à partir de ses sections : l'échappement d'un texte
  // se fait caractère par caractère et les coupures tombent sur des virgules, donc la concaténation des
  // sections encodées est exactement JSON.stringify(texte complet).
  const encodeSections=sections=>{
   const chunks=['"{'];
   for(const key of sections.keys){
    const text=sections.texts.get(key);let hit=sectionEscapes.get(key);
    if(!hit||hit.text!==text){hit={text,escaped:JSON.stringify(JSON.stringify(key)+':'+text).slice(1,-1)};sectionEscapes.set(key,hit);}
    if(chunks.length>1)chunks.push(',');
    chunks.push(hit.escaped);
   }
   for(const key of [...sectionEscapes.keys()])if(!sections.texts.has(key))sectionEscapes.delete(key);
   chunks.push('}"');
   return chunks;
  };
  const profileChunks=()=>{
   const chunks=['{"protocol":1,"seed":'+JSON.stringify(seed)+',"clock":'+JSON.stringify(clock)+',"store":{'];let first=true;
   for(const key of Object.keys(store)){
    const value=store[key];let encoded;
    if(typeof value==='string'){
     const cached=storeEncoding.get(key);
     if(cached&&cached.value===value)encoded=cached.encoded;
     else{
      const sections=key==='bdt-v1'?ctx.nativeSaveSections:null;
      // Migration au moment de publier le profil : la valeur d'origine reste disponible pour un retour arrière.
      const written=key==='bdt-before-import'?ctx.compressBeforeImportText(value):value;
      encoded=sections&&sections.whole===value?encodeSections(sections):[JSON.stringify(written)];
      if(ctx.nativeVerifySections&&encoded.join('')!==JSON.stringify(written))throw Error('Encodage par sections différent du texte complet.');
      storeEncoding.set(key,{value,encoded});
     }
    }else{const text=JSON.stringify(value);encoded=text===undefined?undefined:[text];}
    if(encoded===undefined)continue;
    chunks.push((first?'':',')+JSON.stringify(key)+':');first=false;
    for(const chunk of encoded)chunks.push(chunk);
   }
   for(const key of storeEncoding.keys())if(!Object.hasOwn(store,key)||typeof store[key]!=='string')storeEncoding.delete(key);
   chunks.push('}}');
   return chunks;
  };
  // Copie de secours du fichier courant : un lien physique vers le fichier déjà écrit (et forcé sur
  // disque) remplace la relecture et la réécriture de ~25 Mo ; le renommage atomique qui suit est
  // inchangé, si bien que la copie garde seule l'ancien contenu. Sans lien possible (FAT, partage
  // réseau, fichier déjà lié ailleurs), copie complète comme avant.
  const backupFrom=(source,target,write)=>{
   const s=fs.lstatSync(source);
   if(s.nlink===1){
    try{fs.linkSync(source,target);}catch{write(target,fs.readFileSync(source));return;}
    // Windows refuse fsync (EPERM) sur un descripteur ouvert en lecture seule : ouverture en 'r+'. Le lien partage l'inode déjà écrit, donc un refus de fsync n'enlève aucune donnée.
    try{const fd=fs.openSync(target,'r+');try{fs.fsyncSync(fd);}finally{fs.closeSync(fd);}}catch{}
    return;
   }
   write(target,fs.readFileSync(source));
  };
  // Reprise avant le match (décision de Léo, 16/11/2026) : une carrière n'est jamais enregistrée en plein match. Du coup
  // d'envoi (begin_match) à la validation du résultat (finish_round), le profil écrit est celui d'avant le coup d'envoi
  // (texte de la carrière, graine et horloge d'alors, autres clés du magasin à jour) et le journal ne note rien : une
  // fermeture ou une coupure pendant le match fait reprendre la carrière le jour du match, avant le coup d'envoi.
  // CD_REPRISE_AVANT_MATCH=0 (ou matchResume:false) rétablit l'ancien comportement (tests des anciennes sauvegardes).
  const matchResume=options.matchResume!==false&&process.env.CD_REPRISE_AVANT_MATCH!=='0';
  // Direct de la sélection dirigée (selection-direct.cjs) : sa bulle compte comme un match ouvert (reprise avant le coup d'envoi).
  const matchOpenNow=()=>matchResume&&peek("(!!S?.live&&S.worldMode?.resultConfirmed!==true&&S.franceCalendar?.resultConfirmed!==true)||(typeof CDSelectionDirect!=='undefined'&&CDSelectionDirect.actif())");
  let preMatch=null,matchResumeNotice=null;
  // Ancienne sauvegarde écrite en plein match (avant cette règle) sans l'état d'avant le coup d'envoi : lue telle quelle,
  // match repris en pause, et le manager en est informé.
  const legacyMatchNotice=()=>matchOpenNow()?{kind:'en-match',text:'Cette carrière a été enregistrée pendant un match par une version précédente du jeu : l’état d’avant le coup d’envoi n’y figure pas. Le match reprend donc en pause, à la minute enregistrée.'}:null;
  const PRE_MATCH_NOTICE={kind:'avant-match',text:'Le match en cours n’avait pas été terminé : ta carrière reprend avant le coup d’envoi.'};
  // Texte d'avant le coup d'envoi validé une fois (validation complète) avant sa première écriture.
  const preMatchStore=()=>{
   if(!preMatch.validated){ctx.nativePreMatchText=preMatch.text;try{run('validateCareer(JSON.parse(nativePreMatchText))');}finally{delete ctx.nativePreMatchText;}preMatch.validated=true;}
   return {...store,'bdt-v1':preMatch.text};
  };
  // Document de sauvegarde de la carrière (export, copies de sécurité) : pendant un match, celui d'avant le coup d'envoi.
  const saveDocumentText=()=>{
   if(!preMatch)return run('JSON.stringify(createSaveDocument())');
   ctx.nativePreMatchText=preMatch.text;
   try{return run('JSON.stringify(createSaveDocument(JSON.parse(nativePreMatchText)))');}finally{delete ctx.nativePreMatchText;}
  };
  const persist=()=>{
   if(!preMatch)return persistNow();
   // Profil d'avant le coup d'envoi déjà publié et inchangé depuis : rien à réécrire.
   if(preMatch.committed&&preMatch.committed===committedFiles&&profileFilesVersion()===committedFiles)return;
   const current={seed,clock,store},written=preMatchStore();
   seed=preMatch.seed;clock=preMatch.clock;store=written;
   try{persistNow();}finally{seed=current.seed;clock=current.clock;store=current.store;}
   preMatch.committed=committedFiles;
  };
  const persistNow=()=>{
   committedFiles='';
   const token=randomUUID(),text=profileChunks(),temp=path.join(dataDir,'donnees.tmp-'+token),backupTemp=path.join(dataDir,'donnees-precedentes.tmp-'+token),rollback=path.join(dataDir,'donnees-precedentes.rollback-'+token);
   const write=(target,content)=>{const fd=fs.openSync(target,'wx');try{if(Array.isArray(content))for(const chunk of content)fs.writeFileSync(fd,chunk);else fs.writeFileSync(fd,content);fs.fsyncSync(fd);}finally{fs.closeSync(fd);}};
   const ordinary=target=>{const s=fs.lstatSync(target);if(!s.isFile()||s.isSymbolicLink())throw Error('Fichier de sauvegarde ou de secours non ordinaire.');};
   let stashed=false,published=false,digest=null,conserve=null,remplace=null;
   try{
    mark('profil_texte');write(temp,text);mark('ecriture_fsync');
    const principal=fs.existsSync(file)?contenuDe(file):null;
    profileSafetyFactory.checkProfileSize(temp,'',!!principal&&principal.etat!=='sans-carriere');
    if(resumeCheckpoint){
     const {state,...checkpoint}=resumeCheckpoint;
     // Garder le point de reprise d'avant le journal et les décisions du manager.
     const text=()=>exportResume(state,checkpoint.replaySeed,checkpoint.replayClock);
     profileSafety.checkpoint({...checkpoint,text,reason:'adaptation-reprise'});
    }
    // Journal : empreinte du profil à publier, marquée avant le renommage (voir action-journal.cjs, « publication »).
    if(journal){const hash=createHash('sha256');for(const chunk of text)hash.update(chunk,'utf8');digest=hash.digest('hex');journal.markPublication(digest);mark('journal');}
    if(fs.existsSync(file)){
     ordinary(file);backupFrom(file,backupTemp,write);mark('secours');
     if(fs.existsSync(backup)){ordinary(backup);const ancien=contenuDe(backup);if(!remplacable(ancien,principal))conserve=path.join(dataDir,profilSecours.nomConserve());fs.renameSync(backup,rollback);stashed=true;}
     fs.renameSync(backupTemp,backup);published=true;remplace=principal;
    }
    fs.renameSync(temp,file);
   }catch(e){
    let retained='';
    try{if(stashed)fs.renameSync(rollback,backup);else if(published)fs.unlinkSync(backup);}catch{if(stashed)retained=' Copie de secours conservée : '+path.basename(rollback)+'.';}
    for(const p of [temp,backupTemp]){try{fs.unlinkSync(p);}catch{}}
    const failure=Error('Écriture de sauvegarde impossible : '+profilSecours.causeClaire(e)+retained);failure.storageFailure=true;throw failure;
   }
   // A cleanup failure cannot turn an already published career into a failure.
   // Sauvegarde précédente d'une autre carrière : gardée à part, jamais recouverte.
   if(stashed){try{if(conserve)fs.renameSync(rollback,conserve);else fs.unlinkSync(rollback);}catch{}}
   contenus=new Map();if(remplace)noterContenu(backup,remplace);noterContenu(file,contenuEnMemoire());
   committedFiles=profileFilesVersion();resumeCheckpoint=null;noterPublie();
   // Profil publié : nouveau journal vide lié à lui. Un échec ici ne perd rien (marque de publication déjà écrite).
   if(journal){try{journal.reset(digest);}catch{}loadedSha=digest;pauseReprise=false;lastSavedKey=dateKey();savedNow=true;if(journalNotice&&!journalNotice.alert)journalNotice=null;if(filetAvis)garderAvis(filetAvis.text);}
  };
  // Date de la carrière (calendrier journalier), saison et journée : repère de la fréquence de sauvegarde.
  function dateKey(){try{return JSON.parse(run("(()=>{if(!S)return 'null';let d=null;try{const pre=typeof CDPreseason!=='undefined'?CDPreseason.pending(S):null;if(pre)d=pre.today;else if(S.worldMode?.day!==undefined)d=CDWorldCareer.calendarToday(S)}catch(e){}return JSON.stringify({date:d,season:S.season??null,round:S.round??null})})()"));}catch{return null;}}
  const savePolicy=()=>actionJournal.readPolicy(dataDir,savePolicyOverride);
  const fullSaveDue=()=>actionJournal.due(savePolicy(),lastSavedKey,dateKey());
  // Sauvegarde complète en mode journal : texte de la carrière à jour, validation des décisions qui ne l'ont pas encore
  // été (leurs sections modifiées), puis écriture atomique ; le journal repart de zéro.
  function fullSave(){
   if(peek('!!S')){run('nativeSaveCurrent()');mark('texte_complet');if(unvalidated){validerCarriere(false,'sauvegarde');unvalidated=false;mark('validation_decisions');}}
   persist();filetBase=null;
  }
  // Filet anti-blocage (filet-anti-blocage.cjs, CD_FILET=0 le retire). `filetBase` : dernier état validé (carrière, graine,
  // horloge, magasin, position du journal) tant que des actions notées au journal n'ont pas encore passé le contrôle de la
  // sauvegarde ; null quand la carrière en mémoire est validée. Le contrôle suit la réponse (flushWork, au repos). Règle : ne
  // jamais perdre une action valide. Rien n'est annulé sans un refus confirmé (filetControler), un état de départ qui passe,
  // lui, le même contrôle, et un rejeu qui garde la plus longue suite d'actions enregistrable. Au moindre doute, tout reste.
  // `filetReporte` : contrôle remis après la prochaine commande. `filetSain` : faux quand la carrière était déjà refusée
  // avant toute action notée (rien à annuler : le refus ne vient pas d'elles).
  const filetDiagnostic=process.env.CD_FILET!=='0'&&!leanModel,filetActif=journalMode&&filetDiagnostic;let filetBase=null,filetPose=false,filetReporte=false,filetSain=true,filetAvis=null,filetDit=null;
  // Annulation pas encore dite au joueur : gardée sur disque jusqu'à la réponse qui la dit (handle), sinon montrée à la relance.
  const garderAvis=text=>{filetAvis={text,profil:loadedSha};filetAntiBlocage.garderAvis(dataDir,filetAvis);};
  const filetNoter=(prior,at=null)=>{
   if(!filetActif||!filetSain||filetBase||typeof prior.text!=='string')return;
   try{if(!journal.exists()&&journal.count()===0&&loadedSha)journal.reset(loadedSha);}catch{}
   if(!journal.exists())return;
   // Le magasin reprend le texte de la carrière lui-même : une seule copie (~25 Mo) gardée en mémoire.
   filetBase={seed:prior.seed,clock:prior.clock,store:{...prior.store,'bdt-v1':prior.text},text:prior.text,fromSave:prior.fromSave===true,journalAt:at??journal.position()};unvalidated=true;
  };
  // Contrôle de la carrière en mémoire : null (accepté) ou {error, sur}. `sur` : vrai refus, confirmé par un second contrôle
  // complet qui dit la même chose ; jamais une erreur passagère (mémoire, délai, fichier).
  const filetPassagere=e=>!e||typeof e!=='object'||e.code!==undefined||e.name==='RangeError'||e.name==='InternalError';
  function filetControler(full){
   try{run('nativeValidateSaved('+full+')');return null;}
   catch(error){
    if(!filetDiagnostic)return {error,sur:true};
    let second=null;try{run('nativeValidateSaved(true)');}catch(e){second=e??Error('contrôle interrompu');}
    if(!second)return null;
    return {error,sur:!filetPassagere(error)&&!filetPassagere(second)&&String(error.message)===String(second.message)};
   }
  }
  // Contrôle de cohérence de la carrière en mémoire. Refusé : l'erreur dit quel joueur ou club et quelle grandeur (dernière
  // valeur lue par le contrôle), et le détail est gardé dans un fichier du profil (diagnostic-blocage-*.json).
  function validerCarriere(full,origine){
   const refus=filetControler(full);
   if(!refus){filetBase=null;filetSain=true;return;}
   const error=refus.error&&typeof refus.error==='object'?refus.error:Error(String(refus.error));
   if(!refus.sur)error.doute=true;
   else if(!error.validation){
    error.validation=true;
    if(filetDiagnostic)try{
     const message=String(error.message);
     if(!filetPose){run(filetAntiBlocage.SOURCE);filetPose=true;}
     const lieu=filetAntiBlocage.localiser(peek,message),phrase=filetAntiBlocage.phrase(lieu.lieu);
     const rapport={version:1,quand:new Date().toISOString(),origine,carriere:dateKey(),message,pile:String(error.stack||'').split('\n').slice(0,8),...lieu,phrase};
     const fichier=filetAntiBlocage.ecrire(dataDir,rapport);
     error.filet={rapport,fichier};error.message=[origine==='sauvegarde'?'Ta partie ne peut pas être enregistrée en l’état.':'Ta partie ne pourrait plus être enregistrée.',phrase].filter(Boolean).join(' ');
    }catch{}
   }
   throw error;
  }
  // Carrière en mémoire relue en entier puis contrôlée : 'bon', 'refus' (confirmé) ou 'doute'.
  function filetEtat(){
   peek('nativeSectionsFresh=false');if(sectionsOn)run('nativeStateVersions.reset()');run('save()');
   const r=filetControler(false);return !r?'bon':r.sur?'refus':'doute';
  }
  // Après un refus confirmé : retour au dernier état enregistrable. Les actions notées depuis `filetBase` sont rejouées une à
  // une (graine notée vérifiée, comme au chargement) et contrôlées ; la plus longue suite qui passe est gardée, le reste est
  // retiré du journal (sa liste va au fichier de diagnostic). Renvoie {annulees, doute}, ou null : rien à reprendre ici
  // (l'état de départ est refusé lui aussi, ou aucune action notée), la carrière en mémoire est alors laissée telle quelle.
  function filetRetour(error){
   if(!filetActif||!filetBase||error?.validation!==true)return null;
   const base=filetBase,poser=p=>restorePrior({...p,state:()=>({state:JSON.parse(p.text),playback:null,saveError:false})});
   const lignes=[];let fin=null,bon=null,doute=false;
   try{
    fin={seed,clock,store:copyStore(store),text:run('JSON.stringify(S)'),fromSave:false};
    lignes.push(...journal.depuis(base.journalAt.offset));
    if(lignes.length!==journal.count()-base.journalAt.count)throw Error('Journal différent des actions notées.');
    poser(base);let etat=filetEtat();
    if(etat==='bon'){
     bon={...base,k:0};
     for(let i=0;i<lignes.length;i++){
      const a=lignes[i].a;poserProgramme(a);seed=a.s>>>0;peek('nativeSectionsFresh=false');projectionCache.clear();
      try{handleCommand({id:'filet-'+(i+1),command:a.c,payload:a.p},false,a);}catch{break;}
      if(seed!==a.e)break;
      etat=filetEtat();if(etat==='doute')break;
      if(etat==='bon')bon={seed,clock,store:copyStore(store),text:store['bdt-v1'],fromSave:false,k:i+1};
     }
    }
    doute=etat==='doute';
   }catch{doute=true;}
   undoPending=false;dropWarm();if(sectionsOn)versionsSynced=false;
   if(doute||!bon){
    if(fin)poser(fin);
    unvalidated=true;if(doute)filetReporte=true;else{filetBase=null;filetSain=false;}
    return doute?{annulees:0,doute:true}:null;
   }
   poser(bon);filetBase=null;pendingCommit=null;unvalidated=false;cleanSave=null;
   const retirees=lignes.slice(bon.k).map(l=>({c:l.a.c,p:l.a.p}));error.filetActions=retirees;
   if(retirees.length)try{journal.truncate(bon.k?lignes[bon.k-1].fin:base.journalAt.offset,base.journalAt.count+bon.k);}catch{/* retrait refait avant le prochain ajout (action-journal.cjs) */}
   if(!retirees.length)return {annulees:0,doute:false};
   const lieu=error.filet?.rapport?.lieu??null,jour=retirees[0].c==='advance_day',tirage=jour?filetAutreTirage(bon,lignes[bon.k].a):0;
   if(error.filet?.fichier)filetAntiBlocage.ecrire(dataDir,{...error.filet.rapport,retour:{actionsGardees:bon.k,actionsAnnulees:retirees,...(jour?{autreTirage:tirage||'refusé'}:{})}},error.filet.fichier);
   const butee=jour&&tirage===0,precedente=butee?filetPrecedente():null;
   const dit=filetAntiBlocage.annonce(retirees,{rejouee:tirage>0,butee,lieu,precedente:precedente?.jour});
   error.message=dit.phrases.join(' ');filetDit={titre:dit.titre,erreur:error.message,texte:dit.phrases.join('\n\n'),...(precedente?{precedente}:{})};
   garderAvis(filetAntiBlocage.resume(retirees,lieu,{rejouee:tirage>0}));
   return {annulees:retirees.length,doute:false};
  }
  // Sauvegarde précédente à proposer quand rien d'autre ne débloque la partie : {jour, repere, dit, actuel} (dates en toutes
  // lettres : la sauvegarde, la partie en cours). Même carrière, acceptée par le contrôle du chargement, et différente de la
  // partie en cours (y revenir ne changerait rien) ; sinon null.
  function filetPrecedente(){
   try{
    const vue=profilSecours.precedenteDe(dataDir,profilSecours.identite(store['bdt-v1'])),texte=vue?.saved.store['bdt-v1'];
    if(!vue||texte===store['bdt-v1'])return null;
    ctx.nativePrecedente=texte;
    const [jour,present]=JSON.parse(run("(()=>{const lu=JSON.parse(nativePrecedente),s=lu?.state&&typeof lu.state==='object'?lu.state:lu,jour=x=>x.phase==='ended'&&x.national?.career?.date||(CDPreseason.pending(x)?.today??CDWorldCareer.calendarToday(x));validateCareer(s);return JSON.stringify([jour(s),jour(S)]);})()"));
    const dit=filetAntiBlocage.jourAnnee(jour),actuel=filetAntiBlocage.jourAnnee(present);
    return dit&&actuel?{jour,repere:vue.repere,dit,actuel}:null;
   }catch{return null;}finally{delete ctx.nativePrecedente;}
  }
  // Journée toujours refusée : le même calcul reviendrait au même refus à chaque appui (même graine). Elle est rejouée depuis
  // l'état enregistrable `depart` avec un autre tirage au sort, contrôlée en entier comme les autres, et notée au journal avec
  // sa graine : la relance la rejoue à l'identique, sans marque. Aucune valeur n'est retouchée. Renvoie le numéro du tirage
  // accepté, ou 0 : aucun (la cause ne vient pas du hasard), la carrière reste à `depart`.
  function filetAutreTirage(depart,a){
   const poser=p=>restorePrior({...p,state:()=>({state:JSON.parse(p.text),playback:null,saveError:false})});
   let pris=0;
   for(let n=1;n<=filetAntiBlocage.TIRAGES&&!pris;n++){
    let etat='refus',s=0;
    try{
     poser(depart);poserProgramme(a);s=seed=filetAntiBlocage.autreGraine(a.s,n);peek('nativeSectionsFresh=false');projectionCache.clear();
     handleCommand({id:'tirage-'+n,command:a.c,payload:a.p},false,a);
     const e=seed;etat=filetEtat();
     if(etat==='bon'){
      const bon={seed,clock,store:copyStore(store),text:store['bdt-v1'],fromSave:false};
      try{journal.append({...a,s,e});}catch{break;}
      poser(bon);pris=n;
     }
    }catch{/* journée impossible avec ce tirage : le suivant */}
    if(etat==='doute')break;
   }
   if(!pris)poser(depart);
   undoPending=false;dropWarm();if(sectionsOn)versionsSynced=false;pendingCommit=null;unvalidated=false;cleanSave=null;
   return pris;
  }
  // Ligne du journal pour la commande qui vient de réussir (graine avant/après, horloge utilisée).
  // Séances de la semaine (nativeProgrammeEffets) : posées dans la VM au début de chaque commande d'après la carrière
  // (programmeDeLaCarriere), hors de l'état S, et lues par la séance du club (programme-semaine.cjs,
  // entrainement-cible.cjs : progression, fatigue, moral, tirage de blessure).
  // Un rejeu (journal, avance « Continuer » reprise) garde celles que chaque action a trouvées (`w`), reposées avant de la
  // rejouer. Ligne d'un ancien journal, sans `w` : celles de la carrière avant la commande (même calcul que la projection
  // qui la précédait dans le jeu ; sinon la séance du coup d'envoi tirait autrement et la reprise s'arrêtait sur
  // « résultat différent »).
  const programmeEnVigueur=()=>ctx.nativeProgrammeEffets?JSON.parse(JSON.stringify(ctx.nativeProgrammeEffets)):null;
  const poserProgramme=action=>{
   if(Object.hasOwn(action,'w')){ctx.nativeProgrammeEffets=action.w?JSON.parse(JSON.stringify(action.w)):null;return;}
   // Pendant un match, aucune séance ne se joue (faite avant le coup d'envoi) : projection inutile (direct compris).
   if(peek('!!S?.live'))return;
   poserProgrammeCourant();
  };
  // `suspendusDimanche` : ligne écrite avec l'ordre du dimanche de #1515 (séance avant convocations) ; sans lui,
  // ligne d'un ancien journal, rejouée dans l'ordre d'alors (voir handleCommand, nativeAncienOrdreDimanche).
  // Ancien moteur (avant #1515), pour les tests seulement (testVm, ancienOrdreDimanche) : avance Monde dans l'ordre d'alors
  // et lignes sans repère, pour écrire un journal tel que main l'écrivait, repris ensuite par le moteur actuel.
  const ancienOrdreDimanche=options.testVm===true&&options.ancienOrdreDimanche===true,repereDimanche=ancienOrdreDimanche?{}:{suspendusDimanche:true};
  // `w` : séances de la semaine en vigueur au début de la commande (programmeEnVigueur), `contrats` : version des règles
  // de contrat (economy.js, CONTRACT_RULES_VERSION) reprise au rejeu, `vDettes` : règles financières de la décision,
  // `vMarche` : règles du marché IA.
  const versionContrats=run('CONTRACT_RULES_VERSION');
  // Lignes où la reprise suivante peut retenir son défaut (premier lundi encore possible) : marquées ;
  // sans marque (journal de la base), le rejeu garde la date habituelle (reprise.cjs, retainNextDefault).
  const REPRISE_DEFAUT=new Set(['reprise_decide','reprise_youth','reprise_amical','advance_day']);
  // Règles de renvoi des entraîneurs IA (club-directions.cjs) : ligne sans marque = règles d'origine (1).
  const versionDirection=run('nativeClubDirections.RULES');
  // `banc` : règles des remplacements des rencontres créées par la commande (dist/rugby.js, BANC_VERSION).
  const versionBanc=run('BANC_VERSION');
  const debrief=(command,payload)=>command==='match_talk_continue'&&payload.phase==='post';
  // `transferts` : décision de transfert ou journée qui avance, notée sous les règles du plafond (une ligne sans marque se
  // rejoue avec l'ancienne règle).
  const decisionTransfert=c=>c==='sale_answer'||c.startsWith('affaire_')||c.startsWith('interclub_');
  const avanceCarriere=(commande,params)=>PRESS_PROGRESSION.has(commande)||debrief(commande,params);
  const mettreDirectReprisEnPause=()=>peek('!!S?.live&&!S.live.finished&&!S.live.paused&&(S.live.paused=true)');
  // Marque equilibreTactique : seulement sur la ligne d'une commande qui a créé le match du manager avec l'équilibre des
  // consignes (initPilotage, dist/match-pilotage.js, pose nativeEquilibreCree) ; les autres lignes restent inchangées.
  const equilibreCree=()=>{if(ctx.nativeEquilibreCree!==true)return {};delete ctx.nativeEquilibreCree;return {equilibreTactique:true};};
  // Marque qualitesJoueurs (distincte) : seulement sur la ligne d'une commande qui a créé le match du manager avec l'effet
  // des qualités des joueurs (initPilotage, dist/match-pilotage.js, pose nativeQualitesCree) ; les autres lignes restent
  // inchangées.
  // Marque perteNommee, même principe (initializeMatchRules, dist/rugby.js, pose nativePerteCree).
  const qualitesCree=()=>{
   const marques={};
   if(ctx.nativeQualitesCree===true){delete ctx.nativeQualitesCree;marques.qualitesJoueurs=true;}
   if(ctx.nativePerteCree===true){delete ctx.nativePerteCree;marques.perteNommee=true;}
   return marques;
  };
  const journalAppend=(command,payload,priorSeed,programme)=>{
   if(preMatch)return;
   try{
    if(!journal.exists()&&journal.count()===0&&loadedSha)journal.reset(loadedSha);
    // Journal léger : un réglage de consignes ne touche ni le recrutement ni le centre ; la mémoire et les archives
    // ne s'écrivent qu'au passage de saison.
    const action={c:command,p:payload,k:clock,s:priorSeed,e:seed,w:programme,contrats:versionContrats,vDettes:REGLES_DETTES_JOURNAL,direction:versionDirection,vMarche:REGLES_MARCHE_JOURNAL,vRecrue:REGLES_RECRUE_JOURNAL,vDate:REGLES_DATE_JOURNAL,paieStaffMonde:true,staffWage:2,staffForfait:true,staffRecu:true,banc:versionBanc,staffSansRecu:true,previsionSemaineOuverte:true,objectifMontant:true,...repereDimanche,effetsSimules:true,effetsSelections:true,offresSelections:true,amicauxJouables:true,...(ctx.nativeSemaineDoublon===true&&command!=='set_tactics'?{semaineDoublon:true}:{}),...(command==='set_tactics'?{}:{amicalDirect:true,repriseOuvre:true,juillet:true,finsJuillet:true,dotationCloture:true,debutsJeune:true,capsJoueur:true,parcoursJoueur:true,souvenirAnnee:true,departSuivi:true,courrierRepos:true,pointCrise:true,defaiteRecit:true,rapportsAvantSaison:true,rechercheFM:true,dispoHebdo:true,bilanCourrier:true,adieuxCourrier:true,repriseConseillee:true,vRegion:REGLES_REGION_JOURNAL,vedettes:true,groupeComplet:true,courbeAge:true,formulationDepots:true,berceaux:true,enfantsPays:true,relaisSuspendu:true,doublonPostes:true,dilemmeSalaires:true,demiEnveloppe:true,renvoiManager:true,avisMiSaison:true,seuilUltimatum:true,sursisRemontee:true,lettreFinSaison:true,recitMatchs:true,preContratQuitte:true,preContratHerite:true,realismeMatchs:true,gestionAvance:true,genesSaison:true,moralResultats:true,plafondMoral:true,moralPreparation:true,eliteStable:true,memoireLongue:true,archivesRivalites:true,seanceAvantMatch:true,recupSemaine:true,pertinenceCourrier:true,varieteRoutine:true,varieteCourrier:true,repriseArrivee:true,vraiesDecisions:true,argentVrai:true,avisZoneRelegation:true,venteImposeePlafond:true,serieDefaites:true,jaugeConseil:true,nomsBlessures:true,niveauClassique:true,enveloppeBudget:true,clubsGeresLibres:true,libresDeValeur:true,libresCredibles:true,divisionChangee:true,objectifEffectif:true,pyramideStable:true,conqueteObtenue:true,quotaStaff:true,quotaFeuille:true,petitesGenes:true,troisCracks:true,arriveeSansDepart:true,jeunesDabord:true,primePesee:true,alertePostes:true,contrepartieSalaire:true,masseTenue:true,salairesSaison:true,surcoutTitulaire:true,primeLibreValeur:true,prolongeTitulaires:true,plaintesSuivantes:true,plafondRecit:true,blessuresLongues:true,blessuresReelles:true,attributionMatch:true,resteNote:true,vedettesEcart:true,riviereCentre:true,mentoratSuivi:true,prodigesSansContrat:true,feuilleAmicale:true,veilleDerby:true}),...(command==='next_season'?{memoireClub:true,archivesDetaillees:true,courrierMutation:true}:{}),...(stateVersions.untouched(command,payload).includes('clubs')?{}:{memoireJoueurs:true}),...equilibreCree(),...qualitesCree(),...(ctx.nativeFinisseursVersion===0||command==='set_tactics'?{}:{finisseurs:1}),renvoiScoreVersion:ctx.versionRenvoiScoreCreation,...(command==='epcr_validate'?{listeEurope:1}:{}),...(command==='new_career'&&process.env.CD_VISAGES_CLUB!=='0'?{visagesClub:true}:{}),...(command==='new_career'&&(options.libresDebut??options.partieJoueur===true)?{libresDebut:true}:{}),...(command==='new_career'&&(options.occasionsMarche??options.partieJoueur===true)?{occasionsMarche:true}:{}),...(command==='new_career'&&(options.departSerein??options.partieJoueur===true)?{departSerein:true}:{}),...(command==='new_career'&&(options.dilemmes??options.partieJoueur===true)&&process.env.CD_DILEMMES!=='0'?{dilemmes:true}:{}),...(command==='new_career'&&(options.rolesPromis??options.partieJoueur===true)?{rolesPromis:true}:{}),...(command==='new_career'&&(options.choixFormation??options.partieJoueur===true)?{choixFormation:true}:{}),...(command==='new_career'&&(options.salairesCredibles??options.partieJoueur===true)&&process.env.CD_SALAIRES_PAR_NIVEAU!=='0'?{salairesCredibles:true}:{}),...((command==='new_career'||command==='next_season')&&(options.preSaison??options.partieJoueur===true)?{preSaison:true}:{}),...(command==='new_career'&&(options.prixFidelisation??options.choixFormation??options.partieJoueur===true)?{prixFidelisation:true}:{}),...(command==='new_career'&&(options.prepaDepart??options.partieJoueur===true)?{prepaDepart:true}:{}),...(command==='new_career'&&process.env.CD_DEFIS_CONSEIL!=='0'?{defisConseil:true}:{}),...(command==='new_career'&&(options.courrierSansLimite??options.partieJoueur===true)?{courrierSansLimite:true,courrierSansPlafond:true}:{}),...(command==='new_career'&&process.env.CD_CONSIGNES_CAPITAINE!=='0'&&ctx.nativeAncienConsignesCapitaine!==true?{consignesCapitaine:true}:{}),...(debrief(command,payload)?{bilan:true}:{}),...(decisionTransfert(command)||avanceCarriere(command,payload)?{transferts:actionJournal.TRANSFERTS}:{})};
    if(command!=='set_tactics'&&arriveeClub())action.arriveeClub=true;
    if(command!=='set_tactics'&&voixPredecesseur())action.voixPredecesseur=true;
    if(command==='new_career'&&!peek('!!S?.renvoi'))delete action.renvoiManager;
    if(command==='new_career'&&peek('S?.renvoi?.finSaison===true'))action.jugementSaison=true;
    if(command==='new_career'&&peek('!!S?.parcoursManager'))action.reputationParcours=true;
    if(command==='new_career'&&peek('!!S?.passeManager'))action.passeManager=true;
    if(command==='new_career'&&peek('!!S?.diplomesManager'))action.diplomesManager=true;
    if(command==='new_career'&&peek('!!S?.attributsStaff'))action.attributsStaff=true;
    if(command==='new_career'&&peek('!!S?.attributsManager'))action.attributsManager=true;
    if(command==='new_career'&&peek('!!S?.budgetSalaires'))action.budgetSalaires=true;
    if(command==='new_career'&&peek('!!S?.eclosions'))action.eclosionsJeunes=true;
    if(command==='new_career'&&peek('!!S?.poidsLeviers'))action.poidsLeviers=true;
    if(command==='new_career'&&peek('!!S?.margeSalaires'))action.margeSalaires=true;
    if(command==='new_career'&&peek('!!S?.mutationsPromus'))action.mutationsPromus=true;
    if(command==='new_career'&&peek('!!S?.achatsPromu'))action.achatsPromu=true;
    if(command==='new_career'&&peek('!!S?.dettesEquilibre'))action.dettesEquilibre=true;
    if(command==='new_career'&&peek('!!S?.dilemmesApresMatch'))action.dilemmeApresMatch=true;
    if(command==='reprise_choose')Object.assign(action,peek('CDReprise.journalChoice(S)'));
    if(REPRISE_DEFAUT.has(command))action.reprise=1;
    if(command.startsWith('pret_pro_')&&ctx.nativeReglesPretsJournal===REGLES_PRETS_JOURNAL)action.vPrets=REGLES_PRETS_JOURNAL;
    if(/^(extend_contract|recruit|precontract_offer|affaire_|interclub_)/.test(command))action.vSalaireMax=REGLES_SALAIRE_MAX_JOURNAL;
    // Conférence de presse : joueur choisi selon le rôle de la question (press.cjs, 16/12/2026).
    if(command==='press_conference')action.presseRoles=true;
    if(command==='national_set_groupe')action.groupeSelection=true;
    if(command==='promote_cover')action.jokerQualifie=true;
    if(command==='new_career'&&(options.annonceListe??options.partieJoueur===true))action.annonceListe=true;
    if(command==='new_career'&&(options.directSelectionSeul??options.partieJoueur===true))action.directSelectionSeul=true;
    if(command==='new_career'&&presseArrivee())action.presseArrivee=true;
    if((command==='new_career'||command==='import')&&centreVoulu())action.centreActif=true;
    if(command==='new_career'&&peek('S?.visagesJeunes===1'))action.visagesJeunes=true;
    if(command==='new_career'&&peek('S?.visagesUnis===1'))action.visagesUnis=true;
    if(command==='train')action.seanceEte=true;
    // La première décision prise après la reprise part de la pause imposée au manager.
    if(pauseReprise)action.pauseReprise=true;
    journal.append(action);
    pauseReprise=false;
   }catch(e){const failure=Error('Décision non notée dans le journal de sauvegarde : '+e.message);failure.storageFailure=true;throw failure;}
  };
  // `planned` : sauvegarde complète prévue juste après la réponse (jour différé, voir dayAfter) : annoncée comme faite ;
  // si elle échoue, la commande suivante le dit.
  const autosaveMeta=(planned=null)=>journal?{policy:savePolicy(),lastSave:(planned??lastSavedKey)?.date??null,pending:planned?0:journal.count(),saved:planned?true:savedNow,notice:journalNotice}:null;
  // Jour différé (mode journal, lot 36) : un jour du calendrier (« Jour suivant » ou jour de « Continuer ») est noté au
  // journal avant sa réponse, comme une décision ; sa validation stricte (clôture de semaine, avant-saison) et la
  // sauvegarde complète due suivent la réponse (flushStep), au plus tard avant la commande suivante ou la fermeture.
  // Les jours de « Continuer » ne sont plus sérialisés un par un : la carrière l'est une fois, à l'arrêt. En cas
  // d'échec, la journée (ou l'avance) est annulée et la commande suivante le dit. CD_JOUR_DIFFERE=0 (ou
  // dayDeferral:false) rétablit le chemin d'avant.
  const dayDeferral=journalMode&&options.dayDeferral!==false&&process.env.CD_JOUR_DIFFERE!=='0';
  // Écriture différée des décisions courantes (option deferredCommits, activée par le jeu ; CD_ECRITURE_DIFFEREE=0
  // la coupe). Une décision qui n'avance pas le calendrier (composition, consignes, réunions, causeries, temps du
  // match en direct…) répond d'abord à l'interface ; sa sérialisation, sa validation stricte et l'écriture atomique
  // du profil suivent, dès que le moteur est libre (après l'envoi de la réponse) et au plus tard avant la commande
  // suivante, la fermeture ou « Sauvegarder ». Les commandes qui avancent la carrière (jour, semaine, saison, coup
  // d'envoi, préparation), la création, l'import, les restaurations et « Sauvegarder » restent écrites avant leur
  // réponse. Une coupure brutale ne perd donc au pire que la dernière décision courante, jamais la sauvegarde
  // (remplacement atomique inchangé). Si cette écriture échoue, la décision est annulée en mémoire comme avant et la
  // commande suivante est refusée avec la raison : aucun échec silencieux.
  const deferredCommits=options.deferredCommits===true&&process.env.CD_ECRITURE_DIFFEREE!=='0';
  const SYNC_COMMANDS=new Set(['new_career','import','restore_checkpoint','save','next_season','pack_select','population_enable','academy_groups_enable','recover_profile',...NATIONAL_COMMANDS.filter(c=>!NATIONAL_SHEET_COMMANDS.has(c))]);
  // Feuille de sélection (une place, son réglage) : décisions courantes comme set_lineup, réponse d'abord.
  // Commandes déjà écrites avant leur réponse (sérialisation, validation, écriture atomique de toute la carrière) :
  // une décision en attente y est regroupée au lieu d'être écrite d'abord à part. Sans ce regroupement, une avance
  // du calendrier envoyée juste après une décision attendait l'écriture complète de celle-ci (2 à 6 s selon la
  // machine et la taille du profil) avant son propre travail : la nouvelle saison dépassait ainsi la borne de 20 s de
  // la recette Windows (run 43603330612). La création, l'import et les restaurations remplacent la carrière : la
  // décision est alors écrite d'abord, comme avant.
  const COALESCING=new Set([...PRESS_PROGRESSION,'save','advance_until_event']);
  // Lectures pures (aucune écriture de la carrière) : elles gardent le texte des sections de la projection précédente.
  const READ_ONLY=new Set(['snapshot','prets_sheet','prets_entrants_sheet','base_joueurs','effectif_juillet','club_sheet','succes_carriere','match_sheet','national_edition','national_xv','national_groupe','epcr_preview','competition_editor_preview','club_preview','start_challenges','competition_stats','measure_checkpoint']);
  let pendingCommit=null,pendingFailure=null,coalescing=null,undoPending=false,warmPending=false;
  // Relevés différés de la mémoire de projection (state-versions.cjs, memoTextLater) : faits après la réponse, en
  // dernière étape de l'écriture différée ; abandonnés si une commande arrive avant.
  const dropWarm=()=>{if(warmPending){warmPending=false;run('nativeStateVersions.dropLater()');}};
  const restorePrior=prior=>{
   stateEpoch++;
   seed=prior.seed;clock=prior.clock;store=copyStore(prior.store);ctx.nativePrior=prior.state();cleanSave=prior.fromSave?prior.text:null;projectionCache.clear();
   try{run('nativeSystems.clearTransient()');run('S=nativePrior.state;if(S?.live&&nativePrior.playback)MATCH_PLAYBACK.set(S.live,nativePrior.playback);pendingSave=null;lastSaveError=nativePrior.saveError;nativeSaveSections=null;');}
   finally{delete ctx.nativePrior;}
   if(preMatch&&!matchOpenNow())preMatch=null;
  };
  // Termine la décision en attente par étapes : sérialisation, validation, puis écriture atomique. Entre deux étapes,
  // la boucle stdio lit les commandes arrivées : une commande qui n'attend donc au plus que l'étape en cours, et une
  // avance du calendrier reprend la décision à son compte (regroupement ci-dessus). Chaque étape renvoie vrai quand
  // il n'y a plus rien à écrire. En cas d'échec, l'état d'avant la décision est rétabli et l'erreur est gardée pour
  // la prochaine réponse.
  // Signal de sauvegarde en arrière-plan (option onEvent ; le jeu l'active avec --events) : `persist` started au début du
  // travail différé (sérialisation, validation, écriture), done à sa fin, failed s'il échoue (l'erreur reste refusée à la
  // commande suivante, comme avant). Observation seulement : aucune réponse, graine ni écriture n'en dépend.
  const emitEvent=typeof options.onEvent==='function'?options.onEvent:null;let persistBusy=false;
  function flushStep(){
   if(!emitEvent)return flushWork();
   const before=pendingFailure;
   if(pendingCommit&&!persistBusy){persistBusy=true;try{emitEvent({event:'persist',state:'started',command:pendingCommit.command});}catch{}}
   const done=flushWork();
   if(persistBusy&&done){persistBusy=false;const failed=pendingFailure&&pendingFailure!==before;try{emitEvent(failed?{event:'persist',state:'failed',message:pendingFailure.message}:{event:'persist',state:'done'});}catch{}}
   return done;
  }
  const filetDu=()=>filetActif&&filetBase!==null&&!filetReporte&&repriseTerminee&&!closed&&!profileError&&!advanceSession&&!preMatch&&!resumeCheckpoint&&!pendingFailure&&!matchOpenNow();
  // Filet anti-blocage : contrôle des actions notées depuis le dernier état validé, une fois le reste fait.
  // Une erreur passagère, ou un refus qui ne vient pas de ces actions, n'annule rien.
  function filetVerifier(){
   try{
    // Copie d'annulation faite juste avant (flushTravail) : le texte de la carrière est à jour, pas de seconde sérialisation.
    if(peek('!!S')){if(typeof cleanSave!=='string'||cleanSave!==store['bdt-v1']||!peek('nativeSaveSections?.state===S'))run('nativeSaveCurrent()');validerCarriere(false,'repos');}
    unvalidated=false;filetBase=null;cleanSave=typeof store['bdt-v1']==='string'?store['bdt-v1']:null;
   }catch(error){
    if(error?.validation!==true){filetReporte=true;return;}
    const n=filetRetour(error)?.annulees;if(!n)return;
    const failure=Error(error.message);failure.storageFailure=true;
    pendingFailure=failure;
   }
  }
  function flushWork(){
   if(pendingCommit||undoPending||warmPending)return flushTravail()&&!filetDu();
   if(filetDu())filetVerifier();
   return true;
  }
  function flushTravail(){
   // Journal et projection par sections : copie d'annulation de la dernière décision (texte de la carrière), faite
   // après la réponse plutôt qu'avant.
   if(!pendingCommit&&undoPending){undoPending=false;if(peek('!!S')){run('nativeSaveCurrent()');cleanSave=typeof store['bdt-v1']==='string'?store['bdt-v1']:null;}return !warmPending;}
   // Relevés différés (rien à écrire) : un échec ne coûte que la reprise de la mémoire, jamais la réponse ni l'écriture.
   if(!pendingCommit&&warmPending){warmPending=false;try{run('nativeStateVersions.warm()');}catch(error){run('nativeStateVersions.dropLater()');if(verifyProjection)throw error;}return true;}
   const pending=pendingCommit;if(!pending)return true;
   if(pending.day)return dayStep(pending);
   try{
    if(pending.stage===0){run(memoDomains?'nativeSaveCurrent();':'save();');pending.stage=1;return false;}
    if(pending.stage===1){validerCarriere(pending.full,pending.command);pending.stage=2;return false;}
    pendingCommit=null;
    if(pending.tick&&committedFiles&&seed===pending.prior.seed&&sameStore(store,pending.prior.store)&&profileFilesVersion()===committedFiles)clock=pending.prior.clock;
    else persist();
    cleanSave=typeof store['bdt-v1']==='string'?store['bdt-v1']:null;
    return !warmPending;
   }catch(error){
    pendingCommit=null;
    const failure=Error('Ta dernière décision n’a pas pu être enregistrée ; elle est annulée et cette nouvelle action n’a pas été appliquée. '+error.message);failure.command=pending.command;failure.storageFailure=true;
    try{restorePrior({...pending.prior,state:()=>({...pending.prior.state(),saveError:true})});}catch(restore){failure.message+=' Restauration impossible : '+restore.message;}
    pendingFailure=failure;
    return true;
   }
  }
  // Jour différé (dayDeferral) : validation stricte (clôture, avant-saison), puis sauvegarde complète si elle est due. Un
  // échec annule la journée (ou l'avance de « Continuer ») et retire ses lignes du journal ; la commande suivante le dit.
  function dayStep(pending){
   // Validation stricte d'une journée : les relevés différés de la mémoire de projection ne sont pas faits après elle.
   dropWarm();
   try{
    if(pending.stage===1){if(pending.validate&&run('!!S')){run('nativeSaveCurrent()');validerCarriere(false,pending.command);unvalidated=false;}pending.stage=2;return false;}
    pendingCommit=null;
    if(pending.save)fullSave();
    cleanSave=typeof store['bdt-v1']==='string'?store['bdt-v1']:null;
    return true;
   }catch(error){
    pendingCommit=null;
    // Contrôle interrompu par une erreur passagère : la journée reste, il est refait après la prochaine commande.
    if(error?.doute===true&&filetBase){filetReporte=true;unvalidated=true;return true;}
    const retour=filetRetour(error);
    if(retour&&!retour.annulees)return true;
    const failure=Error('Ta dernière journée n’a pas pu être enregistrée ; elle est annulée et cette nouvelle action n’a pas été appliquée. '+error.message);failure.command=pending.command;failure.storageFailure=true;
    // Filet : actions notées depuis le dernier état validé déjà reprises jusqu'à la dernière enregistrable.
    if(retour)failure.message=error.message;
    else{
    try{restorePrior({...pending.prior,state:()=>({...pending.prior.state(),saveError:true})});}catch(restore){failure.message+=' Restauration impossible : '+restore.message;}
    if(journal){try{journal.truncate(pending.journalAt.offset,pending.journalAt.count);}catch(e){failure.message+=' Journal non raccourci : '+e.message;}}
    }
    pendingFailure=failure;
    return true;
   }
  }
  function flushCommit(){while(!flushStep());}
  // Fermeture : en mode journal, sauvegarde complète si des actions attendent (en cas d'échec, le journal les garde).
  let repriseTerminee=false;
  flushBeforeClose=()=>{if(!repriseTerminee)return;if(advanceSession){const session=advanceSession;advanceSession=null;try{finishAdvance(null,session,null);}catch{}}flushCommit();if(journal&&journal.count()>0&&!profileError){try{fullSave();}catch(error){const retour=filetRetour(error);if(!retour||retour.doute)throw error;if(journal.count()>0)fullSave();}}};
  // Instrumentation des allers-retours (CD_ENGINE_TIMING=1) : durées par phase, sans effet sur la simulation.
  const timing=options.timing===true||process.env.CD_ENGINE_TIMING==='1';let phases=null,phaseAt=0;
  const mark=label=>{if(!phases)return;const now=performance.now();phases[label]=Math.round(((phases[label]||0)+now-phaseAt)*10)/10;phaseAt=now;};
  // Détail d'une phase (préfixe « p. ») sans déplacer le repère de mark : coût de chaque étape de la projection.
  const sub=(label,fn)=>{if(!phases)return fn();const started=performance.now();try{return fn();}finally{phases['p.'+label]=Math.round(((phases['p.'+label]||0)+performance.now()-started)*10)/10;}};
  // Réponses légères aux commandes refusées (option lightErrors, boucle stdio) : l'époque de l'état avance à chaque
  // commande qui peut modifier la carrière ; celle du dernier modèle rendu est notée par handle(). Égales, l'interface
  // détient le modèle de l'état courant.
  const lightErrors=options.lightErrors===true&&process.env.CD_ERREURS_LEGERES!=='0';
  const LIGHT_ERROR_EXCLUDED=new Set(['pack_inspect','pack_install','pack_select','recover_profile','import','restore_checkpoint','new_career','remove_checkpoint','shutdown','export']);
  let stateEpoch=0,modelEpoch=-1;
  const lightError=(id,message)=>{const out={id,ok:false,model:null,error:message};Object.defineProperty(out,modelDelta.UNCHANGED,{value:true});Object.defineProperty(out,modelDelta.FALLBACK,{value:()=>snapshot()});return out;};
  function handleMeasured(request){
   const handler=request?.command==='advance_until_event'?advanceUntilEvent:handleCommand;
   if(!timing)return handler(request);
   phases={};phaseAt=performance.now();const started=phaseAt;
   const response=handler(request);mark('reste');phases.total=Math.round((performance.now()-started)*10)/10;
   if(response&&typeof response==='object')response.timing=phases;phases=null;return response;
  }
  function brancherFinances(){
   if(ctx.nativeClubBudget)return;
   brancherBudget(ctx,run,require('./club-budget.cjs'));
  }
  function reprendreFinances(){
   if(profileError||!peek("!!S&&CDWorldEditions.forState(S)?.mode==='world-champ'"))return false;
   brancherFinances();
   const change=run('(()=>{const mesures=a2rReprendreSanctions(),comptes=budgetReprendreFinances();return mesures||comptes;})()');
   if(change)cleanSave=null;
   return change;
  }
  // `replay` : ligne du journal rejouée au chargement (horloge et graine enregistrées, ni projection ni écriture).
  let marqueDoublonSuspendue=false;
  const reprendreMarqueDoublon=()=>{if(marqueDoublonSuspendue){ctx.nativeSemaineDoublon=true;marqueDoublonSuspendue=false;}};
  function handleCommand(request,light=false,replay=null){
   dropWarm();
   let id=null;const epochBefore=stateEpoch;
   // Ligne d'un journal écrit avant #1515 (sans `suspendusDimanche`) : avance Monde dans l'ordre d'alors.
   if(replay||ancienOrdreDimanche)ctx.nativeAncienOrdreDimanche=ancienOrdreDimanche||replay.suspendusDimanche!==true;
   try{
    // Marque de création du match du manager (equilibreCree) : remise à zéro à chaque commande.
    delete ctx.nativePerteCree;
    delete ctx.nativeEquilibreCree;
    delete ctx.nativeQualitesCree;
    // Journal léger : un réglage de consignes se joue sans la marque semaineDoublon (ni relais ni courrier de doublon),
    // comme au rejeu de sa ligne qui ne la porte pas ; marque remise avant la projection.
    reprendreMarqueDoublon();
    if(!replay&&request?.command==='set_tactics'&&ctx.nativeSemaineDoublon===true){ctx.nativeSemaineDoublon=false;marqueDoublonSuspendue=true;}
    ctx.nativeAncienArriveeClub=!arriveeClub();
    ctx.nativeAncienVoixPredecesseur=!voixPredecesseur();
    if(replay){
     journalMarques.decoder(ctx,replay);
     ctx.nativeLegacyStaffWage=replay.staffWage!==2;
     // Semaine de doublon (semaine-doublon.cjs) : seulement les lignes qui portent la marque.
     ctx.nativeSemaineDoublon=replay.semaineDoublon===true;
    }
    if(!request||typeof request!=='object'||Array.isArray(request))throw Error('Message JSON invalide.');
    if(!(Number.isSafeInteger(request.id)&&request.id>=0||typeof request.id==='string'&&request.id.length>0&&request.id.length<=100&&!/[\r\n]/.test(request.id)))throw Error('Identifiant de commande invalide.');
    id=request.id;if(closed)throw Error('Le moteur est fermé.');
    if(!COMMANDS.has(request.command))throw Error('Commande inconnue ou interdite.');
    if(leanBroken)throw Error('Simulation rapide arrêtée par un échec précédent : rouvre la carrière.');
    let payload=request.payload??{};if(typeof payload!=='object'||payload===null||Array.isArray(payload))throw Error('Paramètres de commande invalides.');
    let command=request.command,restoring=null,reloadingUnchanged=false,reloadStateText=null,reloadSameSeed=false;
    // Budget réaliste des carrières aux salaires liés au niveau : branché avant toute commande,
    // y compris le premier snapshot en lecture seule après une reprise (plancher et prévision).
    brancherFinances();
    const syncedAtStart=versionsSynced;
    // Programme de la semaine de la carrière telle qu'elle est au début de la commande (jamais pendant le direct : aucune
    // séance ne s'y joue) ; un rejeu repose celui noté dans son journal (poserProgramme).
    if(!READ_ONLY.has(command)){peek('nativeSectionsFresh=false');stateEpoch++;versionsSynced=false;if(!replay&&!peek('!!S?.live'))poserProgrammeCourant();}
    // Plus de choix de difficulté (23/12/2026) : tout le monde joue en Classique, ancienne carrière comprise. La commande
    // `set_opponent_level` reste acceptée ; un ancien journal (sans `niveauClassique`) se rejoue au niveau d'alors.
    if(!READ_ONLY.has(command)&&command!=='set_opponent_level'&&command!=='set_tactics'&&ctx.nativeAncienNiveauClassique!==true&&peek("(()=>{let change=false;if(S?.difficulty&&S.difficulty!=='classique'){S.difficulty='classique';change=true;}if(S?.live?.aiLevel&&S.live.aiLevel!=='classique'){S.live.aiLevel='classique';change=true;}return change;})()"))cleanSave=null; // la copie d'annulation repart de la carrière corrigée
    if(command==='snapshot')return {id,ok:true,model:snapshot()};
    if(command==='measure_checkpoint'){
     // Fenêtre « Copies de sécurité » : poids de la copie qu'une reprise ferait d'abord (lecture seule).
     let room={bytes:0,reused:false};
     try{if(peek('!!S')&&fs.existsSync(file)){
      const text=saveDocumentText();
      room=profileSafety.measure({profile:profileSafety.readProfile(file),replaySeed:preMatch?preMatch.seed:seed,replayClock:preMatch?preMatch.clock:clock,text,reason:'restauration',...JSON.parse(run('JSON.stringify({club:S.clubs[S.club].name,season:S.season,round:S.round??0})'))});
     }}catch{}
     const model=snapshotRaw();model.meta.checkpointRoom=room;return {id,ok:true,model:projectKnowledge(model)};
    }
    if(command==='recover_profile'){if(!profileError)throw Error('Aucun profil à récupérer.');if(payload.confirmed!==true)throw Error('Confirmation requise pour préserver puis remplacer le profil illisible.');/* Le fichier refusé quitte sa place (renommé, octets inchangés) : la sauvegarde suivante ne le fait donc pas passer pour la sauvegarde précédente. Celle-ci, peut-être la seule copie saine, est rangée à côté et n'est plus jamais recouverte. */const recoveryId=randomUUID(),backup=path.join(dataDir,'donnees-endommagees-'+recoveryId+'.json'),previous=path.join(dataDir,'donnees-precedentes.json');if(fs.existsSync(backup))throw Error('Copie du profil déjà présente.');const present=fs.existsSync(file);/* Tenue par un autre programme à l'ouverture, la sauvegarde précédente se lit de nouveau : elle est proposée d'abord. */if(!present&&!previousSeen&&previousSave())throw Error('La sauvegarde précédente se lit de nouveau : tu peux la reprendre.');/* Journal des décisions : à l'abri avant toute nouvelle carrière. */if(present)fs.renameSync(file,backup);try{if(journal?.exists()){const kept=journal.preserve('conserve');journalNotice={alert:true,text:'Journal de sauvegarde conservé sans reprise ('+kept+') : le profil a été récupéré.'};}}catch(e){if(present)fs.renameSync(backup,file);throw Error('Récupération impossible : '+profilSecours.causeClaire(e));}try{if(fs.existsSync(previous))fs.renameSync(previous,path.join(dataDir,profilSecours.nomConserve()));}catch{}recoveryBackup=present?backup:null;profileError='';store={};cleanSave=null;run('S=null;loadSaveFailure="";lastSaveError=false;nativeSaveSections=null;');return {id,ok:true,model:snapshot()};}
    if(profileError&&!['snapshot','shutdown'].includes(command))throw Error(profileError+' Confirme la récupération du profil.');
    if(command==='national_edition'){
     if(typeof payload.editionId!=='string'||Object.keys(payload).some(k=>k!=='editionId'))throw Error('Paramètres d’édition internationale invalides.');
     const nationalEdition=national.archivedEdition(payload.editionId);
     const model=snapshotRaw();
     continuePlan(model);
     model.nationalEdition=packs.projectExtra(nationalEdition);
     return {id,ok:true,model:projectKnowledge(model)};
    }
    if(command==='national_xv'){
     if(typeof payload.nation!=='string'||Object.keys(payload).some(k=>k!=='nation'))throw Error('Paramètres de sélection invalides.');
     const nationalXV=national.probableXV(payload.nation);
     const model=snapshotRaw();
     continuePlan(model);
     model.nationalXV=packs.projectExtra(nationalXV);
     const projected=projectKnowledge(model);
     projected.nationalXV={...projected.nationalXV,players:projected.nationalXV.players.map(p=>p&&Object.fromEntries(Object.entries(p).filter(([k])=>NATIONAL_XV_KEYS.includes(k))))};
     return {id,ok:true,model:projected};
    }
    if(command==='national_groupe'){
     if(Object.keys(payload).length)throw Error('Paramètres de groupe invalides.');
     const nationalGroupe=national.groupe();
     const model=snapshotRaw();
     continuePlan(model);
     model.nationalGroupe=packs.projectExtra(nationalGroupe);
     const projected=projectKnowledge(model);
     // `ratingRange` : fourchette de Niveau d'un appelable (estimation du staff de la sélection, player-knowledge.cjs).
     const ligne=p=>Object.fromEntries(Object.entries(p).filter(([k])=>NATIONAL_XV_KEYS.includes(k)||['joue','blesse','suspendu','ratingRange'].includes(k)));
     projected.nationalGroupe={...projected.nationalGroupe,convoques:projected.nationalGroupe.convoques.map(ligne),candidats:projected.nationalGroupe.candidats.map(ligne)};
     return {id,ok:true,model:projected};
    }
    if(command==='competition_editor_preview'){const model=snapshotRaw();model.competitionEditor=competitionEditor.project(payload);return {id,ok:true,model:projectKnowledge(model)};}
    // Succès de carrière (lecture seule, calcul à la demande, rien n'est écrit) : native/engine/succes-carriere.cjs, model.succes.
    if(command==='succes_carriere'){
     if(Object.keys(payload).length)throw Error('Paramètres des succès invalides.');
     if(!peek('!!S'))throw Error('Crée ou importe une carrière.');
     const model=snapshotRaw();model.succes=JSON.parse(run('JSON.stringify(nativeSuccesCarriere.project(S))'));continuePlan(model);
     return {id,ok:true,model:projectKnowledge(model)};
    }
    // Fiche d'un club (lecture seule, rien n'est écrit) : native/engine/club-sheet.cjs.
    if(command==='club_sheet'){
     if(!Number.isSafeInteger(payload.club)||Object.keys(payload).some(k=>k!=='club'))throw Error('Paramètres de fiche club invalides.');
     if(!peek('!!S'))throw Error('Crée ou importe une carrière.');
     ctx.nativePayload={club:payload.club};
     const model=snapshotRaw();model.clubSheet=JSON.parse(run('JSON.stringify(nativeSystems.domain("clubSheet").sheet(nativePayload.club))'));model.clubSheet.palmares=clubPalmares.build({history:clubCree.histoire(model.meta.clubCree,payload.club,clubHistory[payload.club]),archives:model.archives,clubId:payload.club,clubName:model.clubSheet.name});
     // La fiche est lue à part : même présentation que le modèle (noms, logos, compétitions du pack actif).
     model.clubSheet=packs.projectExtra(model.clubSheet);continuePlan(model);
     return {id,ok:true,model:projectKnowledge(model)};
    }
    // Onglet Effectif › Prêts (lecture seule, rien n'est écrit) : native/engine/prets-pros.cjs, `feuille`.
    if(command==='prets_sheet'){
     if(Object.keys(payload).length)throw Error('Paramètres des prêts invalides.');
     if(!peek('!!S'))throw Error('Crée ou importe une carrière.');
     const model=snapshotRaw();model.pretsSheet=packs.projectExtra(JSON.parse(run('JSON.stringify(nativeSystems.domain("pretsPros").feuille())')));continuePlan(model);
     return {id,ok:true,model:projectKnowledge(model)};
    }
    // Recrutement › Prêts (lecture seule, rien n'est écrit, aucun tirage) : native/engine/prets-entrants.cjs, `feuille`.
    if(command==='prets_entrants_sheet'){
     if(Object.keys(payload).some(k=>k!=='poste')||payload.poste!==undefined&&(typeof payload.poste!=='string'||payload.poste.length>40))throw Error('Paramètres des prêts invalides.');
     if(!peek('!!S'))throw Error('Crée ou importe une carrière.');
     ctx.nativePayload={poste:payload.poste};
     const model=snapshotRaw();model.pretsEntrantsSheet=packs.projectExtra(JSON.parse(run('JSON.stringify(nativeSystems.domain("pretsEntrants").feuille(nativePayload))')));continuePlan(model);
     return {id,ok:true,model:projectKnowledge(model)};
    }
    // Recrutement › Base des joueurs (lecture seule, rien n'est écrit, aucun tirage) : native/engine/recherche-ciblee.cjs, `baseJoueurs`.
    if(command==='base_joueurs'){
     if(Object.keys(payload).length)throw Error('Paramètres de la base des joueurs invalides.');
     if(!peek('!!S'))throw Error('Crée ou importe une carrière.');
     const model=snapshotRaw();model.baseJoueurs=packs.projectExtra(JSON.parse(run('JSON.stringify(nativeSystems.domain("rechercheCiblee").baseJoueurs())')));continuePlan(model);
     return {id,ok:true,model:projectKnowledge(model)};
    }
    // Planificateur › « Après le 1er juillet » (lecture seule, rien n'est écrit, aucun tirage) : la projection de l'alerte « Effectif au
    // 1er juillet » (native/engine/effectif-juillet.cjs), lue à la date du jour, hors de sa fenêtre de six semaines : mêmes règles, mêmes chiffres.
    if(command==='effectif_juillet'){
     if(Object.keys(payload).length)throw Error('Paramètres de l’effectif au 1er juillet invalides.');
     if(!peek('!!S'))throw Error('Crée ou importe une carrière.');
     const model=snapshotRaw();
     const lu=JSON.parse(run('JSON.stringify((()=>{try{return S.worldMode?.day!==undefined?'+effectifJuillet.appelVMHorsFenetre('S','CDWorldCareer.calendarToday(S)')+':null;}catch(e){return null;}})())'));
     model.effectifJuillet=packs.projectExtra(lu?effectifJuillet.projeter(lu):{indisponible:true});continuePlan(model);
     return {id,ok:true,model:projectKnowledge(model)};
    }
    // Page d'une rencontre (lecture seule, rien n'est écrit) : native/engine/avant-match.cjs, `rencontre`.
    if(command==='match_sheet'){
     if(typeof payload.fixture!=='string'||!payload.fixture||payload.fixture.length>200||Object.keys(payload).some(k=>k!=='fixture'))throw Error('Paramètres de rencontre invalides.');
     if(!peek('!!S'))throw Error('Crée ou importe une carrière.');
     ctx.nativePayload={fixture:payload.fixture};
     const model=snapshotRaw(),lu=JSON.parse(run('JSON.stringify(nativeSystems.domain("avantMatch").rencontre(nativePayload.fixture))'));
     // Rencontre inconnue : réponse vide mais datée, la page ne la redemande pas.
     model.matchSheet=packs.projectExtra(lu||{fixtureId:payload.fixture,inconnue:true});continuePlan(model);
     return {id,ok:true,model:projectKnowledge(model)};
    }
    // Compétitions › Statistiques (lecture seule, rien n'est écrit) : native/engine/stats-competition.cjs.
    if(command==='competition_stats'){
     const voulu=statsCompetition.valider(payload);
     if(!peek('!!S'))throw Error('Crée ou importe une carrière.');
     const priorPayload=ctx.nativePayload;ctx.nativePayload=voulu;
     let brut;try{brut=JSON.parse(run(statsCompetition.VM_SOURCE));}finally{if(priorPayload===undefined)delete ctx.nativePayload;else ctx.nativePayload=priorPayload;}
     const model=snapshotRaw();model.competitionStats=packs.projectExtra(brut);continuePlan(model);
     return {id,ok:true,model:projectKnowledge(model)};
    }
    // Aperçu d'un club à la création (écran « Options de carrière ») : lecture seule, sans carrière requise,
    // rien n'est écrit ; meta.clubPreview est recalculé à chaque appel (native/engine/club-preview.cjs).
    if(command==='club_preview'){
     const champ=worldEditions.forMode('world-champ');
     if(!champ)throw Error('La carrière Monde est indisponible sur cette installation.');
     if(Object.keys(payload).some(k=>k!=='club')||!Number.isSafeInteger(payload.club))throw Error('Paramètres d’aperçu de club invalides : indique seulement l’identifiant du club (club).');
     if(!champ.playable.includes(payload.club))throw Error('Club inconnu : choisis un club du catalogue de la carrière Monde.');
     const priorPayload=ctx.nativePayload;ctx.nativePayload={club:payload.club,daily:options.dailyCalendar===true};
     // Le pack choisi change l'effectif de départ (joueurs ajoutés, potentiels relevés) : l'aperçu le montre tel qu'il sera créé.
     const pack=compatiblePack(creation('world-champ'),champRegistry.id);
     ctx.nativePackTalents=pack?.talents??null;
     let raw;try{raw=JSON.parse(run(clubPreview.VM_SOURCE));}finally{ctx.nativePackTalents=null;if(priorPayload===undefined)delete ctx.nativePayload;else ctx.nativePayload=priorPayload;}
     const model=projectKnowledge(snapshotRaw()),names=new Map((model.meta.champCatalogue||[]).map(c=>[c.id,c.name]));
     model.meta.clubPreview=clubPreview.build({clubId:payload.club,raw,names:id=>names.get(id),pack,playerIdentity:mediaPacks.playerIdentity,
      patchLook:process.env.CD_PORTRAIT_CARRURE!=='0'?face=>portraitLooks.patch(face,true):null,registry:champRegistry,
      // Visages de la carrière qui sera créée (visages-personnes.cjs) : même calcul, sur une copie.
      visages:unisVoulus()?joueurs=>visagesPersonnes.effectif(joueurs,portraitLooks,{jeunes:jeunesVoulus()}):null});
     // L'aperçu a sa propre projection de portraits : il est ajouté après celle du modèle de carrière.
     joindreMeta(model,'clubPreview');
     return {id,ok:true,model};
    }
    // Défis de départ (écran de création) : lecture seule, calculés sur le catalogue world-champ (defis-depart.cjs).
    if(command==='start_challenges'){
     if(Object.keys(payload).length)throw Error('Défis de départ : aucun paramètre attendu.');
     const model=projectKnowledge(snapshotRaw());model.meta.startChallenges=defisDepart.proposer(model.meta.champCatalogue);
     joindreMeta(model,'startChallenges');
     return {id,ok:true,model};
    }
    if(command==='epcr_preview'){const model=snapshotRaw();model.epcrPreparation=packs.projectExtra(epcrPreparation.project(model,payload));return {id,ok:true,model:projectKnowledge(model)};}
    if(command==='pack_inspect'||command==='pack_install'){
     const inspecting=command==='pack_inspect';
     const databaseId=inspecting?edition(payload.mode??currentEdition()):payload.mode===undefined?undefined:edition(payload.mode);
     try{
      if(inspecting)packs.inspect(payload.path,databaseId);
      else packs.install(payload.path,payload.digest,databaseId);
     }catch(error){
      if(emitEvent){try{emitEvent({event:'pack_import_error',detail:String(error.cause?.message??error.message)});}catch{}}
      // Seuls les libellés de validation du code peuvent aller dans la réponse joueur.
      if(error.message.startsWith('Fichier refusé : ')||error.message==='Le manifeste de l’archive est illisible.')throw error;
      throw Error(inspecting?'Lecture de l’archive impossible.':'Installation du fichier impossible.');
     }
     return {id,ok:true,model:snapshot()};
    }
    if(command==='pack_select'&&payload.scope==='creation'){
     const mode=payload.mode??'common',databaseId=edition(mode),key=creationKey(mode),selected=packs.get(payload.id);
     if(payload.id!=='base'&&!selected)throw Error('Sélection indisponible.');
     if(selected&&selected.meta.databaseId!==databaseId)throw Error('Fichier incompatible avec cette édition.');
     if(payload.id==='base'&&creation(mode)!=='base'&&!compatiblePack(creation(mode),databaseId))return {id,ok:true,model:snapshot()};
     const prior=store[key];try{store[key]=payload.id;if(journal)fullSave();else persist();}catch(e){if(prior===undefined)delete store[key];else store[key]=prior;throw e;}
     return {id,ok:true,model:snapshot()};
    }
    if(command==='league_benchmark'){
     // Banc d'essai de la machine pour la jauge de fluidité : lecture seule, sans carrière requise.
     // Résultat mis en cache dans un petit fichier du profil ; `refresh` relance la mesure.
     const machine={cores:payload.cores,memoryGb:payload.memoryGb};
     if(Object.keys(payload).some(k=>!['cores','memoryGb','refresh'].includes(k))||(payload.refresh!==undefined&&typeof payload.refresh!=='boolean')||Object.values(machine).some(x=>x!==undefined&&!(Number.isFinite(x)&&x>=0&&x<=4096)))throw Error('Paramètres de banc d’essai invalides.');
     const cacheFile=path.join(dataDir,'banc-essai.json');let bench=null;
     if(payload.refresh!==true){try{const cached=JSON.parse(fs.readFileSync(cacheFile,'utf8'));if(cached?.version===leagueDetail.BENCHMARK_VERSION&&cached.runtime===process.version&&cached.serialMs>0&&cached.computeMs>0)bench={...cached,cached:true};}catch{}}
     if(!bench){bench={...leagueDetail.benchmark(),runtime:process.version,measuredAt:new Date(clock).toISOString()};try{const temp=cacheFile+'.tmp-'+randomUUID();fs.writeFileSync(temp,JSON.stringify(bench));fs.renameSync(temp,cacheFile);}catch{}bench.cached=false;}
     const model=snapshotRaw();
     model.meta.leagueBenchmark={...bench,...machine,costs:leagueDetail.costTable({...machine,serialMs:bench.serialMs,computeMs:bench.computeMs})};
     return {id,ok:true,model:projectKnowledge(model)};
    }
    if(command==='export'){
      const model=snapshotRaw();let preuve=null;
      // Preuve de l'aller-retour (recettes, tests) : empreinte SHA-256 du texte de l'état exporté, avant toute réduction.
      // Un grand export est réduit sans perte (références de joueurs, marché) : son état littéral diffère alors de la
      // sauvegarde ; cette empreinte permet de comparer le texte exact du profil à l'état restitué sans affaiblir le contrôle.
      if(payload?.proof===true)ctx.nativeSaveProof=texte=>{preuve=createHash('sha256').update(texte,'utf8').digest('hex');};
      // Pendant un match : document de la carrière d'avant le coup d'envoi (reprise avant le match, voir preMatch).
      try{model.meta.exportText=saveDocumentText();}finally{delete ctx.nativeSaveProof;}
      if(preuve)model.meta.exportRoundTripSha256=preuve;
      return {id,ok:true,model:projectKnowledge(model)};
    }
    if(command==='shutdown'){const model=snapshotRaw();close();return {id,ok:true,model:projectKnowledge(model)};}
    if(command==='remove_checkpoint'){const receipt=profileSafety.remove(payload.id,payload.confirmed);const model=snapshotRaw();model.meta.profileSafetyReceipt=receipt;return {id,ok:true,model:projectKnowledge(model)};}
    if(command==='restore_checkpoint'){
     if(payload.confirmed!==true)throw Error('Confirmation explicite requise pour reprendre cette copie.');
     restoring=profileSafety.load(payload.id);
     command='import';
     const text=restoring.legacy?exportResume(restoring.stateText,restoring.seed,restoring.clock):restoring.text;
     payload={...payload,text};
    }
    const advancesCareer=avanceCarriere(command,payload);
    updatePressPolicy();
    if(national.isNationalOnly()&&!NATIONAL_ONLY_COMMANDS.has(command)&&!directSeul(command)&&!(command===NATIONAL_ONLY_PRESEASON&&run("typeof CDPreseason!=='undefined'&&CDPreseason.follows(S)"))&&!sansClubPermise(command,payload))throw Error('Cette décision est réservée au manager d’un club.');
    if(ctx.nativeMandatoryPress&&advancesCareer)run('nativeSystems.domain("press").guardProgress()');
    mark('garde');
    // Copie d'annulation : le magasin ne contient que des chaînes (immuables), une copie superficielle
    // suffit ; l'état reprend le texte de la dernière sauvegarde quand la carrière n'a pas bougé depuis.
    const priorFromSave=cleanSave!==null&&store['bdt-v1']===cleanSave;
    if(priorFromSave&&verifyCleanCopy&&run('JSON.stringify(S)')!==cleanSave)throw Error('Copie d’annulation : la carrière a changé hors commande.');
    // Jour différé (voir dayDeferral) ; jour de « Continuer » (light) : ni sérialisé, ni copié avant lui. Un échec après
    // modification est repris par l'avance (retour au début de l'avance et rejeu des jours déjà passés).
    const dayAfter=dayDeferral&&command==='advance_day'&&!replay&&!restoring&&!resumeCheckpoint&&!coalescing,sessionDay=dayAfter&&light===true;
    let dayCheck=false;
    // Rejeu : pas de copie d'annulation (un échec reprend toute la reprise depuis le profil), sauf pour la délégation
    // qui la relit elle-même pendant la commande.
    // Modèle réduit (simulations) : pas de copie d'annulation (texte complet de la carrière, ~25 Mo) avant une commande que
    // le harnais exige réussie ; si elle échoue après avoir modifié la carrière, la simulation s'arrête (leanBroken).
    const leanNoUndo=leanModel&&!priorFromSave&&!LEAN_UNDO.has(command);const priorStateText=priorFromSave?cleanSave:sessionDay||replay&&command!=='delegate'||leanNoUndo?null:run('JSON.stringify(S)'),priorExtra=JSON.parse(run('JSON.stringify({playback:S?.live?playback(S.live):null,saveError:lastSaveError})'));
    const priorState=(cause)=>{if(leanNoUndo){leanBroken=true;throw Error('Simulation rapide arrêtée : '+command+' a échoué après avoir modifié la carrière (aucune copie d’annulation)'+(cause?.message?' — erreur d’origine : '+cause.message:'')+'.',{cause});}return {state:priorStateText===undefined?undefined:JSON.parse(priorStateText),...priorExtra};};
    const priorStore=copyStore(store),priorSeed=seed,priorClock=clock,priorProgramme=journal&&!replay?programmeEnVigueur():null;mark('copie_annulation');
    // Reprise avant le match : copie d'avant le coup d'envoi en cours (rétablie si la commande échoue).
    const preMatchBefore=preMatch,noticeBefore=matchResumeNotice,openBefore=matchOpenNow();let closesMatch=false;
    // Décision courante (n'avance pas le calendrier). En mode journal, elle n'est ni sérialisée ni validée ni écrite :
    // une ligne de journal suffit. Rejouée, elle suit le même chemin qu'à l'origine (l'adaptation de reprise éventuelle
    // n'existait pas encore quand elle a été prise).
    const lightDecision=!advancesCareer&&!SYNC_COMMANDS.has(command)&&!restoring&&(!resumeCheckpoint||!!replay);
    const defer=(journalMode||deferredCommits)&&lightDecision;let mutating=false,selectionCoup=false;
    try{
     // Avance du calendrier (jour, clôture de semaine, coup d'envoi, saison) : la commande se termine toujours par
     // save() puis la validation (voir plus bas) ; les save() internes du moteur (fin de semaine, coup d'envoi…)
     // sérialisaient donc ~25 Mo pour rien. Ils sont différés comme pour une décision ; une lecture de la carrière
     // enregistrée pendant la commande la sérialise d'abord (storage.getItem).
     // Création : même règle, la commande se termine aussi par save() puis la validation complète.
     if(defer||(advancesCareer||command==='new_career')&&!restoring&&!resumeCheckpoint){deferringSave??=run('(function(){if(S&&!validatingStartup)lastSaveError=false;})');realSave=ctx.save;ctx.save=deferringSave;savesDeferred=true;}
     ctx.nativePayload=JSON.parse(JSON.stringify(payload));
     ctx.nativeRejeuAnciensTransferts=!!replay&&decisionTransfert(command)&&replay.transferts===undefined;
     ctx.nativeRejeuAncienneCloture=!!replay&&advancesCareer&&replay.transferts===undefined;
     // Partie du joueur : toute nouvelle carrière a un réglage de feuille (« Je fais moi-même » si l'écran n'en envoie pas).
     if(command==='new_career'&&options.partieJoueur===true&&payload.feuille===undefined)ctx.nativePayload.feuille='manuel';
     if(command==='new_career'){
      if(!legacyModes&&payload.mode!==WORLD_ONLY_MODE)throw Error('Seul le mode Monde est disponible pour une nouvelle carrière.');
      if(payload.varyCurrent!==undefined&&typeof payload.varyCurrent!=='boolean')throw Error('Option de variation du niveau actuel invalide.');
      if(payload.feuille!==undefined&&!run('FEUILLE_MODES.includes(nativePayload.feuille)'))throw Error('Réglage de la feuille invalide.');
      if(payload.qualites!==undefined&&!['precises','fourchette'].includes(payload.qualites))throw Error('Option « Qualités des joueurs » invalide.');
      if(payload.varyPotential!==undefined||payload.careerVariation!==undefined||payload.seed!==undefined)throw Error('Le potentiel varie à chaque nouvelle carrière ; paramètres de variation non autorisés.');
      if(payload.start!==undefined&&!repriseStarts.includes(payload.start))throw Error('Départ de partie invalide.');
      // Défi de départ : {id, club}, recalculé sur le catalogue (jamais repris tel quel du client).
      if(payload.challenge!==undefined){
       const ch=payload.challenge;if(!ch||typeof ch!=='object'||Array.isArray(ch)||Object.keys(ch).length!==2||typeof ch.id!=='string'||!Number.isInteger(ch.club))throw Error('Défi de départ invalide.');
       if(payload.mode!==WORLD_ONLY_MODE||payload.nationalRole==='nation'||ch.club!==payload.club)throw Error('Ce défi ne correspond pas au club choisi.');
       ctx.nativeDefi=defisDepart.trouver(projectKnowledge(snapshotRaw()).meta.champCatalogue,ch.id,ch.club);
       if(!ctx.nativeDefi)throw Error('Ce défi n’est pas proposé pour ce club.');
      }else delete ctx.nativeDefi;
      // Identité du manager (écran « Qui es-tu ? ») : facultative, contrôlée ici, écrite après la création.
      if(payload.manager!==undefined){
       const ids=new Set((projectKnowledge(snapshotRaw()).meta.champCatalogue||[]).map(c=>c&&c.id));
       ctx.nativeIdentiteManager=identiteManager.valider(payload.manager,identiteManager.DEBUT_CARRIERE,id=>ids.has(id));
      }else delete ctx.nativeIdentiteManager;
      // Club créé (« Créer mon club », club-cree.cjs) : facultatif, contrôlé ici, posé dans la carrière à sa création.
      if(payload.clubCree!==undefined){
       const monde=worldEditions.forMode(payload.mode);
       if(!monde||payload.nationalRole==='nation'||payload.challenge!==undefined)throw Error('Créer son club n’est possible ni en sélectionneur seul ni avec un défi de départ.');
       ctx.nativeClubNouveau=clubCree.nouveau(payload.clubCree,payload.club,monde.registry.clubs);
      }else delete ctx.nativeClubNouveau;
     }
     if(command!=='new_career'&&command!=='import'&&!peek('!!S'))throw Error('Crée ou importe une carrière.');
     ctx.nativeCommand=command;
     if(managerPlanning.commands.includes(command))managerPlanning.validateRequest(snapshot(),command,payload);
     run("nativeSystems.domain('matchTalks').guard(nativeCommand,nativePayload);nativeSystems.domain('sceneInvitations').guard(nativeCommand,nativePayload);nativeSystems.domain('clubMeetings').guard(nativeCommand,nativePayload);");
     if(command==='next_season')national.checkSeason();
     // Direct de la sélection dirigée (double poste, selection-direct.cjs) : coup d'envoi, commandes du direct et clôture
     // aiguillés vers la bulle, avant les gardes du match du club (son direct fini et validé reste dans S le même jour).
     const selectionActive=run("typeof CDSelectionDirect!=='undefined'&&CDSelectionDirect.actif()");
     if(selectionActive&&(['advance_day','next_season','begin_match','train','auto_lineup','advance_pacific_preparation','advance_japan_preparation','advance_champ_preparation'].includes(command)||NATIONAL_COMMANDS.includes(command)))throw Error('Termine d’abord le match de la sélection.');
     selectionCoup=command==='begin_match'&&!selectionActive&&!!national.directDuJour();
     const selectionDirect=selectionActive&&(command==='delegate'||LIVE_COMMANDS.has(command)&&!command.startsWith('match_talk')),selectionClore=selectionActive&&command==='finish_round';
     if(command==='import'||command==='new_career')run("if(typeof CDSelectionDirect!=='undefined')CDSelectionDirect.fermer()");
     // Avant-saison : avancer le calendrier du moteur ouvre d'abord la semaine 0 (17 août 2026).
     // À partir d'ici la commande peut modifier la carrière ; avant, un refus la laisse intacte (voir le catch).
     mutating=true;
     // Coup d'envoi et validation d'un amical : l'avant-saison continue.
     // Été vécu jour après jour : aucune séance avant l'ouverture, la commande ne fait plus sauter l'été (avant-saison.cjs, seancesSuspendues).
     if(command==='train'&&run('CDPreseason.seancesSuspendues(S)'))throw Error(run('CDPreSaison.actif(S)')?'Le groupe est encore en congés.':'Les séances reprennent à l’ouverture de la saison.');
     // Programme de pré-saison (programme-presaison.cjs) : la séance se joue le jour même, l'été continue.
     const seanceEte=command==='train'&&run('!!CDPreseason.pending(S)&&CDPreSaison.actif(S)');
     if(!selectionCoup&&!selectionClore&&!seanceEte&&PRESEASON_OPENERS.has(command)&&run('!!CDPreseason.pending(S)')&&!((command==='begin_match'||command==='finish_round')&&run('!!CDReprise.rencontre(S)')))run('CDPreseason.open(S)');
     if(!selectionCoup&&!selectionDirect&&BLOCKED_AFTER_RESULT.has(command)&&run('nativeDailyStatus()?.resultConfirmed===true'))throw Error('Résultat confirmé. Continue jusqu’à la clôture de la semaine.');
     // Carrière commencée avant le programme de pré-saison : elle le reçoit à sa prochaine « Nouvelle saison » (marque `preSaison`).
     if(command==='next_season'&&(replay?replay.preSaison===true:options.preSaison??options.partieJoueur===true))run('if(CDWorldCareer.active(S)&&S.reprise)S.preSaison=1');
     if(command==='interclub_negotiate'||command==='affaire_devis'||command==='affaire_devis_contrat'||command==='academy_groups_preview'){
      ctx.nativeCommand=command;
      const extra=command==='academy_groups_preview'?{academyGroups:run('CDNativeAcademyGroups.preview(S)')}:run('nativeSystems.execute(nativeCommand,nativePayload)');
      if(run('JSON.stringify(S)')!==priorStateText||seed!==priorSeed||!sameStore(store,priorStore))throw Error('Une consultation ne peut pas modifier la carrière.');
      const model=snapshotRaw();Object.assign(model.meta,JSON.parse(JSON.stringify(extra)));return {id,ok:true,model:projectKnowledge(model)};
     }
     // Commande sans effet déclaré sur les joueurs (state-versions.cjs, playersUntouched) : ni progression des attributs
     // détaillés, ni connaissance nouvelle (aucun rapport, aucun départ, aucune observation). Les relevés d'avant
     // commande (qualités de tous les joueurs, registre de connaissance) sont sautés ; en mode vérification, ils sont
     // faits et toute progression ou connaissance constatée lève une erreur.
     const stablePlayers=sectionsOn&&!advancesCareer&&stateVersions.playersUntouched(command,payload)?(verifyProjection?'verify':'skip'):null;
     ctx.nativeKnowledgeBefore=stablePlayers==='skip'?null:run('nativeKnowledge.before(S)');ctx.nativeKnowledgeCommand=command;
     if(replay)clock=replay.k;else if(!restoring&&options.now===undefined)clock=Date.now();
     const liveOnly=command==='tick'||command==='delegate';
     const previousAcademyClub=command==='next_season'?run('S.club'):null;
     // Moral d'avant la commande, pour freiner sa montée près de 100 (moral-vestiaire.cjs, freiner).
     const moralAvant=peek('typeof S!=="undefined"&&S?.worldMode?JSON.stringify([S.club,S.season,S.morale]):null');
     ctx.nativePressPrevious=advancesCareer?run('nativeSystems.domain("press").context(S)'):null;
     const advancesWithinWeek=command==='advance_day'&&run('(nativeDailyStatus()?.day??6)<6');
     // Commande sans effet déclaré sur les joueurs (state-versions.cjs) : attributs détaillés repris sans relever les
     // qualités (player-attributes.cjs, mode stable ; vérifié en mode vérification).
     ctx.nativeAttributeBaseline=advancesWithinWeek||['new_career','import'].includes(command)?null:run('nativeAttributeStore.before(S,'+liveOnly+','+(stablePlayers==='verify'?"'verify'":stablePlayers==='skip')+');');
     let extra=null;
     // Commande du direct de la sélection : jouée dans la bulle (S basculé), S réel rendu avant les observateurs et la sauvegarde.
     if(selectionDirect)run('CDSelectionDirect.entrer()');
     try{
     if(selectionCoup){ctx.nativeSelectionData=national.directFeuilles();try{run('CDSelectionDirect.ouvrir(nativeSelectionData)');}finally{delete ctx.nativeSelectionData;}}
     else if(selectionClore)national.directClore();
     else if(NATIONAL_COMMANDS.includes(command)){
      national.command(command,payload);
     }else if(command==='observe_player'){
      ctx.nativeKnowledgeReceipt=run(`nativeKnowledge.plan(S,nativePayload,{charge:amount=>ledgerEntry('Observation ciblée',-amount),message:(title,body)=>managerMessage(title,body,'recruitment','recruitment')})`);
     }else if(command==='population_enable'){
      if(payload.confirmed!==true||Object.keys(payload).some(k=>!['confirmed','context'].includes(k)))throw Error('Confirme explicitement la nouvelle politique de population.');
      const context=JSON.parse(run('JSON.stringify({season:S.season,week:S.franceMode?.version===1?S.franceMode.week:S.round,club:S.club})'));
      if(!payload.context||Object.keys(payload.context).length!==3||['season','week','club'].some(k=>payload.context[k]!==context[k]))throw Error('Le contexte de carrière a changé.');
      if(!run("typeof enablePopulationPolicy==='function'&&enablePopulationPolicy()"))throw Error('Activation de population indisponible ou déjà effectuée.');
      run('CDStaffCareer.initialize(S)');
     }else if(command==='academy_groups_enable'){
      run('CDNativeAcademyGroups.enable(S,nativePayload)');
     }else if(command==='pack_select'){
      if(payload.scope!=='career'||!run('!!S?.commonDatabase'))throw Error('Sélection indisponible pour cette carrière.');
      const pack=packs.get(payload.id),databaseId=run('S.commonDatabase.id');
      if(payload.id!=='base'&&!pack)throw Error('Sélection indisponible.');
      if(pack&&pack.meta.databaseId!==databaseId)throw Error('Fichier incompatible avec cette édition.');
      if(pack||compatiblePack(run('S.identityPack?.id'),databaseId)){
       ctx.nativeBinding=pack?{id:pack.meta.id,digest:pack.meta.digest}:null;
       run('if(nativeBinding)S.identityPack=nativeBinding;else delete S.identityPack');
      }
     }else if(command==='new_career'&&payload.mode==='custom'){
      run("nativeSystems.domain('customCompetition').prepareCreation((({varyCurrent,qualites,feuille,...custom})=>custom)(nativePayload))");
      protectCurrent('nouvelle-carriere',priorSeed,priorClock);
      run("nativeSystems.domain('customCompetition').create((({varyCurrent,qualites,feuille,...custom})=>custom)(nativePayload))");
      if(run("typeof aiRosterPopulationActive==='function'&&aiRosterPopulationActive(S)"))run('CDStaffCareer.initialize(S)');
      }else if(command==='new_career'){
       const mode=payload.mode??'fiction',worldEdition=worldEditions.forMode(mode),selectedClub=payload.nationalRole==='nation'?0:payload.club;
       if(!worldEdition&&!['fiction','france','common'].includes(mode))throw Error('Mode de carrière invalide.');
       if(!Number.isInteger(selectedClub)||selectedClub<0||(worldEdition?!worldEdition.playable.includes(selectedClub):selectedClub>=(mode==='fiction'?14:30)))throw Error('Club invalide pour ce mode.');
       const selected=worldEdition||mode==='common'?compatiblePack(creation(mode),edition(mode)):null;
       ctx.nativePayload.club=selectedClub;
       protectCurrent('nouvelle-carriere',priorSeed,priorClock);
       if(worldEdition){
        // Les talents et la présentation utilisent le même pack validé. Une préférence sans archive utilise la base.
        ctx.nativePackTalents=selected?.talents??null;
        try{run('CDWorldCareer.start(nativePayload.club,nativePayload.mode,'+(options.dailyCalendar===true)+',nativePayload.feuille)');}finally{ctx.nativePackTalents=null;delete ctx.nativeClubNouveau;}
       }
       if(payload.detailedLeagues!==undefined){
        if(!worldEdition)throw Error('Championnats actifs : réservé à la carrière Monde.');
        run('CDLeagueDetail.create(S,nativePayload.detailedLeagues)');
       }else run("if(nativePayload.mode==='common')CDCommonCareer.start(nativePayload.club);else start(nativePayload.club,nativePayload.mode??'fiction')");
       if(ctx.nativeDefi)run(defisDepart.VM_APPLIQUER);
       if(worldEdition)run('nativeSystems.domain("clubStrategy").presidentObjective()');
       if(selected){ctx.nativeBinding={id:selected.meta.id,digest:selected.meta.digest};run('S.identityPack=nativeBinding');}
      if(options.dailyCalendar)run('nativeEnableDailyCalendar()');
      if(run("typeof aiRosterPopulationActive==='function'&&aiRosterPopulationActive(S)"))run('CDStaffCareer.initialize(S)');
     }else if(command==='train'){
      const mode=payload.mode??run('S.training');if(!['normal','repos','intense'].includes(mode))throw Error('Entraînement invalide.');
      if(run("!!S.live||S.phase==='ended'"))throw Error('Entraînement indisponible pendant le match ou après la saison.');
      if(seanceEte){ctx.nativeMode=mode;run('CDPreSaison.seanceEte(S,nativeMode);viderIndisponiblesFeuille()');}
      else if(!run('S.trained')){ctx.nativeMode=mode;run('S.training=nativeMode;trainWeek();viderIndisponiblesFeuille()');}
     }else if(command==='auto_lineup'){
      if(run('!!S.live'))throw Error('Composition indisponible pendant un match.');run('autoLineup()');
     }else if(command==='advance_day'&&run('!!CDPreseason.pending(S)')){
      run('CDPreseason.advanceDay(S,nativePayload.fromDate)');
      }else if(command==='advance_day'&&!ctx.nativeAncienOrdreDimanche&&run("CDWorldCareer.active(S)&&S.worldMode.day!==undefined&&S.phase!=='ended'")){
       // L'avance Monde place les convocations après la purge des rencontres du jour.
       ctx.nativeAdvanceNational=()=>national.advance(payload.fromDate);
       try{run('CDWorldCareer.advanceDay(S,nativePayload.fromDate,nativeAdvanceNational)');}
       finally{delete ctx.nativeAdvanceNational;}
     }else if(command==='advance_day'){
      const offSeason=national.advance(payload.fromDate);
      if(offSeason){
       // The international calendar continues between two club seasons.
      }else if(run('S.franceCalendar!==undefined')){
       run(`{const step=nativeFranceCalendar.advance(S,nativePayload.fromDate);
        if(step.closeWeek)finishRound();S.franceCalendar=step.calendar;}`);
      }else{
       if(!run('S.worldMode?.day!==undefined'))throw Error('Avance journalière indisponible.');
       // Ligne d'un ancien journal (sans `suspendusDimanche`) : sélections avancées avant la journée du club, comme avant
       // #1515 (un dimanche sans séance, les convocations du lundi lisaient l'effectif d'avant la séance).
       run('CDWorldCareer.advanceDay(S,nativePayload.fromDate)');
      }
     }else if(command==='begin_match'){
      if(run("!!S.live||S.phase==='ended'"))throw Error('Aucun nouveau match disponible.');
      if(run('nativeDailyStatus()?.matchReady===false'))throw Error('Le coup d’envoi est disponible le jour de la rencontre.');
      if(payload.reducedBench!==undefined&&typeof payload.reducedBench!=='boolean')throw Error('Confirmation de la feuille à 22 invalide.');
      if(payload.delegated!==undefined&&typeof payload.delegated!=='boolean')throw Error('Délégation du match invalide.');
      if(payload.espoirs!==undefined&&(!Array.isArray(payload.espoirs)||payload.espoirs.length<1||payload.espoirs.length>4||payload.reducedBench===true))throw Error('Appel d’espoirs invalide : jeunes à joindre à un match à 23.');
      if(payload.composition!==undefined&&(typeof payload.composition!=='boolean'||payload.delegated!==true))throw Error('Choix de composition invalide : à joindre à un match délégué.');
      const reducedBench=payload.reducedBench===true;
      if(reducedBench&&!run('CDNationaleReducedBench?.vacancy(S)'))throw Error('La feuille à 22 n’est pas disponible pour cette rencontre.');
       const hadFixture=run('!!nextMatch()'),historical=run("feuilleMode()==='historique'");
      // The native live must pass strict save validation. Keep this cover out of
      // historical web/background simulations, and run it after normal training.
      const nativeCreate=ctx.createRugbyMatch;
      try{run(`{
       const nativeCreate=createRugbyMatch;
       try{
        createRugbyMatch=(pair,legacy=null,automated=false,preparation=null)=>{
         if(!legacy&&!automated&&pair.includes(S.club)&&typeof CDFranceCareer!=='undefined'&&typeof CDFranceCareer.ensureAISheet==='function'&&typeof aiRosterActive==='function'&&aiRosterActive()&&!(typeof CDFranceCompetition!=='undefined'&&CDFranceCompetition.active(S)))for(const ci of pair)CDFranceCareer.ensureAISheet(S.clubs[ci]);
         return nativeCreate(pair,legacy,automated,preparation);
        };
         if(feuilleMode()!=='historique'){
          globalThis.nativeFeuilleMessage='';
          const nativeMode=feuilleMode(),nativeFixture=nextMatch();
          const nativeAt22=nativePayload.reducedBench===true;
          const nativeEspoirs=nativeSystems.domain('espoirsMatch');
          const nativeRetenus=CDWorldCareer.active(S)?CDWorldCareer.clearReleasedSlots(S):[];
          if(Array.isArray(nativePayload.espoirs))nativeEspoirs.callUp(S,nativePayload.espoirs);
          if(nativeFixture&&!nativeAt22&&nativeMode==='vides'&&sheetErrors().length)repairSheet();
          // Impasse (aucune feuille professionnelle possible) : jeunes du centre appelés d'office, dit en quelques mots.
          // En « Je fais moi-même », seulement aux places impossibles (espoirs-match.cjs, emergencyOwnSheet).
          const nativeRenfort=()=>{
           const montes=nativeEspoirs.emergencyOwnSheet(S);
           if(montes.length){
            const names=montes.map(id=>player(id).name);
            managerMessage('Renfort du centre',names.join(', ')+(names.length===1?' appelé en renfort.':' appelés en renfort.'),'staff','team');
           }
          };
          // En « Je fais moi-même », refus d'abord tant qu'une place tenable par un pro reste vide : ni jeune, ni message.
          if(nativeFixture&&!nativeAt22&&sheetErrors().length&&(nativeMode!=='manuel'||nativeEspoirs.manualImpasse(S)))nativeRenfort();
          const incomplete=nativeFixture&&(nativeAt22?!CDNationaleReducedBench?.vacancy(S):nativeMode!=='staff'&&sheetErrors().length>0);
          if(incomplete){
           if(!nativeRetenus.length)throw Error('Complète la feuille.');
           globalThis.nativeFeuilleMessage=nativeRetenus.join(', ')+(nativeRetenus.length===1?' retenu':' retenus')+' en sélection. Complète la feuille.';
          }else{
           if(nativePayload.delegated===true)nativeSystems.domain('matchTalks').setDelegating(true);
           try{
            rugbyBegin(nativeAt22,selected=>{
             const injured=selected.map(id=>player(id)).find(p=>p?.injury);
             if(!injured)return false;
             // « vides » (repairSheet) et « staff » (applyStaffSelection) ont déjà refait la feuille après la séance :
             // le match part si elle est complète ; seul le manager qui compose lui-même doit la compléter.
             if(nativeMode!=='manuel'&&!sheetErrors().length)return false;
             // « Le staff fait la composition » : le manager ne compose pas ; en impasse née de la séance, le staff
             // appelle le centre (message « Renfort du centre ») et le match part.
             if(nativeMode==='staff'&&!nativeAt22){
              nativeRenfort();
              if(!sheetErrors().length)return false;
              globalThis.nativeFeuilleMessage=injured.name+' blessé à la séance.';
              return true;
             }
             viderIndisponiblesFeuille();
             globalThis.nativeFeuilleMessage=injured.name+' blessé à la séance. Complète la feuille.';
             return true;
            });
           }finally{if(nativePayload.delegated===true)nativeSystems.domain('matchTalks').setDelegating(false);}
          }
         }else{
        // Match délégué : « Confier aussi la composition au staff » (cochée par défaut, mémorisée dans la
        // carrière). Cochée, le staff refait la feuille du jour (sélection automatique : autoLineup avant et
        // après l'entraînement, règle JIFF comprise) ; décochée, la feuille du joueur est inchangée.
        const nativeDelegation=nativePayload.delegated===true&&S.manager?.delegation?S.manager.delegation:null;
        const nativeStaffSheet=!!nativeDelegation&&(nativePayload.composition??nativeDelegation.matchLineup!==false);
        const nativeLineupFlag=nativeDelegation?.lineup;
        if(nativeDelegation){nativeDelegation.matchLineup=nativeStaffSheet;if(nativeStaffSheet)nativeDelegation.lineup=true;}
        // Match délégué : pas de causerie d'avant-match (la commande delegate qui suit confie tout le match).
        if(nativePayload.delegated===true)nativeSystems.domain('matchTalks').setDelegating(true);
        // Feuille incomplète : « Appeler un espoir » (jeunes choisis, places vides) ou « Jouer à 22 » (le staff n'appelle alors personne).
        const nativeEspoirs=nativeSystems.domain('espoirsMatch'),nativeAt22=nativePayload.reducedBench===true;
        if(Array.isArray(nativePayload.espoirs))nativeEspoirs.callUp(S,nativePayload.espoirs);
        // Plus de plancher de 40 pour le club joué (décision de Léo du 19/11/2026) : feuille encore incomplète au coup
        // d'envoi, sans choix du joueur (ni jeunes désignés, ni match à 22) : les meilleurs espoirs aptes du centre
        // montent pour ce match seulement (prêt espoirLoan, rendus au centre une fois la rencontre passée).
        // Sauf quand « Jouer à 22 » est ouvert (Division fédérale française, pilier manquant) : ce choix reste au manager, et un coup
        // d'envoi sans réponse est refusé sans écriture (tests/native-nationale-reduced-bench.cjs).
        else if(!nativeAt22&&nativeProfessionalDepth.playedClubExempt(S)&&!(typeof CDNationaleReducedBench!=='undefined'&&CDNationaleReducedBench?.vacancy(S))){const nativeMontes=nativeEspoirs.callUpProposed(S);if(nativeMontes.length)managerMessage('Des espoirs montent pour le match',(nativeMontes.length>1?nativeMontes.length+' jeunes du centre de formation complètent':'Un jeune du centre de formation complète')+' la feuille de 23 pour ce match : '+nativeMontes.map(id=>S.clubs[S.club].players.find(p=>p.id===id)?.name).filter(Boolean).join(', ')+'. '+(nativeMontes.length>1?'Ils retourneront':'Il retournera')+' au centre après la rencontre.','staff','team');}
        if(nativeAt22)nativeEspoirs.setOff(true);
        // Blessure à la séance lancée par ce coup d'envoi (séance pas encore faite) : si un poste reste vide faute de pro
        // apte, le centre de formation complète la feuille (comme « Appeler un espoir ») et le coup d'envoi repart (séance
        // déjà faite). Sinon, les blessés du jour nomment le refus (message clair plus bas).
        const nativeSeanceAvant=!!S.trained,nativeBlessesAvant=new Set(S.clubs[S.club].players.filter(p=>p.injury>0).map(p=>p.id));
        globalThis.nativeSeanceBlesses=[];
        try{beginMatch(nativePayload.reducedBench===true);
         if(!S.live&&!nativeAt22&&!nativeSeanceAvant&&S.trained&&sheetErrors().length){
          globalThis.nativeSeanceBlesses=S.clubs[S.club].players.filter(p=>p.injury>0&&!nativeBlessesAvant.has(p.id)).map(p=>p.name+' ('+p.pos+')');
          if(nativeEspoirs.callUpProposed(S).length&&!sheetErrors().length)beginMatch(false);
         }
        }finally{if(nativeAt22)nativeEspoirs.setOff(false);if(nativePayload.delegated===true)nativeSystems.domain('matchTalks').setDelegating(false);if(nativeDelegation)nativeDelegation.lineup=nativeLineupFlag;}
         }
        }finally{createRugbyMatch=nativeCreate;}
      }`);}finally{
       // VM timeouts skip its inner finally; restore without executing more VM code.
       ctx.createRugbyMatch=nativeCreate;
      }
       const feuilleMessage=historical?'':run('globalThis.nativeFeuilleMessage');
       if(!feuilleMessage&&hadFixture&&!run('!!S.live')){
        if(!historical)throw Error('Complète la feuille.');
        const blesses=JSON.parse(run('JSON.stringify(globalThis.nativeSeanceBlesses||[])'));
        if(blesses.length&&!reducedBench)throw Error('Blessure à la séance d’avant-match : '+blesses.join(', ')+' forfait, aucun remplaçant au poste. Effectue d’abord la séance (Entraînement), puis complète la feuille (Composition).');
        throw Error(reducedBench?'La feuille à 22 a changé après la préparation. Vérifie la composition et l’entraînement.':'Coup d’envoi refusé : vérifie la feuille à 23 et le calendrier.');
       }
     }else if(command==='tick'){
      if(!run('!!S.live'))throw Error('Aucun match en cours.');const steps=payload.steps??1;
      if(!Number.isInteger(steps)||steps<1||steps>120)throw Error('Nombre de pas invalide (1 à 120).');
      if(payload.minute!==undefined||payload.temps_forts!==undefined){
       // Direct en temps forts : un pas = une minute simulée, présentation à jour avant et après.
       if(!matchHighlights)throw Error('Temps forts non activés (repli CD_MATCH_TEMPS_FORTS=0).');
       if(payload.minute!==true||steps!==1)throw Error('Pas de minute invalide.');
       if(payload.temps_forts!==undefined){if(!matchDirect.NIVEAUX.includes(payload.temps_forts))throw Error('Niveau de temps forts inconnu.');matchHighlights=payload.temps_forts;}
       run('syncMatchPresentation(S.live);tick();if(S.live)syncMatchPresentation(S.live)');
      }else
      for(let i=0;i<steps;i++)run('tick()');
     }else if(command==='pause'){
      if(!run('!!S.live'))throw Error('Aucun match en cours.');if(payload.paused!==undefined&&typeof payload.paused!=='boolean')throw Error('Pause invalide.');
      run(payload.paused===false?'continueMatch()':'pauseMatch()');
     }else if(command==='delegate'){
      if(!run('!!S.live'))throw Error('Aucun match à déléguer.');
      // Mémorise le choix « Confier aussi la composition au staff » pour les prochains matchs délégués
      // (la feuille du match en cours est déjà jouée : elle se règle au coup d'envoi, begin_match { delegated }).
       if(payload.composition!==undefined){if(typeof payload.composition!=='boolean')throw Error('Choix de composition invalide.');run("if(feuilleMode()==='historique'&&S.manager?.delegation)S.manager.delegation.matchLineup=nativePayload.composition;");}
      run("nativeSystems.domain('matchTalks').setDelegating(true);nativeSystems.domain('matchTalks').observe('delegate');nativeSystems.domain('matchDelegation').setActive(true);");
      try{
      const delegateLoop="for(let steps=0;!S.live.finished;steps++){if(steps>=3000)throw Error('Limite de délégation atteinte.');if(S.live.paused)continueMatch();else tick();}";
      const historicalSave=ctx.save,delegateClock=clock;
      // Les saves intermédiaires restent privés à cette commande synchrone.
      // Une lecture inattendue impose un rejeu historique, jamais un faux flush.
      const deferredSave=run('(function(){if(S&&!validatingStartup)lastSaveError=false;})');
      deferredDelegateRead=false;ctx.save=deferredSave;deferredDelegateActive=true;
      // Direct de la sélection : le rejeu ci-dessous repartirait de S réel (priorState), pas de la bulle ; la lecture inattendue
      // y fait échouer la commande (bulle laissée à son état, S réel intact) au lieu d'écraser la bulle.
      try{run(delegateLoop);}catch(error){if(!deferredDelegateRead||selectionDirect)throw error;}
      finally{ctx.save=historicalSave;deferredDelegateActive=false;}
      if(deferredDelegateRead){
       if(selectionDirect)throw Error('Délégation du match de la sélection interrompue : relance « confier la fin ».');
       deferredDelegateRead=false;seed=priorSeed;clock=delegateClock;store=copyStore(priorStore);ctx.nativePrior=priorState();
       run('S=nativePrior.state;if(S?.live&&nativePrior.playback)MATCH_PLAYBACK.set(S.live,nativePrior.playback);pendingSave=null;lastSaveError=nativePrior.saveError;');
       run(delegateLoop);
      }
      }finally{run("nativeSystems.domain('matchTalks').setDelegating(false);nativeSystems.domain('matchDelegation').setActive(false);");}
     }else if(command==='finish_round'){
      run('nativeConfirmMatchResult()');
     }else if(['advance_pacific_preparation','advance_japan_preparation','advance_champ_preparation'].includes(command)){
      if(run('S.worldMode?.day!==undefined'))throw Error('Utilise l’avance journalière pour cette préparation.');
      if(!Number.isInteger(payload.fromWeek)||payload.fromWeek<0||payload.fromWeek>=46)throw Error('Semaine de préparation invalide.');
      const allowed=command==='advance_champ_preparation'
       ?"CDWorldCareer.edition(S)?.version===5&&CDWorldCareer.leagueId(S)==='champ'"
       :command==='advance_pacific_preparation'
        ?"(CDWorldCareer.edition(S)?.version??0)>=2&&CDWorldCareer.leagueId(S)==='srp'"
        :"(CDWorldCareer.edition(S)?.version??0)>=3&&['jlo-d1','jlo-d2'].includes(CDWorldCareer.leagueId(S))";
      const eligible=run(allowed+"&&S.round===nativePayload.fromWeek&&S.phase!=='ended'&&!S.live&&!nextMatch()&&S.worldMode.fixtures.some(f=>f.week>S.round&&(f.homeId===S.club||f.awayId===S.club))");
      if(!eligible)throw Error('Avance de préparation indisponible cette semaine.');
      // Advance only while the newly reached week has no required invitation.
      for(let i=0;i<4&&run("S.phase!=='ended'&&!S.live&&!nextMatch()");i++){
       // Règle du courrier (payload.courrier) : l’avance s’arrête aussi la semaine où un courrier arrive.
       const avant=payload.courrier===true?advanceSignal():null;
       const requiresPress=run('finishRound();nativeSystems.domain("press").observeInvitation();nativeSystems.domain("press").requiresConference()');
       if(requiresPress)break;
       if(avant&&continuer.arrivee(avant,advanceSignal())!==null)break;
      }
     }else if(command==='import'){
      if(typeof payload.text!=='string')throw Error('Texte JSON d’import requis.');
      if(Buffer.byteLength(payload.text,'utf8')>CHAMP_IMPORT_LIMIT_BYTES)throw Error('Fichier trop volumineux (24 Mio UTF-8 maximum).');
      run("pendingSave=parseSaveDocument(nativePayload.text);if(pendingSave.state.lnrMode)throw Error('Cette édition de carrière n’est pas prise en charge.');if(!nativeLegacyModes&&CDWorldEditions.forState(pendingSave.state)?.mode!=='world-champ')throw Error(nativeLegacyCareerMessage);");
      national.validate(national.read('pendingSave.state'),national.mandatLibre('pendingSave.state'));
      validateCalendarState(calendarState('pendingSave.state'));
      // La liaison validée dans la sauvegarde survit au repli de présentation du profil courant.
      // Après « Nouvelle carrière » annulée, le profil est vide mais la carrière lue vient d'être rangée.
      // La graine compte aussi : même texte, autre graine = autre suite de la partie (une restauration rétablit celle de la copie).
      const reloadFrom=request.command==='import'&&!peek('!!S')?options.archivedCareer?.(dataDir):{text:priorStateText,seed:priorSeed};
      reloadStateText=reloadFrom?.text??null;
      const beforeImport=protectCurrent(restoring?'restauration':'import',priorSeed,priorClock);
      if(restoring){seed=restoring.seed;clock=restoring.clock;}
      reloadSameSeed=Number.isInteger(reloadFrom?.seed)&&(reloadFrom.seed>>>0)===(seed>>>0);
      if(typeof beforeImport==='string')ctx.nativeBeforeImportText=beforeImport;
      try{
       run("if(!confirmSaveImport())throw Error('Import annulé : sauvegarde impossible.');");
       reloadingUnchanged=reloadSameSeed&&typeof reloadStateText==='string'&&reloadStateText===store['bdt-v1'];
       run("normalizeAcademyPotential(S);nativeCorrigerContrats();nativeStadesDuJeu(S);nativeFeuilleReprise();nativeReprendreOffresVente(S);nativeSystems.domain('clubWorld').recoverHistory(S);nativeSystems.domain('clubStrategy').resumePresidentObjective();");
       if(replay?replay.centreActif===true:centreVoulu())run('nativeCentreParDefaut()');
      }
      finally{delete ctx.nativeBeforeImportText;}
      if(options.dailyCalendar)run('nativeEnableDailyCalendar()');
      if(ctx.nativeReglesDettesJournal===REGLES_DETTES_JOURNAL)reprendreFinances();
     }
     extra=ctx.nativeKnowledgeReceipt??null;
     if(replay&&command==='reprise_choose'){
      ctx.nativeRepriseReplay=replay;
      try{extra=run('nativeSystems.domain("reprise").execute(nativeCommand,nativePayload,nativeRepriseReplay)');}
      finally{delete ctx.nativeRepriseReplay;}
     }else if(command==='calendar_follow_assistant'){
      // Charges de la semaine en cours ; la semaine elle-même est posée à la projection du calendrier (refus : annulé).
      ctx.nativePayload=payload;run('nativeSystems.domain("weekProgram").chargesAdjoint(nativePayload.weekStart)');
     }else if(SYSTEM_COMMANDS.has(command)){ctx.nativeCommand=command;extra=run('nativeSystems.execute(nativeCommand,nativePayload)');}
     else if(['set_collective_focus','set_opponent_level','set_delegation','set_development_focus','promote_academy','scout_mission','set_lineup','set_tactics','set_penalty_policy','set_consignes','appliquer_staff','set_role_direct','cri','set_player_load','set_intensite_auto','appliquer_avis_kine','recruit','extend_contract','transfer_budget_extension','salary_budget_shift','salary_budget_extension','next_season','substitute','promote_cover','sale_list','sale_answer','precontract_offer','recap_contract'].includes(command)){ctx.nativeCommand=command;extra=run('nativeGestion(nativeCommand,nativePayload)');}
     }finally{if(selectionDirect)run('CDSelectionDirect.sortir()');}
     // Un ancien journal Monde pouvait avoir déjà validé le résultat en quittant le vestiaire.
     // Reconstituer la confirmation avant que la presse et les autres observateurs lisent la carrière.
     if(replay&&replay.bilan!==true&&debrief(command,payload)&&peek('S.worldMode?.day!==undefined'))run('nativeConfirmMatchResult()');
     if(command==='new_career'){
      run('CDNativeAcademyGroups.start(S)');
      ctx.nativeCreationVariation={version:1,seed:priorSeed,varyCurrent:payload.varyCurrent??true};
      run('nativeProfessionalDepth.fill(S);nativeCareerVariation.apply(S,nativeCreationVariation);nativeAttributeStore.complete(S);');
      // Élite stable (pyramide.json « releveDepart », marque eliteStable) : plus de grands potentiels chez les 17-19 ans du monde de départ.
      run('nativePotentialEvolution.releveDepart(S)');
      // Visages sans doublon dans un club (visages-clubs.cjs) : carrières créées depuis le 17/12/2026 ; le journal porte la marque `visagesClub`.
      if(replay?replay.visagesClub===true:process.env.CD_VISAGES_CLUB!=='0')run('S.visagesClub=1');
      // Visages jeunes des moins de 20 ans (visages-jeunes.cjs), avant les autres : les portraits jeunes leur vont d'abord.
      if(replay?replay.visagesJeunes===true:jeunesVoulus())run('if(CDWorldCareer.active(S))S.visagesJeunes=1');
      // Un visage par personne (visages-personnes.cjs) : l'effectif de départ d'abord, comme l'aperçu du choix du club.
      if(replay?replay.visagesUnis===true:unisVoulus())run('if(CDWorldCareer.active(S))S.visagesUnis=1');
      visagesPersonnes.depart(run('S'),portraitLooks);
      visagesJeunes.assurer(run('S'),portraitLooks);
      visagesClubs.assurer(run('S'),portraitLooks);
      // Défis de période du conseil (defis-conseil.cjs) : carrières créées depuis le 19/12/2026 ; le journal porte la marque `defisConseil`.
      if(replay?replay.defisConseil===true:process.env.CD_DEFIS_CONSEIL!=='0')run('nativeSystems.domain("defisConseil").activer(S)');
      // Renvoi par le conseil (renvoi-manager.cjs) : carrières créées dans la partie du joueur depuis le 22/12/2026 ; tests : `renvoiManager: true`.
      // La ligne de création ne porte la marque `renvoiManager` que si l'état est posé (journalAppend).
      if(replay?replay.renvoiManager===true:options.renvoiManager??options.partieJoueur===true)run('nativeSystems.domain("renvoiManager").activer(S)');
      // Centre de formation toujours activé (30/12/2026) ; le journal porte la marque `centreActif`.
      if(replay?replay.centreActif===true:centreVoulu())run('nativeCentreParDefaut()');
      // Jugement du conseil après la dernière journée (29/12/2026) : même porte ; tests : `jugementSaison: true` avec `renvoiManager: true`.
      if(replay?replay.jugementSaison===true:options.jugementSaison??options.partieJoueur===true)run('nativeSystems.domain("renvoiManager").jugerSaisons(S)');
      // Réputation nourrie par le parcours (30/12/2026) : même porte, marque `reputationParcours` ; tests : `reputationParcours: true`.
      if(replay?replay.reputationParcours===true:options.reputationParcours??options.partieJoueur===true)run('nativeSystems.domain("reputationManager").activer(S)');
      // Consignes de match gardées et brassard (consignes-capitaine.cjs) : carrières créées depuis le 22/12/2026 ; marque `consignesCapitaine`.
      // `nativeAncienConsignesCapitaine` (journal-marques.cjs) : création d'avant, rien de posé.
      if(ctx.nativeAncienConsignesCapitaine!==true&&(replay?replay.consignesCapitaine===true:process.env.CD_CONSIGNES_CAPITAINE!=='0'))run('nativeSystems.domain("consignesCapitaine").activer(S)');

      // Suspensions après carton (suspensions.cjs) : carrières créées dans la partie du joueur depuis le 07/12/2026 ;
      // les carrières déjà commencées restent sans. Carrières de test : `suspensionsCartons: true`.
      if(options.suspensionsCartons??options.partieJoueur===true)run('CDDiscipline.creer(S,nativeCreationVariation.seed)');
      // Imprévus (imprevus-carriere.cjs) : même règle, carrières créées dans la partie du joueur ; tests : `imprevus: true`.
      if(options.imprevus??options.partieJoueur===true)run('S.imprevusVersion=1');
      // Dilemmes de gestion (dilemmes-carriere.cjs) : carrières créées depuis le 19/12/2026 ; le journal porte la marque `dilemmes`,
      // un ancien journal (sans marque) se rejoue sans dilemme. Tests : `dilemmes: true`.
      if(replay?replay.dilemmes===true:(options.dilemmes??options.partieJoueur===true)&&process.env.CD_DILEMMES!=='0')run('S.dilemmesVersion=1');
      // Courrier sans limite par jour (club-mail.cjs plafondJour ; décision de Léo du 22/12/2026 : « on peut retirer la limite ») :
      // carrières créées depuis dans la partie du joueur ; le journal porte la marque `courrierSansLimite`, un ancien journal (sans
      // marque) se rejoue avec la limite. Carrières déjà commencées et carrières de test : limite de 3 gardée, sauf `courrierSansLimite: true`.
      // Version 2, marque `courrierSansPlafond` (23/12/2026) : aucune lettre évincée, ni par semaine ni par joueur ; journal sans elle : version 1.
      if(replay?replay.courrierSansLimite===true:(options.courrierSansLimite??options.partieJoueur===true))run('if(CDWorldCareer.active(S))S.courrierSansLimite={version:'+(replay&&replay.courrierSansPlafond!==true?1:2)+'};');
      // Rôle promis au contrat sanctionné (role-contrat.cjs) : carrières nouvelles ; marque de journal `rolesPromis`. Tests : `rolesPromis: true`.
      if(replay?replay.rolesPromis===true:options.rolesPromis??options.partieJoueur===true)run('if(CDWorldCareer.active(S))S.rolesPromis={version:1};');
      // Entraînement et centre de formation à vrais choix (choix-formation.cjs, 22/12/2026) : même règle, marque `choixFormation`.
      // Tests : `choixFormation: true`.
      if(replay?replay.choixFormation===true:options.choixFormation??options.partieJoueur===true)run('S.choixFormation=1');
      // Prix de fidélisation selon la valeur du jeune (24/12/2026) : même règle, marque `prixFidelisation`. Tests : `prixFidelisation: false` = prix d'avant.
      if(replay?replay.prixFidelisation===true:options.prixFidelisation??options.choixFormation??options.partieJoueur===true)run('if(S.choixFormation===1)S.prixFidelisation=1');
      // Préparation collective de départ (28/12/2026, audit match) : les clubs adverses en préparent toujours une, un manager qui n'a
      // rien réglé jouait sans ; les carrières neuves de la partie du joueur partent sur la défense ; marque `prepaDepart`. Tests : `prepaDepart: true`.
      if(replay?replay.prepaDepart===true:options.prepaDepart??options.partieJoueur===true)run("if(CDWorldCareer.active(S))S.collectiveFocus='defence';");
      // Option « Qualités des joueurs » (notation façon FM) : en fourchette tant que le staff ne les a pas assez suivis
      // (player-knowledge.cjs, suivi). Absente = « Précises » (défaut, carrières d'avant).
      // Identité du manager (identite-manager.cjs) : absente = carrière d'avant, rien ne change.
      if(ctx.nativeIdentiteManager){run('S.identiteManager=JSON.parse('+JSON.stringify(JSON.stringify(ctx.nativeIdentiteManager))+')');delete ctx.nativeIdentiteManager;}
      // Le passé choisi compte (passe-manager.cjs, 31/12/2026) : carrières créées avec une identité dans la partie du joueur ; marque
      // `passeManager`, portée ensuite par S.passeManager. Tests : `passeManager: true`.
      if(replay?replay.passeManager===true:options.passeManager??options.partieJoueur===true)run('nativeSystems.domain("passeManager").activer(S)');
      // Diplômes à passer en carrière (diplomes-manager.cjs, 31/12/2026) : même porte, marque `diplomesManager`. Tests : `diplomesManager: true`.
      if(replay?replay.diplomesManager===true:options.diplomesManager??options.partieJoueur===true)run('nativeSystems.domain("diplomesManager").activer(S)');
      // Attributs communs du staff (attributs-staff.cjs, 31/12/2026) : même porte, marque `attributsStaff`. Tests : `attributsStaff: true`.
      if(replay?replay.attributsStaff===true:options.attributsStaff??options.partieJoueur===true)run('nativeSystems.domain("attributsStaff").activer(S)');
      // Attributs du manager (attributs-manager.cjs, 31/12/2026) : même porte, marque `attributsManager`. Tests : `attributsManager: true`.
      if(replay?replay.attributsManager===true:options.attributsManager??options.partieJoueur===true)run('nativeSystems.domain("attributsManager").activer(S)');
      if(payload.qualites==='fourchette')run("S.qualitesJoueurs={version:1,mode:'fourchette',debut:{season:S.season,week:S.worldMode?.week??S.franceMode?.week??S.round??0}}");
      // Budget de saison réaliste (salaires par niveau, budget du club, centre de formation) : activé par défaut
      // pour les carrières créées (décision de Léo du 13 novembre). CD_SALAIRES_PAR_NIVEAU=0 le coupe (tests,
      // comparaisons). Les carrières déjà commencées gardent leur économie : la marque S.startingSalaries ne se
      // pose qu'ici, à la création (voir docs/salaires-par-niveau-20261111.md, « Activation par défaut »).
      // Règlement officiel 2026-27 (plafond salarial par saison, JIFF des promus et barème des retraits) : carrières créées
      // depuis le 07/12/2026 dans la partie du joueur (comme la feuille). Posée avant les salaires de départ, qui lisent le
      // plafond. Carrières de test (createBridge sans partieJoueur) : anciennes règles, sauf `reglesOfficielles: true`.
      if(options.reglesOfficielles??options.partieJoueur===true)run('if(CDWorldCareer.active(S))S.reglesOfficielles={version:1};');
      // Joker médical (joker-medical.cjs) : même porte, carrières nouvelles seulement.
      if(options.jokerMedical??options.partieJoueur===true)run('if(CDWorldCareer.active(S))S.jokerMedical={version:1,absences:{},contrats:[],dossiers:{},refus:{}};');
      // Dernier jour des transferts (dernier-jour-mutations.cjs, 08/12/2026) : marqueur posé à la création seulement, dans la
      // partie du joueur ; les carrières d'avant (et de test, sauf `dernierJourTransferts: true`) restent sans.
      if(options.dernierJourTransferts??options.partieJoueur===true)run('if(CDWorldCareer.active(S))S.dernierJourTransferts={version:1};');
      // Salaires crédibles et jeunes du centre sous les pros (starting-salaries.cjs, 28/12/2026) : carrières créées depuis dans la
      // partie du joueur ; marque `salairesCredibles`. Posée avant les salaires de départ, qui la lisent. Tests : `salairesCredibles: true`.
      if(replay?replay.salairesCredibles===true:(options.salairesCredibles??options.partieJoueur===true)&&process.env.CD_SALAIRES_PAR_NIVEAU!=='0')run('if(CDWorldCareer.active(S)){S.salairesCredibles=1;nativeStartingSalaries.jeunesSousLesPros([{pros:S.clubs[S.club].players,jeunes:S.development.academy},...S.aiRoster.academies.map(a=>({pros:S.clubs[a.clubId].players,jeunes:a.players}))],youthSkillsAtLevel);}');
      // Marge de salaires au départ (starting-salaries.cjs, 29/12/2026) : le club joué garde de la place sous sa limite et
      // ses joueurs prolongent à l'échelle du club. Carrières créées dans la partie du joueur ; tests : `margeSalaires: true`.
      if(replay?replay.margeSalaires===true:(options.margeSalaires??options.partieJoueur===true)&&process.env.CD_SALAIRES_PAR_NIVEAU!=='0')run('if(CDWorldCareer.active(S))S.margeSalaires=1;');
      // Éclosions d'été (pyramide.json « eclosion », potential-evolution.cjs, 30/12/2026) ; marque `eclosionsJeunes`. Tests : `eclosionsJeunes: true`.
      if(replay?replay.eclosionsJeunes===true:options.eclosionsJeunes??options.partieJoueur===true)run('if(CDWorldCareer.active(S))S.eclosions=1;');
      // Mutations des promus (ai-roster-cycle.js, 29/12/2026) ; marque `mutationsPromus`. Tests : `mutationsPromus: true`.
      if(replay?replay.mutationsPromus===true:options.mutationsPromus??options.partieJoueur===true)run('if(CDWorldCareer.active(S))S.mutationsPromus=1;');
      // Fenêtre d'achat du club du manager promu (fenetre-promu.cjs, 30/12/2026) ; marque `achatsPromu`. Tests : `achatsPromu: true`.
      if(replay?replay.achatsPromu===true:options.achatsPromu??options.partieJoueur===true)run('if(CDWorldCareer.active(S))S.achatsPromu={version:1};');
      // Clubs gérés endettés : ils visent l'équilibre jusqu'à avoir remboursé (club-budget.cjs, 30/12/2026) ; marque `dettesEquilibre`.
      // Tests : `dettesEquilibre: true`.
      if(replay?replay.dettesEquilibre===true:options.dettesEquilibre??options.partieJoueur===true)run('if(CDWorldCareer.active(S))S.dettesEquilibre=1;');
      if(process.env.CD_SALAIRES_PAR_NIVEAU!=='0')run("if(budgetFrance()||budgetMonde()){nativeStartingSalaries.apply(S,budgetForces(),nativeLeagueEconomy,budgetLimites(true));budgetMassesTenues();[...S.economy.freeAgents,...S.market].forEach(budgetValeur);budgetOuvrir(true);}");
      // Budget des salaires du conseil (budget-salaires.cjs, 28/12/2026) : carrières créées dans la partie du joueur ; tests : `budgetSalaires: true`.
      if(replay?replay.budgetSalaires===true:options.budgetSalaires??options.partieJoueur===true)run('budgetSalairesCreer()');
      // Poids des leviers d'argent (poids-leviers.cjs, 29/12/2026) : même porte ; tests : `poidsLeviers: true`.
      if(replay?replay.poidsLeviers===true:options.poidsLeviers??options.partieJoueur===true)run('poidsLeviersCreer(nativeCreationVariation.seed)');
      run('if(nativePayload.feuille!==undefined)reglerFeuille(nativePayload.feuille);feuilleDepart();');
      // Directions des clubs gérés : carrières mondiales nouvelles seulement ; CD_DIRECTIONS_CLUBS=0 les coupe.
      if(process.env.CD_DIRECTIONS_CLUBS!=='0')run('nativeClubDirections.create(S,nativeCreationVariation.seed)');
      delete ctx.nativeCreationVariation;
      // Début de carrière Monde : lundi 13 juillet 2026 (club seul ; les rôles de sélection gardent leur agenda).
      // Marqueur du calendrier des sélections (avant-saison.cjs) : le sélectionneur seul les joue dès le 13/07 ; le club
      // (« ouverture » : sélections à l'ouverture comme avant, retirées au jour du jeu s'il prend une sélection seule avant le
      // 17/08, lot B) ; le double poste (hors lot, sans avant-saison) ne change pas. Sélectionneur seul avec un départ choisi
      // (« start », jamais envoyé par l'écran pour lui) : comme avant le lot A, ni avant-saison ni marqueur.
      if(payload.nationalRole==='nation'){if(payload.start===undefined)run("CDPreseason.create(S,'avant-saison')");}
      else if(payload.nationalRole===undefined||payload.nationalRole==='club')run("CDPreseason.create(S,'ouverture')");
      // Départ de la partie (reprise.cjs) : juillet par défaut, date du club, ou veille de la 1re journée.
      // Sans « start » (outils, tests hérités, intégrations), la carrière s'ouvre comme avant, le 17 août,
      // sans préparation choisie : les séquences figées restent identiques. L'écran de création l'envoie toujours.
      ctx.nativeRepriseStart=payload.start??null;
      // Programme de pré-saison (programme-presaison.cjs, 25/12/2026) : carrières avec leur reprise ; marque `preSaison`. Tests : `preSaison: true`.
      if(ctx.nativeRepriseStart&&(replay?replay.preSaison===true:options.preSaison??options.partieJoueur===true))run('if(CDWorldCareer.active(S))S.preSaison=1');
      // Libres de valeur dès le début (choix de Léo du 28/12/2026, ai-roster-cycle.js) ; marque `libresDebut`. Tests : `libresDebut: true`.
      const libresDebut=replay?replay.libresDebut===true:options.libresDebut??options.partieJoueur===true;
      if(ctx.nativeRepriseStart&&run("CDWorldCareer.active(S)&&!!CDReprise.create(S,nativeRepriseStart)&&nativeRepriseStart==='veille'")){
       // Préparation gérée par le staff : semaines simulées jusqu'à la veille de la 1re rencontre.
       for(let i=0;i<12&&run("S.phase!=='ended'&&!S.live&&!nextMatch()");i++){run('finishRound();nativeSystems.domain("press").observeInvitation();');}
       run(`if(S.worldMode.day!==undefined){const f=CDWorldCareer.userFixture(S);for(let i=0;f&&i<7;i++){const d=CDWorldCareer.dailyStatus(S),today=CDWorldCareer.calendarToday(S);if(!d.canAdvance||new Date(Date.parse(today+'T00:00:00Z')+86400000).toISOString().slice(0,10)>=f.date)break;CDWorldCareer.advanceDay(S,today);}}`);
      }
      delete ctx.nativeRepriseStart;
      // Carrière commencée la veille : le premier dilemme attend le premier match (décision de Léo, 31/12/2026) ; marque `dilemmeApresMatch`.
      if(ctx.nativeAncienDilemmeVeille!==true&&run("S.dilemmesVersion===1&&S.reprise?.start==='veille'"))run('S.dilemmesApresMatch=1');
      // Occasions de marché (demande de Léo du 28/12/2026, ai-roster-cycle.js) ; marque `occasionsMarche`. Tests : `occasionsMarche: true`.
      if(replay?replay.occasionsMarche===true:options.occasionsMarche??options.partieJoueur===true)run('if(CDWorldCareer.active(S))S.occasions={graine:'+(seed>>>0)+'}');
      if(libresDebut)run('if(CDWorldCareer.active(S)){S.libresDebut={depart:S.preseason?.today??CDWorldCareer.calendarToday(S),passage:0};S.libresPreferences=1;}');
      // Départ serein (jauge-conseil.cjs, décision de Léo du 28/12/2026) ; marque `departSerein`. Tests : `departSerein: true`.
      // Posé après les budgets de la première saison, qui restent ceux d'une confiance de 60.
      if(replay?replay.departSerein===true:options.departSerein??options.partieJoueur===true)run("if(CDWorldCareer.active(S)){nativeSystems.domain('jaugeConseil').depart();nativeSystems.domain('jaugeConseil').caisseDepart();}");
     }
     else if(command==='next_season'){run('CDNativeAcademyGroups.afterSeason(S,'+previousAcademyClub+');');national.reprendreClub();}
     // Sélectionneur seul : les candidatures de club s'activent une fois, sur une commande qui fait avancer la carrière ou
     // change le mandat (jamais sur un affichage ni une sauvegarde : la carrière ne change pas sans action).
     if(advancesCareer||command==='national_take_job')national.ouvrirCandidatures();
     if(command==='new_career'||command==='import')national.initialize(seed,command==='new_career'?payload:null,
      // Annonce de la liste du sélectionneur (22/12/2026) : carrières créées dans la partie du joueur ; tests : `annonceListe: true`.
      {annonceListe:command==='new_career'&&(replay?replay.annonceListe===true:(options.annonceListe??options.partieJoueur===true)),
      // Match dirigé en direct par le sélectionneur sans club (22/12/2026) : même règle ; tests : `directSelectionSeul: true`.
       directSelectionSeul:command==='new_career'&&(replay?replay.directSelectionSeul===true:(options.directSelectionSeul??options.partieJoueur===true))});
     // Reprise choisie : le plan de la saison se fige dès que l'avant-saison s'achève (jour suivant, avance).
     run('if(S)CDReprise.sync(S)');
     updatePressPolicy();
     if(advancesCareer||command==='new_career'||command==='import')run('nativeSystems.domain("press").observeInvitation(nativePressPrevious,'+(command==='new_career')+','+(command==='new_career'&&(replay?replay.presseArrivee===true:presseArrivee()))+');');
     ctx.nativeKnowledgeVerify=stablePlayers==='verify';
     run(`if(nativeKnowledge.observe(S,nativeKnowledgeBefore,nativeKnowledgeCommand,nativePayload,{observedPlayerIds:nativeKnowledgeCommand==='academy_center_scout'?(nativeSystems.domain('academyPathways').project().centers||[]).find(c=>c.id===nativePayload.centerId)?.candidates.map(p=>p.id)||[]:[],regionPlayerIds:nativeKnowledgeCommand==='academy_discover'?nativeSystems.domain('academyPathways').regionSeen():[]})&&nativeKnowledgeVerify)throw Error('Commande déclarée sans effet sur les joueurs : connaissance nouvelle ('+nativeKnowledgeCommand+').');`);
     run("nativeSystems.domain('matchTalks').observe(nativeCommand);nativeSystems.domain('sceneInvitations').observe(nativeCommand);nativeSystems.domain('clubMeetings').observe(nativeCommand,nativePayload);");
     // Météo du prochain match du club fixée dès la veille (world-career.cjs), quelle que soit la commande qui y
     // mène (jour suivant, fin d'avant-saison, reprise choisie, chargement) ; jamais pendant un match.
     run("if(S&&typeof CDWorldCareer!=='undefined'&&typeof CDWorldCareer.fixerMeteo==='function')CDWorldCareer.fixerMeteo(S);");
     // Courrier du club (club-mail.cjs) : une réception par jour de calendrier ; seule la boîte est écrite.
     // Prolongations confiées au directeur sportif (mars à juin) : décisions du jour, avant le courrier qui les annonce.
     run("if(typeof dsContratsObserver==='function')dsContratsObserver();if(typeof dsStaffObserver==='function')dsStaffObserver();");
     // Liste élite des Bleus et plans de doublon en attente (doublons.cjs) : avant le courrier qui s'en sert.
     run("nativeSystems.domain('doublons').observe();");
     // Relais de la semaine de doublon posés la semaine du match (semaine-doublon.cjs) ; rien sans la marque.
     run("nativeSystems.domain('semaineDoublon').observe();");
     // Fragilité des joueurs créés (fragilite.cjs) : tirée à la création, posée aussi sur les anciennes carrières.
     run("nativeSystems.domain('fragilite').observe();");
     // Familiarité au poste (familiarite-poste.cjs) : valeur de départ posée sur les joueurs créés et les anciennes carrières.
     run("nativeSystems.domain('familiarite').observe();");
     // Agents de joueurs nommés (agents-joueurs.cjs) : annuaire posé à la création et sur les anciennes carrières, relation
     // et caractère de l'agent repris des anciennes sauvegardes (S.tonAgent version 1 → 2).
     run("nativeSystems.domain('agentsJoueurs').observe();");
     // Règle « Auto » par forme (dist/development.js) : posée à la création et sur les anciennes carrières (clé toujours
     // présente : les lectures mémorisées de la projection restent valides d'une commande à l'autre).
     run("if(S&&typeof intensiteAutoValide==='function'&&!intensiteAutoValide(S.intensiteAuto))S.intensiteAuto=INTENSITE_AUTO_DEFAUT.slice();");
     // Relevé mensuel des qualités (releve-qualites.cjs) : premier relevé à la création et au chargement d'une ancienne carrière.
     run("nativeSystems.domain('releveQualites').observe();");
     // Rôle promis au contrat (role-contrat.cjs) : enregistré pour chaque nouveau contrat du club et, au premier passage,
     // pour les contrats des anciennes carrières ; jamais après une commande déclarée sans effet sur les joueurs.
     if(!stateVersions.untouched(command,payload).includes('clubs'))run("nativeSystems.domain('roleContrat').observe();");
     // Clause libératoire payée par un club géré (clauses-contrat.cjs) : période des mutations, une semaine tirée, rare.
     if(advancesCareer)run("nativeSystems.domain('clausesContrat').observe();");
     // Recrue arrivée à date différée après une négociation donnant-donnant (nego-donnant.cjs) : ses clauses sont posées.
     if(advancesCareer)run("if(S&&S.negoDonnant)nativeSystems.domain('negoDonnant').observe();");
     // Dernier jour des transferts (dernier-jour-mutations.cjs) : offres et rumeurs du dernier jour, clôture le lendemain ;
     // avant le courrier qui l'annonce. Sans le marqueur de création : rien.
     if(advancesCareer)run("if(typeof djObserver==='function')djObserver();");
     // Mouvements du 1er juillet (calendrier-mutations.cjs, calJuilletObserver) : pré-contrats, achats, ventes, retours de prêt et salaires
     // des prolongations du directeur sportif s'exécutent à la date annoncée ; avant la mémoire des joueurs et le courrier du jour.
     // Ligne de journal sans marque `juillet` : rien (ancien rejeu).
     if(advancesCareer)run("if(typeof calJuilletObserver==='function')calJuilletObserver();");
     // Été de la montée du club du manager (fenetre-promu.cjs) : dates et courrier à l'ouverture, achats des autres promus et du
     // directeur sportif, fermeture ; rien sans fenêtre.
     // Aussi après les avances de l'été (« Semaine suivante », « Aller à l'ouverture du calendrier »), qui ne sont pas des journées.
     if(advancesCareer||command==='preseason_advance'||command==='reprise_advance')run("if(S?.achatsPromu?.fenetre)promuObserver();");
     // Libres de valeur du début de première saison (ai-roster-cycle.js) : les clubs gérés se servent jour après jour ; rien sans
     // S.libresDebut, posé à la création. Avant la mémoire des joueurs et le courrier du jour.
     if(!stateVersions.untouched(command,payload).includes('clubs'))run("if(S&&S.libresDebut)aiRosterLibresDebut();");
     // Occasion de marché de la saison (ai-roster-cycle.js), rare et à date tirée de la carrière ; rien sans S.occasions.
     if(advancesCareer)run("if(S&&S.occasions)aiRosterOccasionObserver();");
     // Historique des blessures et tests de reprise d'avant-match (tests-physiques.cjs) : avant le courrier du médecin.
     run("nativeSystems.domain('testsPhysiques').observe();");
     // Blessures de la saison du club (blessures-saison.cjs) : incidents du direct, rechutes, décisions médicales, nouvelle saison.
     run("nativeSystems.domain('blessuresSaison').observe();");
     // Imprévus (imprevus-carriere.cjs) : suites à leur date puis ouverture du jour ; inactif sans S.imprevusVersion.
     run("nativeSystems.domain('imprevus').observe();");
     // Dilemmes de gestion (dilemmes-carriere.cjs) : suites à leur date puis ouverture du jour ; inactif sans S.dilemmesVersion.
     run("nativeSystems.domain('dilemmes').observe();");
     // Joueurs passés au club (memoire-joueurs.cjs) : arrivées, départs, montants du grand livre ; seulement après une commande
     // qui peut toucher les clubs (aucun mouvement possible sinon).
     if(!stateVersions.untouched(command,payload).includes('clubs'))run("nativeSystems.domain('memoireJoueurs').observe();");
     // Liste de suivi (liste-suivi.cjs) : adopte les anciennes étoiles et note le dernier mouvement des joueurs suivis ; sans joueur suivi, n'écrit rien.
     if(!stateVersions.untouched(command,payload).includes('clubs'))run("nativeSystems.domain('listeSuivi').observe();");
     // Joker médical (joker-medical.cjs) : absences, retenue du blessé et départs, avant le courrier du médecin.
     if(!stateVersions.untouched(command,payload).includes('clubs'))run("nativeSystems.domain('jokerMedical').observe();");
     // Prêts entrants (prets-entrants.cjs) : les empruntés arrivés à échéance repartent, avant le courrier du jour.
     if(!stateVersions.untouched(command,payload).includes('clubs'))run("nativeSystems.domain('pretsEntrants').observer();");
     // Recherches ciblées « comme FM » (recherche-ciblee.cjs) : réponses du jour, avant le courrier ; rien sans recherche en cours.
     if(advancesCareer)run("nativeSystems.domain('rechercheCiblee').observer();");
     // Recrutement confié au staff (responsabilites.cjs) : avant le courrier, une offre refusée n'en crée aucun.
     if(advancesCareer)run("nativeSystems.domain('responsabilites').recrutement();");
     // Conseil du lundi (renvoi-manager.cjs) : avant le courrier du jour ; rien sans S.renvoi.
     // Saison finie notée dans le parcours du manager avant ce jugement, lettre d'un club après lui (reputation-manager.cjs) ; rien sans S.parcoursManager.
     run("nativeSystems.domain('reputationManager').observe();nativeSystems.domain('renvoiManager').observe();nativeSystems.domain('reputationManager').inviter();");
     run("nativeSystems.domain('clubMail').observe(nativeCommand);");
     // Arrivée dans un club : lettres de présentation et promesse au président (courrier-arrivee.cjs), en plus du courrier du jour.
     run("nativeSystems.domain('arriveeClub').observe(nativeCommand);");
     // Lettres nées du passé du manager et style joué (passe-manager.cjs), après le courrier du jour ; rien sans S.passeManager.
     run("nativeSystems.domain('passeManager').observe();");
     // Cours et examen du diplôme en cours (diplomes-manager.cjs) ; rien sans formation.
     run("nativeSystems.domain('diplomesManager').observe();");
     // Attributs du manager : actes de la commande, hausses (attributs-manager.cjs) ; rien sans S.attributsManager.
     run("nativeSystems.domain('attributsManager').observe(nativeCommand);");
     // Défis de période du conseil (defis-conseil.cjs) : clôtures et proposition de la semaine, après le courrier du jour (la
     // lettre du président respecte le plafond du jour, sinon elle attend le lendemain) ; inactif sans S.defisConseil.
     run("nativeSystems.domain('defisConseil').observe();");
     // Responsabilités confiées au staff (responsabilites.cjs) : après le courrier du jour, avant l'arrêt de « Continuer » ;
     // rien sans tâche confiée.
     if(advancesCareer)run("nativeSystems.domain('responsabilites').observe();");
     if(advancesCareer||command==='responsabilite')semaineConfiee(command==='responsabilite'&&payload?.key==='qui:seances');
     // Rendez-vous médicaux des joueurs partis ou guéris pendant cette commande (club-meetings.cjs), une fois tous les départs du jour faits.
     if(!stateVersions.untouched(command,payload).includes('clubs'))run("nativeSystems.domain('clubMeetings').expirer();");
      // Reprendre le réglage d'avant le repos après les soins, les rechutes et le calendrier médical.
      if(!stateVersions.untouched(command,payload).includes('clubs'))run('if(S&&typeof CDTrainingPlansV67==="object")for(const p of S.clubs?.[S.club]?.players||[])CDTrainingPlansV67.restoreAfterInjury(p);');
     // Maillots reposés (position-aptitudes.cjs) : oubliés une fois leur match joué.
     run("if(S&&typeof nativePositionAptitudes!=='undefined')nativePositionAptitudes.oublierRepos?.();");
     // Freinage de la montée du moral, sur le gain net de la commande, avant sauvegarde. Ni nouvelle carrière ni carrière relue.
     if(moralAvant&&!['new_career','import'].includes(command)&&!restoring){ctx.nativeMoralAvant=moralAvant;try{run('nativeSystems.domain("moralVestiaire")?.freiner(...JSON.parse(nativeMoralAvant))');}finally{delete ctx.nativeMoralAvant;}}
     if(savesDeferred){ctx.save=realSave;savesDeferred=false;realSave=null;}
     // Reprise avant le match : le coup d'envoi garde l'état d'avant lui (texte, graine, horloge) ; le match validé
     // (ou la carrière remplacée) le libère, et la carrière réelle est alors enregistrée en entier.
     if(matchResume){
      const openAfter=matchOpenNow();
      if(!openAfter){closesMatch=!!preMatch||(openBefore&&command==='finish_round');preMatch=null;matchResumeNotice=null;}
      else if(!openBefore&&command==='begin_match'&&typeof priorStateText==='string')preMatch={seed:priorSeed,clock:priorClock,text:priorStateText,validated:false,committed:null};
      else if(command==='import'||command==='new_career'){preMatch=null;matchResumeNotice=legacyMatchNotice();}
     }
     mark('commande');
     // Jeunes apparus pendant cette commande (nouvelle génération, remplaçants du centre) : leur visage est posé tout de suite.
     visagesJeunes.assurer(peek("typeof S==='undefined'?null:S"),portraitLooks);
     // Dirigeants et staff arrivés pendant cette commande.
     visagesStaff();
     // Décision regroupée (voir COALESCING) : sa validation stricte n'est pas sautée, même un jour de semaine.
     if(advancesWithinWeek){if(!sessionDay){run('save()');if(coalescing)validerCarriere(coalescing.full,command);if(memoDomains&&coalescing?.full!==true)run('nativeSectionsFresh=true');}}
     // Validation complète (sans reprise des sections) à la création, à l'import et à chaque fin de semaine ou
     // de saison ; entre deux, les sections dont le texte sauvegardé n'a pas changé ne sont pas reparcourues.
     // Joueurs de complément créés ici, après les observateurs : fragilité et familiarité posées tout de suite (sinon la
     // commande suivante, même sans effet sur les joueurs, les ajouterait au document sauvegardé).
     else{run('budgetAvantProfondeur();nativeProfessionalDepth.fill(S);budgetProfondeur();');visagesJeunes.assurer(run('S'),portraitLooks);visagesClubs.assurer(run('S'),portraitLooks);run('nativeAttributeStore.complete(S,nativeAttributeBaseline,'+liveOnly+');nativeSystems.domain("fragilite").observe();nativeSystems.domain("familiarite").observe();nativeSystems.domain("matchTalks").settle();');mark('completion');
      // Décision différée : seul l'effet visible de save() sur la projection (indicateur d'échec) est appliqué ici.
      if(defer)peek('if(S&&!validatingStartup)lastSaveError=false;');
      // Jour différé : validation stricte après la réponse ; le texte assemblé ici sert à la projection et à la copie
      // d'annulation de la commande suivante (jour de « Continuer » : texte assemblé une fois, à l'arrêt).
      else if(dayAfter){dayCheck=true;if(!sessionDay){run('save();');mark('serialisation');if(memoDomains)run('nativeSectionsFresh=true');}}
      else{run('save();');mark('serialisation');validerCarriere(FULL_VALIDATION.has(command)||coalescing?.full===true,command);unvalidated=false;
       // Validation partielle : elle ne modifie pas la carrière, le texte qui vient d'être assemblé sert à la projection.
       if(memoDomains&&!FULL_VALIDATION.has(command)&&coalescing?.full!==true)run('nativeSectionsFresh=true');}}
     mark('validation_sauvegarde');
     // Jour intermédiaire de « Continuer » (advance_until_event) : même jour, même sérialisation et même validation
     // que « Jour suivant » ; la projection pour l'interface et l'écriture du profil sont faites une fois, à l'arrêt.
     // Rejeu : l'état suffit, ni projection ni écriture (le journal décrit déjà cette commande).
     if(replay){if(defer)unvalidated=true;cleanSave=null;return {id,ok:true,light:true};}
     if(light){if(sectionsOn)run('nativeStateVersions.markDirty('+JSON.stringify(stateVersions.HEAVY)+')');if(journal)journalAppend(command,request.payload??{},priorSeed,priorProgramme);cleanSave=!sessionDay&&typeof store['bdt-v1']==='string'?store['bdt-v1']:null;return {id,ok:true,light:true,check:dayCheck,deferred:sessionDay};}
     reprendreMarqueDoublon();
     const model=snapshotRaw({command,payload});mark('projection');if(extra)Object.assign(model.meta,JSON.parse(JSON.stringify(extra)));
     if(command==='begin_match'&&model.meta.feuilleMode!=='historique'){
      const feuilleMessage=run('globalThis.nativeFeuilleMessage');
      if(feuilleMessage)model.meta.feuilleMessage=feuilleMessage;
     }
     if(journalMode){
      savedNow=false;
      // Décision : le texte de la carrière vient d'être assemblé pour la projection (sections à jour), il devient la
      // copie d'annulation en mémoire ; sa validation attend la prochaine sauvegarde complète.
      // Projection par sections (lot 19) : ce texte n'est plus assemblé par la projection ; la copie d'annulation est
      // faite après la réponse (flushStep), ou par la commande suivante si elle arrive avant.
      if(defer){if(sectionsOn)undoPending=true;else run('nativeSaveCurrent()');unvalidated=true;}
      let planned=null;
      if(dayAfter){
       // Jour différé : noté avant la réponse ; validation et sauvegarde complète due après (flushStep).
       filetNoter({seed:priorSeed,clock:priorClock,store:priorStore,text:priorStateText,fromSave:priorFromSave});const at=journal.position();journalAppend(command,request.payload??{},priorSeed,priorProgramme);undoPending=false;
       const due=fullSaveDue();if(due)planned=dateKey();
       if(dayCheck)unvalidated=true;
       if(dayCheck||due)pendingCommit={command,day:true,stage:1,validate:dayCheck,save:due,journalAt:at,prior:{seed:priorSeed,clock:priorClock,store:priorStore,state:priorState,text:priorStateText,fromSave:priorFromSave}};
      }
      // Pendant un match (preMatch), rien n'est noté ; « Sauvegarder » écrit le profil d'avant le coup d'envoi. Le match
      // validé n'étant pas au journal, sa validation est suivie d'une sauvegarde complète.
      else if(closesMatch||(preMatch?SYNC_COMMANDS.has(command)||!!restoring:!defer&&(SYNC_COMMANDS.has(command)||restoring||resumeCheckpoint)||fullSaveDue())){fullSave();undoPending=false;}
      else{if(defer&&!preMatch){filetNoter({seed:priorSeed,clock:priorClock,store:priorStore,text:priorStateText,fromSave:priorFromSave});if(filetBase)filetBase.decision=true;}journalAppend(command,request.payload??{},priorSeed,priorProgramme);}
      cleanSave=undoPending?null:typeof store['bdt-v1']==='string'?store['bdt-v1']:null;
      model.meta.autosave=autosaveMeta(planned);
     }else if(defer){
      pendingCommit={command,stage:0,full:FULL_VALIDATION.has(command),tick:command==='tick',prior:{seed:priorSeed,clock:priorClock,store:priorStore,state:priorState,text:priorStateText,fromSave:priorFromSave}};
      // La carrière en mémoire diffère désormais du texte enregistré : aucune copie d'annulation ne peut le reprendre.
      cleanSave=null;
     }else{
     // Advancing the presentation cursor can leave both the career and RNG
     // untouched. Keep the previous durable revision and its recovery copy.
     if(command==='tick'&&committedFiles&&seed===priorSeed&&sameStore(store,priorStore)&&profileFilesVersion()===committedFiles)clock=priorClock;
     else persist();
     // La sauvegarde vient d'être publiée : le texte enregistré décrit exactement la carrière en mémoire.
     cleanSave=typeof store['bdt-v1']==='string'?store['bdt-v1']:null;
     // La décision regroupée est écrite avec cette commande.
     if(coalescing&&pendingCommit===coalescing)pendingCommit=null;
     }
     mark('ecriture_disque');model.meta.profileSafety=packs.projectExtra(profileSafety.project());if(restoring)model.meta.profileSafetyReceipt={command:'restore_checkpoint',id:restoring.id};
     // Un import ou une restauration peut restituer exactement l'état déjà ouvert ou rangé, sans changer les articles à lire.
     if(command==='import'&&reloadSameSeed&&(reloadingUnchanged||typeof reloadStateText==='string'&&reloadStateText===store['bdt-v1']))model.meta.careerReloadUnchanged=true;
     continuePlan(model);
     const known=projectKnowledge(model);mark('connaissance');return {id,ok:true,model:known};
    }catch(error){
     preMatch=preMatchBefore;matchResumeNotice=noticeBefore;
     if(selectionCoup)peek("CDSelectionDirect.fermer()");
     if(replay)throw error;
     // Refus avant toute modification (gardes, paramètres) : la carrière en mémoire est intacte ; pas de relecture
     // de son texte d'avant (~22 Mo). En vérification, l'égalité est contrôlée.
     if(!mutating&&error.storageFailure!==true&&!restoring&&command!=='new_career'&&command!=='import'){
      if(verifyCleanCopy||verifyProjection){if(run('JSON.stringify(S)')!==priorStateText)throw Error('Commande refusée après une modification de la carrière : '+command+'.');}
      seed=priorSeed;clock=priorClock;store=copyStore(priorStore);cleanSave=priorFromSave?priorStateText:null;
      run('nativeSystems.clearTransient('+(sectionsOn&&syncedAtStart)+');pendingSave=null;nativeSaveSections=null;');
      if(sectionsOn&&syncedAtStart)versionsSynced=true;
      throw error;
     }
     // Jour de « Continuer » sans copie d'annulation : l'avance reprend la carrière (advanceUntilEvent, restoreSession).
     if(sessionDay){error.sessionRestore=true;throw error;}
     seed=priorSeed;clock=priorClock;store=copyStore(priorStore);ctx.nativePrior=priorState(error);cleanSave=priorFromSave?priorStateText:null;run('nativeSystems.clearTransient('+(syncedAtStart&&sectionsOn&&error.storageFailure!==true)+')');ctx.nativePrior.saveError=ctx.nativePrior.saveError||error.storageFailure===true;
     run('S=nativePrior.state;if(S?.live&&nativePrior.playback)MATCH_PLAYBACK.set(S.live,nativePrior.playback);pendingSave=null;lastSaveError=nativePrior.saveError;nativeSaveSections=null;');
     if(syncedAtStart&&sectionsOn&&!error.storageFailure)run('nativeStateVersions.adopt()');
     throw error;
    }finally{ctx.nativeRejeuAncienneCloture=false;ctx.nativeRejeuAnciensTransferts=false;if(savesDeferred){ctx.save=realSave;savesDeferred=false;realSave=null;}deferredDelegateActive=false;deferredDelegateRead=false;delete ctx.nativePayload;delete ctx.nativePrior;delete ctx.nativeMode;delete ctx.nativeCommand;delete ctx.nativeBinding;delete ctx.nativeAttributeBaseline;delete ctx.nativePressPrevious;delete ctx.nativeKnowledgeBefore;delete ctx.nativeKnowledgeCommand;delete ctx.nativeKnowledgeReceipt;delete ctx.nativeKnowledgeVerify;}
   }catch(error){
    if(replay)throw error;projectionCache.clear();
    if(error.sessionRestore)return {id,ok:false,model:null,sessionRestore:true,error:error.message};
    // Filet : contrôle refusé (la commande vient d'être annulée) alors que des actions d'avant n'avaient pas encore été
    // contrôlées : reprise jusqu'à la dernière enregistrable.
    if(error?.validation===true&&filetBase&&!light&&filetRetour(error)?.annulees)error.filetRetour=true;
    // Commande refusée sans effet (carrière rétablie telle qu'avant la commande, ou jamais modifiée) alors que
    // l'interface détient déjà le modèle de cet état : réponse légère (message + « rien n'a changé ») au lieu d'une
    // projection complète. Échec d'écriture, packs ou profil : modèle complet comme avant.
    if(lightErrors&&!closed&&!error.storageFailure&&!error.filetRetour&&!LIGHT_ERROR_EXCLUDED.has(request?.command)&&modelEpoch===epochBefore){stateEpoch=epochBefore;return lightError(id,error.message);}
    return {id,ok:false,model:closed?null:snapshot(),error:error.message};
   }finally{
    if(replay||ancienOrdreDimanche)delete ctx.nativeAncienOrdreDimanche;
    if(replay){
     journalMarques.remettre(ctx);
     delete ctx.nativeLegacyStaffWage;
     ctx.nativeSemaineDoublon=options.semaineDoublon===true;
    }
   }
  }
  // « Continuer » jusqu'au prochain événement (native/engine/continuer.cjs) : une commande avance N jours, chacun
  // exactement comme « Jour suivant », et ne projette le modèle et n'écrit le profil qu'une fois, à l'arrêt.
  // Avec `partial` et `budgetMs`, la réponse arrive au bout du budget sans modèle ({progress}) : l'interface montre
  // la date et peut demander la suite ou l'arrêt ({stop:true}). Ces jours restent en mémoire (advanceSession) et sont
  // écrits avant toute autre commande, à la fermeture ou à l'arrêt : jamais perdus en fonctionnement normal.
  let advanceSession=null;
  // Heure de la journée (horloge.cjs, présentation seulement : ni dans S, ni au journal) : celle du dernier arrêt de
  // « Continuer » montré, pour son jour. Hors avance, et après un chargement : début de journée ou dernier courrier
  // déjà reçu ce jour-là.
  var horlogeCourante=null; // var : lue par horodater (projectKnowledge) même pendant l'initialisation du pont.
  const coupDEnvoiDuJour=date=>{
   if(typeof date!=='string'||!/^\d{4}-\d{2}-\d{2}$/.test(date))return null;
   try{return run(`(()=>{const s=typeof S==='undefined'?null:S;if(!s?.worldMode)return null;const f=(s.worldMode.fixtures||[]).find(f=>f.date==='${date}'&&(f.homeId===s.club||f.awayId===s.club))??(typeof CDReprise!=='undefined'?[CDReprise.rencontre(s)].find(a=>a?.date==='${date}'):null);if(!f)return null;return nativeWorldSchedule(f,CDWorldCareer.edition(s).registry).kickoffLocal||null})()`);}catch{return null;}
  };
  // Fenêtre Traitement : courriers du club arrivés depuis le début de l'avance, lus dans S sans projection, sans
  // écriture ni tirage (club-mail.cjs recus), chacun avec son heure (horloge.cjs). Ni dans S ni au journal.
  function courriersRecus(depuis){
   if(typeof depuis!=='string'||!/^\d{4}-\d{2}-\d{2}$/.test(depuis))return [];
   try{const liste=JSON.parse(run(`JSON.stringify((()=>{try{return nativeSystems.domain('clubMail').recus(typeof S==='undefined'?null:S,'${depuis}',30);}catch(e){return [];}})())`));
    return Array.isArray(liste)?liste.map(m=>({...m,heure:horloge.heureCourrier(m)})):[];}catch{return [];}
  }
  function courriersDu(model){const m=model?.clubLife?.clubMail?.mails;return Array.isArray(m)?m:[];}
  // Heures des courriers du club (stables) et heure courante dans le modèle rendu.
  // Les courriers eux-mêmes ne sont pas modifiés (leur empreinte reste celle d'avant) : leurs heures vont dans
  // meta.horloge.courriers {id: 'HH:MM'}.
  function horodater(model){
   if(!model?.meta)return;
   const today=model.meta.calendarToday??null;if(!today){delete model.meta.horloge;return;}
   const courriers={};let dernier=[];
   for(const mail of courriersDu(model)){if(!mail||mail.id===undefined)continue;const h=horloge.heureCourrier(mail);courriers[mail.id]=h;if(mail.date===today)dernier.push(h);}
   const heure=horlogeCourante?.date===today?horlogeCourante.heure:sousPlafond(horloge.heureDuJour(today,dernier),plafondAvantMatch(model,today));
   model.meta.horloge={date:today,heure,version:horloge.VERSION,courriers};
  }
  // Match du club ce jour-là pas encore joué : l'heure du jour ne dépasse jamais l'arrêt d'avant-match de « Continuer »
  // (une heure avant le coup d'envoi, horloge.heureArret 'match'). Même référence sur tous les chemins.
  const plafondAvantMatch=(model,date)=>{
   if(!model?.meta?.calendarCadence?.matchReady)return null;
   const ko=coupDEnvoiDuJour(date);if(!ko)return null;
   return horloge.heureArret({kind:'match'},date,{coupDEnvoi:ko});
  };
  const sousPlafond=(h,cap)=>cap&&h>cap?cap:h;
  // Heures des arrêts d'un même jour (arrêt montré puis file), jamais en arrière ; l'horloge prend celle du premier.
  function heuresArrets(model,date,stops){
   if(!date||!stops.length)return;
   const mails=new Map(courriersDu(model).map(m=>[m.id,m])),ctx={coupDEnvoi:stops.some(s=>s?.kind==='match')?coupDEnvoiDuJour(date):null,heureMail:id=>{const m=mails.get(id);return m?horloge.heureCourrier(m):null;}};
   const depuis=horlogeCourante?.date===date?horlogeCourante.heure:null;
   // Arrêt à plage fixe (arret, blocage, limite : 09:00) : jamais avant le dernier courrier déjà reçu ce jour-là (ce qui est dans la Réception est arrivé).
   const recus=courriersDu(model).filter(m=>m&&m.id!==undefined&&m.date===date).map(m=>horloge.heureCourrier(m));
   const heures=horloge.enchainer(stops.map((s,i)=>{const h=horloge.heureArret(s,date,ctx);return i===0&&['arret','blocage','limite'].includes(s?.kind)?sousPlafond(horloge.heureDuJour(date,[h,...recus]),plafondAvantMatch(model,date)):h;}),depuis);
   stops.forEach((s,i)=>{if(s)s.heure=heures[i];});
   horlogeCourante={date,heure:heures[0]};
  }
  // Arrêts suivants du même jour (continuer.arrets : arrêt principal puis éléments informatifs) : chaque nouvel appui
  // sur Continuer montre le suivant sans avancer ; en mémoire seulement (rien n'est écrit dans la carrière), oubliés
  // dès que la date change ou qu'une autre carrière est ouverte.
  let infoQueue=null;
  const advanceSignal=()=>continuer.pourLeManager(JSON.parse(run('JSON.stringify('+continuer.SIGNAL_SOURCE+')')));
  // Prochain arrêt prévisible de « Continuer » (info-bulle du bouton) : rencontre du club, reprise de
  // l'entraînement ou rendez-vous en file. Lecture seule, seulement en calendrier journalier.
  const repriseDate=()=>run("(()=>{try{return CDReprise.project()?.club?.date??null}catch(e){return null}})()");
  var continueIgnore=[]; // var : lisible par continuePlan même pendant l'initialisation du pont.
  // Aussi sur les lectures à part (fiche club, prêts, rencontre, statistiques) : leur modèle remplace celui de l'écran, et
  // sans decisionsDue le bouton principal redevenait « Continuer » sur « La reprise » (chasse du 12/12/2026).
  function continuePlan(model){
   if(!model?.meta?.calendarCadence)return;
   // Arrêts facultatifs ignorés par la dernière avance demandée (outils, essais) : aucun par défaut.
   try{const signal=advanceSignal();model.meta.continuePlan=packs.projectExtra(continuer.plan(signal,repriseDate(),continueIgnore));model.meta.decisionsDue=signal?.decisions||[];mark('prochain_arret');}catch{delete model.meta.continuePlan;delete model.meta.decisionsDue;}
  }
  // Alerte « Effectif au 1er juillet » (effectif-juillet.cjs) : marquée vue seulement quand l'interface confirme l'avoir montrée
  // (stops.alerteVue, à l'appui suivant sur Continuer) : une fenêtre fermée pendant l'avance, un arrêt resté en file puis perdu à
  // la fermeture de la partie ne comptent pas, l'alerte reste due. Écrite au début de l'avance, avant tout enregistrement.
  const marquerAlerteEffectif=stop=>{if(stop&&stop.type==='effectif_juillet'&&Number.isFinite(stop.palier))try{run(effectifJuillet.marquerVM(stop.palier));}catch{/* marque facultative : l'alerte reviendrait */}};
  function finishAdvance(id,session,stop){
   stateEpoch++;
   try{
    const model=snapshotRaw({command:'advance_day',payload:{fromDate:session.lastFrom}});mark('projection');
    // Mode journal : chaque jour est déjà noté ; la sauvegarde complète n'a lieu qu'à la fin de l'avance, si la
    // fréquence choisie l'exige (jamais pendant les tranches).
    let planned=null;
    if(journalMode&&session.deferred){
     // Jours différés (dayDeferral) : la carrière est sérialisée une fois, ici (texte de la projection quand il est à
     // jour) ; la validation stricte (si une clôture ou un jour d'avant-saison est passé) et la sauvegarde complète due
     // suivent la réponse. Un échec ramène la carrière au jour de départ de l'avance (journal raccourci).
     run('nativeSaveCurrent()');savedNow=false;undoPending=false;const due=fullSaveDue();if(due)planned=dateKey();
     if(session.check)unvalidated=true;
     if(session.check||due){const start=session.start;pendingCommit={command:'advance_until_event',day:true,stage:1,validate:!!session.check,save:due,journalAt:session.journalAt,prior:{seed:start.seed,clock:start.clock,store:start.store,text:start.text,fromSave:start.fromSave,state:()=>({state:JSON.parse(start.text),playback:null,saveError:false})}};}
    }
    else if(journalMode){savedNow=false;if(fullSaveDue())fullSave();}else persist();mark('ecriture_disque');
    cleanSave=typeof store['bdt-v1']==='string'?store['bdt-v1']:null;
    const absorbed=session.absorbed||coalescing;if(absorbed&&pendingCommit===absorbed)pendingCommit=null;
    const arretMontre=stop??{kind:'arret',label:continuer.STOPS.arret.label,detail:null};
    heuresArrets(model,model.meta.calendarToday??null,[arretMontre,...(infoQueue&&infoQueue.date===model.meta.calendarToday?infoQueue.stops:[])]);
    model.meta.advanceUntilEvent=packs.projectExtra({days:session.days,from:session.from,to:model.meta.calendarToday??null,stop:arretMontre,queued:infoQueue?.stops.length||0});
    model.meta.profileSafety=packs.projectExtra(profileSafety.project());if(journal)model.meta.autosave=autosaveMeta(planned);continuePlan(model);
    const known=projectKnowledge(model);mark('connaissance');return {id,ok:true,model:known};
   }catch(error){
    // Écriture impossible : la carrière revient au jour de départ, comme un « Jour suivant » refusé.
    if(pendingCommit?.day)pendingCommit=null;
    if(error?.doute===true&&filetBase)filetReporte=true;
    else if(!filetRetour(error)){
    try{restorePrior({...session.start,state:()=>({state:JSON.parse(session.start.text),playback:null,saveError:true})});}catch{}
    // Les jours notés pendant cette avance sont retirés du journal : il décrit de nouveau la carrière en mémoire.
    if(journal&&session.journalAt){try{journal.truncate(session.journalAt.offset,session.journalAt.count);}catch(e){error.message+=' Journal non raccourci : '+e.message;}}
    }
    projectionCache.clear();
    return {id,ok:false,model:closed?null:snapshot(),error:error.message};
   }
  }
  // Reprise d'une avance après un jour différé en échec : carrière du départ de l'avance, puis jours déjà passés rejoués
  // avec leur horloge et leur graine (comme au chargement du journal, dont leurs lignes restent valides).
  function restoreSession(session){
   restorePrior({...session.start,state:()=>({state:JSON.parse(session.start.text),playback:null,saveError:false})});
   const actions=session.actions||[];
   for(let i=0;i<actions.length;i++){
    const a=actions[i];poserProgramme(a);seed=a.s>>>0;run('nativeSectionsFresh=false');projectionCache.clear();
    try{handleCommand({id:'continuer-'+(i+1),command:a.c,payload:a.p},false,a);}catch(error){restorePrior({...session.start,state:()=>({state:JSON.parse(session.start.text),playback:null,saveError:false})});session.days=0;return {ok:false,error:'Reprise impossible : '+error.message};}
    if(seed!==a.e){restorePrior({...session.start,state:()=>({state:JSON.parse(session.start.text),playback:null,saveError:false})});session.days=0;return {ok:false,error:'Reprise impossible : résultat différent.'};}
   }
   run('nativeSectionsFresh=false');if(sectionsOn)run('nativeStateVersions.reset()');run('save()');cleanSave=typeof store['bdt-v1']==='string'?store['bdt-v1']:null;
   return {ok:true};
  }
  function advanceUntilEvent(request){
   const id=request.id;let opts;
   try{
    if(closed)throw Error('Le moteur est fermé.');
    opts=continuer.validate(request.payload??{});
    if(opts.alerteVue!==undefined)marquerAlerteEffectif({type:'effectif_juillet',palier:opts.alerteVue});
    if(!peek('!!S'))throw Error('Crée ou importe une carrière.');
   }catch(error){advanceSession=null;return {id:Number.isSafeInteger(id)||typeof id==='string'?id:null,ok:false,model:closed?null:snapshot(),error:error.message};}
   const started=performance.now(),session=advanceSession;advanceSession=null;continueIgnore=opts.ignorer;
   if(opts.stop){
    if(session&&session.days>0)return finishAdvance(id,session,{kind:'arret',label:continuer.STOPS.arret.label,detail:''});
    const model=snapshotRaw();model.meta.advanceUntilEvent={days:0,from:opts.fromDate,to:model.meta.calendarToday??null,stop:{kind:'arret',label:continuer.STOPS.arret.label,detail:''}};
    return {id,ok:true,model:projectKnowledge(model)};
   }
   let before=advanceSignal(),today=opts.fromDate,stop=null,n=0;
   // Arrêt suivant du même jour en attente : montré sans avancer ni rien écrire (plusieurs arrêts le même jour).
   if(!session&&infoQueue)infoQueue.stops=continuer.fileRestante(infoQueue.stops,opts);
   const queued=!session&&infoQueue&&before?.today&&infoQueue.date===before.today?infoQueue.stops.shift():null;
   if(!session&&!queued)infoQueue=null;
   if(queued){
    if(!infoQueue.stops.length)infoQueue=null;
    const model=snapshotRaw();if(horloge.valide(queued.heure)&&model.meta.calendarToday)horlogeCourante={date:model.meta.calendarToday,heure:queued.heure};
    model.meta.advanceUntilEvent=packs.projectExtra({days:0,from:opts.fromDate,to:model.meta.calendarToday??null,stop:queued,queued:infoQueue?.stops.length||0});
    continuePlan(model);return {id,ok:true,model:projectKnowledge(model)};
   }
   if(!session&&before?.today===today&&before.matchReady&&before.feuille?.complete===false){
    const model=snapshotRaw(),stop=continuer.detect(before,before,opts);
    if(stop)heuresArrets(model,today,[stop]);
    model.meta.advanceUntilEvent=packs.projectExtra({days:0,from:today,to:today,stop,queued:0});
    continuePlan(model);return {id,ok:true,model:projectKnowledge(model)};
   }
   // Profil corrigé à la reprise pas encore publié (écriture refusée à l'ouverture) : publié avant la première journée
   // notée, sinon elle se rejouerait après une coupure sur l'ancien profil (ancien objectif du conseil). Écriture encore
   // impossible : refus visible, rien n'est noté, l'appui suivant réessaie.
   if(journalMode&&resumeCheckpoint&&!session){
    try{fullSave();cleanSave=typeof store['bdt-v1']==='string'?store['bdt-v1']:null;}
    catch(error){peek('lastSaveError=true');projectionCache.clear();return {id,ok:false,model:closed?null:snapshot(),error:error.message};}
   }
   const current=session||{days:0,from:opts.fromDate,lastFrom:null,repriseDate:repriseDate(),start:null};
   if(!current.start){
    const fromSave=cleanSave!==null&&store['bdt-v1']===cleanSave;
    current.start={seed,clock,store:copyStore(store),text:fromSave?cleanSave:run('JSON.stringify(S)'),fromSave};
    if(journal){try{current.journalAt=journal.position();}catch(error){return {id,ok:false,model:snapshot(),error:'Journal de sauvegarde inaccessible : '+error.message};}filetNoter(current.start,current.journalAt);}
   }
   // Décision de préparation attendue aujourd'hui (reprise.cjs) : refus comme un rendez-vous obligatoire,
   // sans rien écrire ; « Jour suivant », lui, la confie au staff.
   if(current.days===0&&before?.decisions?.length)return {id,ok:false,model:snapshot(),error:continuer.decisionText(before.decisions)};
   // Amical du jour : « Continuer » ne le confie pas au staff sans le dire (« Jour suivant », lui, le fait).
   if(peek("typeof CDSelectionDirect!=='undefined'&&CDSelectionDirect.actif()"))return {id,ok:false,model:snapshot(),error:'Termine d’abord le match de la sélection.'};
   if(current.days===0&&before?.matchReady&&before.amical?.date===before.today)return {id,ok:false,model:snapshot(),error:'Match amical aujourd’hui : joue-le ou confie-le à Gabi.'};
   if(current.days===0&&before?.imprevu)return {id,ok:false,model:snapshot(),error:'Un imprévu attend ta décision.'};
   for(;;){
    poserProgrammeCourant();const seedBefore=seed,programmeJour=programmeEnVigueur(),r=handleCommand({id,command:'advance_day',payload:{fromDate:today}},true);
    if(!r.ok){
     // Jour différé en échec après modification (sans copie d'annulation) : retour au début de l'avance et rejeu des
     // jours déjà passés, puis comme avant.
     if(r.sessionRestore){
      const replayed=restoreSession(current);
      if(!replayed.ok){if(current.days>0&&journal&&current.journalAt){try{journal.truncate(current.journalAt.offset,current.journalAt.count);}catch{}}return {id,ok:false,model:closed?null:snapshot(),error:r.error+' '+replayed.error};}
      if(current.days===0)return {id,ok:false,model:closed?null:snapshot(),error:r.error};
     }
     // Premier jour refusé : même réponse que « Jour suivant ». Plus tard : arrêt, les jours déjà passés sont écrits.
     if(current.days===0)return r;
     stop={kind:'blocage',label:continuer.STOPS.blocage.label,detail:r.error};break;
    }
    if(r.check)current.check=true;
    if(r.deferred){current.deferred=true;(current.actions??=[]).push({c:'advance_day',p:{fromDate:today},k:clock,s:seedBefore,e:seed,w:programmeJour,contrats:versionContrats,paieStaffMonde:true,staffWage:2,staffForfait:true,staffRecu:true,staffSansRecu:true,previsionSemaineOuverte:true,objectifMontant:true,...repereDimanche,effetsSimules:true,effetsSelections:true,offresSelections:true,amicauxJouables:true,repriseOuvre:true,juillet:true,finsJuillet:true,dotationCloture:true,debutsJeune:true,capsJoueur:true,souvenirAnnee:true,departSuivi:true,courrierRepos:true,pointCrise:true,defaiteRecit:true,rapportsAvantSaison:true,rechercheFM:true,amicalDirect:true,mentoratSuivi:true,vedettes:true,groupeComplet:true,courbeAge:true,formulationDepots:true,berceaux:true,enfantsPays:true,relaisSuspendu:true,doublonPostes:true,dilemmeSalaires:true,demiEnveloppe:true,renvoiManager:true,avisMiSaison:true,seuilUltimatum:true,sursisRemontee:true,lettreFinSaison:true,recitMatchs:true,preContratQuitte:true,preContratHerite:true,realismeMatchs:true,gestionAvance:true,genesSaison:true,moralResultats:true,plafondMoral:true,moralPreparation:true,eliteStable:true,memoireLongue:true,archivesRivalites:true,seanceAvantMatch:true,recupSemaine:true,pertinenceCourrier:true,varieteRoutine:true,varieteCourrier:true,repriseArrivee:true,vraiesDecisions:true,argentVrai:true,avisZoneRelegation:true,venteImposeePlafond:true,serieDefaites:true,jaugeConseil:true,clubsGeresLibres:true,libresDeValeur:true,libresCredibles:true,divisionChangee:true,objectifEffectif:true,pyramideStable:true,conqueteObtenue:true,quotaStaff:true,quotaFeuille:true,petitesGenes:true,troisCracks:true,arriveeSansDepart:true,jeunesDabord:true,primePesee:true,alertePostes:true,contrepartieSalaire:true,masseTenue:true,salairesSaison:true,surcoutTitulaire:true,primeLibreValeur:true,prolongeTitulaires:true,plaintesSuivantes:true,plafondRecit:true,blessuresLongues:true,blessuresReelles:true,nomsBlessures:true,niveauClassique:true,enveloppeBudget:true,attributionMatch:true,resteNote:true,vedettesEcart:true,...(arriveeClub()?{arriveeClub:true}:{}),...(voixPredecesseur()?{voixPredecesseur:true}:{}),memoireJoueurs:true,...(ctx.nativeSemaineDoublon===true?{semaineDoublon:true}:{}),dispoHebdo:true,repriseConseillee:true,bilanCourrier:true,adieuxCourrier:true,...equilibreCree(),...qualitesCree(),prodigesSansContrat:true,feuilleAmicale:true,veilleDerby:true,...(ctx.nativeFinisseursVersion===0?{}:{finisseurs:1}),transferts:actionJournal.TRANSFERTS});}
    current.days++;n++;current.lastFrom=today;
    // Décision en attente regroupée : sérialisée et validée avec le premier jour ; les jours suivants de la même
    // semaine retrouvent le chemin léger de « Jour suivant » (sans revalidation complète à chaque jour).
    if(coalescing){current.absorbed=coalescing;coalescing=null;}
    const after=advanceSignal();
    const found=continuer.arrets(before,after,opts,current.repriseDate);stop=found.stop;
    before=after;today=after?.today;
    if(stop){infoQueue=found.queue.length&&today?{date:today,stops:found.queue}:null;break;}
    if(!today){stop={kind:'blocage',label:continuer.STOPS.blocage.label,detail:'Date de carrière indisponible.'};break;}
    if(n>=opts.maxDays||current.days>=continuer.MAX_DAYS){stop={kind:'limite',label:continuer.STOPS.limite.label,detail:'Avance interrompue après '+current.days+' jours sans événement.'};break;}
    if(opts.budgetMs>0&&performance.now()-started>=opts.budgetMs){
     if(opts.partial){
      // La décision regroupée fait partie des jours en mémoire : elle sera écrite avec eux (arrêt, fermeture ou
      // commande suivante), pas séparément entre deux tranches.
      if(current.absorbed&&pendingCommit===current.absorbed){pendingCommit=null;current.absorbed=null;}
      advanceSession=current;return {id,ok:true,model:null,progress:{from:current.from,today,days:current.days,next:after.next,plan:continuer.plan(after,current.repriseDate,opts.ignorer),messages:courriersRecus(current.from)}};}
     stop={kind:'limite',label:continuer.STOPS.limite.label,detail:'Avance interrompue après '+current.days+' jours sans événement.'};break;
    }
   }
   return finishAdvance(id,current,stop);
  }
  // Intitulés de staff d'un registre antérieur (staff.cjs) : la carrière chargée est examinée une fois ; le remplacement
  // s'applique à la ligne envoyée à l'interface (handle.afficher). null : pas encore examinée ; false : rien à remplacer.
  let remplacement=null;
  function handle(request){
   if(['new_career','import','restore_checkpoint','recover_profile'].includes(request?.command))remplacement=null;
   let response=handleFrontiere(request);
   // Annulation dite par ce refus : titre et texte de la fenêtre (main_moteur.gd, failed). Copie : le modèle peut être gardé.
   if(filetDit&&response?.ok===false&&response.error===filetDit.erreur&&response.model?.meta)response={...response,model:{...response.model,meta:{...response.model.meta,annulation:filetDit}}};
   filetDit=response?.ok===false?null:filetDit;
   if(filetAvis&&response?.ok===false){filetAvis=null;filetAntiBlocage.retirerAvis(dataDir);}
   if(remplacement===null&&!leanModel&&!closed){
    const textes=JSON.parse(peek('JSON.stringify('+staff.TEXTES_ENREGISTRES+')'));
    if(textes)remplacement=staff.presentateur(textes)??false;
   }
   return response;
  }
  function handleFrontiere(request){
   // Relevés différés non faits avant cette commande : abandonnés (la mémoire concernée sera recalculée directement).
   dropWarm();
   if(['new_career','import','restore_checkpoint','next_season','advance_day'].includes(request?.command)){infoQueue=null;if(request?.command!=='advance_day')horlogeCourante=null;}
   // « Continuer » interrompu par une autre commande : les jours déjà passés sont écrits d'abord.
   if(advanceSession&&request?.command!=='advance_until_event'){
    const session=advanceSession;advanceSession=null;
    const done=finishAdvance(null,session,null);
    if(!done.ok){const id=Number.isSafeInteger(request?.id)||typeof request?.id==='string'?request.id:null;return {id,ok:false,model:done.model,error:done.error};}
   }
   // Filet : une décision pas encore contrôlée l'est avant de faire avancer le temps (« Continuer » : toute action, une journée
   // comprise). Refusée, elle est annulée seule et rien n'est joué ; sinon l'avance entière serait annulée avec elle.
   if((request?.command==='advance_until_event'||filetBase?.decision&&(PRESS_PROGRESSION.has(request?.command)||request?.command==='preseason_advance'))&&filetDu())flushCommit();
   // Décision en attente : regroupée dans une commande écrite avant sa réponse, écrite d'abord sinon. Une commande
   // regroupée refusée laisse la décision en mémoire et en attente (sérialisation reprise du début).
   // Un jour différé n'est pas regroupé : sa validation et sa sauvegarde se terminent d'abord.
   coalescing=pendingCommit&&!pendingCommit.day&&deferredCommits&&!pendingFailure&&COALESCING.has(request?.command)&&!resumeCheckpoint?pendingCommit:null;
   if(coalescing){coalescing.stage=0;}
   else if(pendingCommit){const started=performance.now();flushCommit();lastFlushMs=performance.now()-started;}
   if(pendingFailure&&request?.command!=='shutdown'){
    const failure=pendingFailure;pendingFailure=null;projectionCache.clear();
    const id=Number.isSafeInteger(request?.id)&&request.id>=0||typeof request?.id==='string'&&request.id.length>0&&request.id.length<=100&&!/[\r\n]/.test(request.id)?request.id:null;
    return {id,ok:false,model:closed?null:snapshot(),error:failure.message};
   }
   pendingFailure=null;filetReporte=false;
   // Toute commande autre qu'une lecture peut modifier la carrière : le texte des sections n'est plus réputé à jour.
   if(!READ_ONLY.has(request?.command))peek('nativeSectionsFresh=false');
   const reading=request?.command==='snapshot'||request?.command==='national_edition'||request?.command==='national_xv'||request?.command==='national_groupe';
   if(!reading)projectionCache.clear();
   allowProjectionCache=reading;
   try{
    const response=handleMeasured(request);
    if(response&&response.model&&!response[modelDelta.UNCHANGED])modelEpoch=stateEpoch;
    if(response?.timing){if(lastFlushMs)response.timing.ecriture_precedente=Math.round(lastFlushMs*10)/10;if(coalescing)response.timing.ecriture_regroupee=pendingCommit!==coalescing;}
    return response;
   }finally{if(coalescing&&pendingCommit===coalescing)coalescing.stage=0;coalescing=null;lastFlushMs=0;allowProjectionCache=false;if(!reading)projectionCache.clear();}
  }
  // Écriture de la décision en attente (boucle stdio : dès que la réponse est partie). Renvoie la durée en ms.
  const flush=()=>{if(!pendingCommit&&!undoPending&&!warmPending&&!filetDu())return 0;const started=performance.now();flushCommit();return performance.now()-started;};
  const pending=()=>pendingCommit?pendingCommit.command:null;
  // Une étape de l'écriture en attente (boucle stdio) : vrai quand il ne reste rien à écrire.
  const flushNext=()=>flushStep();
  // Il ne reste que le contrôle du filet anti-blocage : la boucle stdio attend un moment de calme avant de le faire.
  const filetSeul=()=>!pendingCommit&&!undoPending&&!warmPending&&filetDu();
  // Les tests réécrivent la ligne de retour ci-dessous : écriture différée exposée sur handle (handle.flush, handle.pending).
  // Carrière en mémoire identique au profil publié (mode journal, rien en attente ni à rejouer, journal vide, même graine,
  // horloge et magasin, fichier inchangé) : career-slots.cjs ferme alors le moteur sans sauvegarde complète (≈ 1,2 s sur
  // une carrière de 28 Mo), puisqu'elle réécrirait le même profil. Faux au moindre doute : la sauvegarde est faite.
  const publieIntact=()=>{
   if(closed||!journal||!repriseTerminee||profileError||advanceSession||preMatch||resumeCheckpoint||unvalidated||pendingFailure)return false;
   flushCommit();
   if(pendingCommit||pendingFailure||undoPending)return false;
   return journal.count()===0&&typeof store['bdt-v1']==='string'&&memeQuePublie();
  };
  const afficher=ligne=>staff.titresAdjoint(remplacement?remplacement(ligne):ligne);
  // Match ouvert : career-slots.cjs refuse alors « Sauvegarder sous ».
  const enMatch=()=>!!preMatch||matchOpenNow();
  Object.assign(handle,{flush,pending,flushStep:flushNext,filetSeul,publieIntact,enMatch,afficher});
  // Reprise du journal au chargement : actions notées depuis la dernière sauvegarde complète, rejouées sur le profil
  // chargé avec leur horloge et leur graine ; la graine obtenue après chaque action doit être celle notée. Un journal
  // qui ne peut pas être repris n'est jamais effacé : il est conservé sous un autre nom et le joueur en est informé.
  function resumeJournal(){
   if(!journal)return;
   const hasProfile=fs.existsSync(file);
   // Profil à récupérer (abîmé, ou tenu un instant par un autre programme) : le journal reste en place. Relancé avec un
   // profil de nouveau lisible, le jeu le rejoue ; « Repartir de zéro » le met à l'abri (recover_profile).
   if(profileError)return;
   if(!hasProfile){
    if(journal.exists()){const kept=journal.preserve('conserve');journalNotice={alert:true,text:'Journal de sauvegarde conservé sans reprise ('+kept+') : aucun profil auquel l’appliquer.'};}
    return;
   }
   lastSavedKey=dateKey();
   const read=journal.read(loadedSha);
   if(read.status==='absent'||read.status==='vide'){journal.reset(loadedSha);return;}
   if(read.status!=='rejouer'){
    const kept=journal.remplacer(read.status==='etranger'?'ecarte':'illisible',loadedSha);
    journalNotice={alert:true,text:read.status==='etranger'?'Journal de sauvegarde d’un autre état du profil, non repris ; il est conservé ('+kept+').':'Journal de sauvegarde illisible (ligne '+read.line+'), non repris ; il est conservé ('+kept+').'};
    return;
   }
   const actions=read.actions,started=performance.now();
   // Banc v1 : un journal ouvert par une ligne sans marque `banc` a été écrit avant le lot (ou par le jeu de base), sur
   // une carrière d'avant le lot, qui garde l'ancien banc : aucune rencontre n'y porte la version, sauf celle d'un direct
   // déjà commencé en banc v1 (un match commencé garde le régime de sa rencontre). Une ligne qui porte la version des
   // contrats sans celle du banc vient à coup sûr d'un moteur sans le banc : démarquage direct. Une ligne réduite aux
   // champs d'origine ne dit rien : le démarquage n'est alors qu'un repli, essayé si le profil tel qu'il est sauvegardé
   // ne reprend pas tout, et retenu s'il reprend plus (la graine notée départage, comme pour les rôles du staff).
   const candidatDemarqueBanc=actions.length>0&&actions[0].banc===undefined&&peek("!!S&&(S.worldMode?.fixtures||[]).some(f=>f.bancVersion!==undefined)");
   const demarquerBanc=()=>run('{const l=S.live,garde=l&&l.bancVersion!==undefined?l.worldContext?.id:undefined;for(const f of S.worldMode.fixtures)if(f.id!==garde)delete f.bancVersion;if(l?.worldContext&&l.bancVersion===undefined)delete l.worldContext.bancVersion;}');
   let demarqueBanc=candidatDemarqueBanc&&actions[0].contrats!==undefined;
   if(demarqueBanc){demarquerBanc();cleanSave=null;}
   // Renvoi disputé après des points : un journal ouvert par une ligne sans version a été écrit avant le lot, sur une
   // carrière d'avant le lot. Elle garde l'ancien renvoi : aucune de ses rencontres, ni son direct, ne porte la version.
   const demarque=actions.length>0&&actions[0].renvoiScoreVersion===undefined&&peek("!!S&&(!!S.live?.renvoiScoreVersion||(S.worldMode?.fixtures||[]).some(f=>f.renvoiScoreVersion!==undefined))");
   if(demarque){run('for(const f of S.worldMode?.fixtures||[])delete f.renvoiScoreVersion;if(S.live)delete S.live.renvoiScoreVersion;');cleanSave=null;}
   const prendreBase=()=>({seed,clock,store:copyStore(store),text:run('JSON.stringify(S)'),programme:programmeEnVigueur()});
   let base=prendreBase();
   // Profil d'avant l'alignement des rôles du staff (#1512), aligné à ce chargement : ce que l'alignement a changé.
   // Un journal écrit par le moteur d'alors est rejoué avec les rôles d'avant (repli ci-dessous), puis aligné.
   const annulationRoles=JSON.parse(run('JSON.stringify(CDStaffCareer.annulationAlignement(S))'));
   let reason='';
   // Ancien journal (lignes sans `w`, avant #1309) : la ligne ne dit pas quelles séances de la semaine le jeu avait en
   // vigueur. Une projection précédait chaque commande, sauf les jours d'un « Continuer » après le premier (séances de
   // la dernière projection, parfois d'une semaine déjà passée : la clôture d'une semaine sans match les joue alors
   // autrement). Choix le plus sûr pour le joueur (jamais perdre de progression) : pour chaque ligne où séances gardées
   // et séances projetées diffèrent, les deux sont essayées, la graine notée après l'action départageant ; jours
   // consécutifs d'une avance : séances gardées d'abord. Aucun chemin complet : la plus longue suite confirmée est
   // reprise (au moins autant qu'avant), le journal d'origine conservé. Les lignes reprises sont réécrites avec leur `w`.
   const n=actions.length,choix=new Array(n).fill(null),pris=new Array(n).fill(0),utilise=new Array(n);
   const actif=p=>!!p&&peek('!!S&&S.season==='+JSON.stringify(p.season??null)+'&&S.round==='+JSON.stringify(p.round??null));
   const poserAncien=i=>{
    const a=actions[i];utilise[i]=undefined;choix[i]=null;
    if(Object.hasOwn(a,'w')||peek('!!S?.live')){poserProgramme(a);return;}
    const garde=programmeEnVigueur();poserProgramme(a);const projete=programmeEnVigueur();
    const egal=JSON.stringify(garde)===JSON.stringify(projete)||!actif(garde)&&!actif(projete);
    choix[i]=egal?null:a.c==='advance_day'&&actions[i-1]?.c==='advance_day'?['garde','projection']:['projection','garde'];
    if(!toutProjeter&&choix[i]?.[pris[i]]==='garde')ctx.nativeProgrammeEffets=garde;
    utilise[i]=programmeEnVigueur();
   };
   let toutProjeter=false;
   // Contrats : sans marque, la décision a le sens du jeu de base, même si le courrier attend sa réponse.
   const regimeDe=a=>a.contrats===undefined?-3:a.contrats;
   // Dettes : une ligne sans marque a été écrite par le moteur de main ; elle se rejoue toujours avec ses règles
   // (régime 0), même si la sauvegarde complète vient d'une version plus récente (retour temporaire sur main).
   const versionAction=a=>Object.hasOwn(a,'vDettes')?a.vDettes:0;
   // Marché IA : une ligne sans marque a été écrite par le moteur de main ; ses décisions de l'IA suivent les règles de main.
   const versionMarche=a=>Object.hasOwn(a,'vMarche')?a.vMarche:0;
   // Demande d'une recrue : une ligne sans marque a été écrite par le moteur de main ; elle se rejoue avec la règle de main.
   const versionRecrue=a=>Object.hasOwn(a,'vRecrue')?a.vRecrue:0;
   const versionDate=a=>Object.hasOwn(a,'vDate')?a.vDate:0;
   const versionRegion=a=>Object.hasOwn(a,'vRegion')?a.vRegion:0;
   const apply=(count,apres=null)=>{
    let precedente=null,adapter=true;
    for(let i=0;i<count;i++){
     const a=actions[i],version=versionAction(a),regime=regimeDe(a),marche=versionMarche(a),recrue=versionRecrue(a),dateV=versionDate(a),regionV=versionRegion(a);
     // Direction : une ligne sans marque se rejoue avec les règles d'origine (1), celles de main.
     const direction=a.direction===undefined?1:a.direction;
     // Sans marque `banc`, les rencontres créées par la ligne suivent les règles de remplacement du jeu de base.
     const banc=a.banc===undefined?0:a.banc;
     try{
      if(version!==0&&version!==1&&version!==REGLES_DETTES_JOURNAL)throw Error('version des comptes du journal inconnue');
      if(![-4,-3,-2,-1,1,2,versionContrats].includes(regime))throw Error('version des contrats inconnue');
      if(![1,versionDirection].includes(direction))throw Error('version des règles de direction inconnue');
      if(marche!==0&&marche!==REGLES_MARCHE_JOURNAL)throw Error('version du marché du journal inconnue');
      if(![0,versionBanc].includes(banc))throw Error('version des remplacements inconnue');
      if(recrue!==0&&recrue!==REGLES_RECRUE_JOURNAL)throw Error('version de la demande des recrues du journal inconnue');
      // Banc de finisseurs : une ligne sans marque `finisseurs` crée ses rencontres sans plan, comme le jeu de base.
      if(a.finisseurs!==undefined&&a.finisseurs!==1)throw Error('version du banc de finisseurs inconnue');
      ctx.nativeFinisseursVersion=a.finisseurs===1?1:0;
      if(dateV!==0&&dateV!==REGLES_DATE_JOURNAL)throw Error('version des dates écrites du journal inconnue');
      if(a.vPrets!==undefined&&a.vPrets!==REGLES_PRETS_JOURNAL)throw Error('version des prêts de pros du journal inconnue');
      // Ligne sans marque `vPrets` : commandes de prêt de pro refusées, comme dans le jeu de base.
      ctx.nativeReglesPretsJournal=a.vPrets===REGLES_PRETS_JOURNAL?REGLES_PRETS_JOURNAL:undefined;
      if(regionV!==0&&regionV!==REGLES_REGION_JOURNAL)throw Error('version de l’observation des régions du journal inconnue');
      if(a.vSalaireMax!==undefined&&a.vSalaireMax!==REGLES_SALAIRE_MAX_JOURNAL)throw Error('version du salaire maximum du journal inconnue');
      ctx.nativeReglesSalaireMaxJournal=a.vSalaireMax===REGLES_SALAIRE_MAX_JOURNAL?REGLES_SALAIRE_MAX_JOURNAL:0;
      // Version de renvoi inconnue : comme une version des contrats inconnue, les décisions qui précèdent restent reprises.
      if(a.renvoiScoreVersion!==undefined&&a.renvoiScoreVersion!==1)throw Error('version du renvoi après des points invalide');
      ctx.nativeReglesDettesJournal=version;
      // Une nouvelle décision a été prise après migration, éventuellement sans sauvegarde complète entre-temps.
      if(version===REGLES_DETTES_JOURNAL&&precedente!==version)reprendreFinances();
      precedente=version;
      poserAncien(i);seed=a.s>>>0;peek('nativeSectionsFresh=false');projectionCache.clear();
      if(i===0&&regime===-1)run('nativeProlongations.corrigerPromesses(S,CONTRACT_MAX_WEEKLY_WAGE)');
      if(adapter&&regime>0){run('nativeCorrigerContrats()');adapter=false;}
      ctx.nativeContractRulesVersion=regime;ctx.nativeDirectionRulesVersion=direction;ctx.nativeJournalReplay=true;ctx.nativeReglesMarcheJournal=marche;ctx.nativeReglesRecrueJournal=recrue;ctx.nativeReglesDateJournal=dateV;ctx.nativeReglesRegionJournal=regionV;ctx.nativeBancVersion=banc;ctx.nativeRepriseHistorique=REPRISE_DEFAUT.has(a.c)&&a.reprise!==1;
      // Objectif de trésorerie : une ligne sans marque (jeu de base) ne garde que le verdict, pas le montant atteint.
      ctx.nativeObjectifMontantHistorique=a.objectifMontant!==true;
      if(a.pauseReprise===true)mettreDirectReprisEnPause();
      ctx.avecVersionRenvoiScore(a.renvoiScoreVersion,()=>handleCommand({id:'journal-'+(i+1),command:a.c,payload:a.p},false,a));
     }catch(error){reason=a.c+' : '+error.message;return i;}
     finally{delete ctx.nativeContractRulesVersion;delete ctx.nativeDirectionRulesVersion;delete ctx.nativeJournalReplay;delete ctx.nativeReglesMarcheJournal;delete ctx.nativeReglesRecrueJournal;delete ctx.nativeReglesDateJournal;delete ctx.nativeReglesRegionJournal;delete ctx.nativeReglesSalaireMaxJournal;delete ctx.nativeBancVersion;delete ctx.nativeFinisseursVersion;delete ctx.nativeRepriseHistorique;delete ctx.nativeObjectifMontantHistorique;ctx.nativeReglesPretsJournal=options.pretsPros===false?undefined:REGLES_PRETS_JOURNAL;}
     if(seed!==a.e){reason=a.c+' : résultat différent de celui noté';return i;}
     if(apres)apres(i+1);
    }
    return count;
   };
   const restaurerBase=()=>{
    restorePrior({...base,fromSave:false,state:()=>({state:JSON.parse(base.text),playback:null,saveError:false})});
    ctx.nativeProgrammeEffets=base.programme;
    if(ctx.nativeRolesAvantAlignement===true)run('CDStaffCareer.desaligner(S,nativeAnnulationRoles)');
   };
   let essais=0;
   function essayer(){
    toutProjeter=false;pris.fill(0);choix.fill(null);
    const essaisAvant=essais;
    let applied=apply(n),meilleur={applied,pris:pris.slice(),reason};
    // Retour sur le dernier choix de séances encore ouvert (au plus 8 essais).
    while(applied<n&&essais<8){
     let j=-1;for(let k=applied;k>=0;k--)if(choix[k]&&pris[k]+1<choix[k].length){j=k;break;}
     if(j<0)break;
     essais++;pris[j]++;for(let k=j+1;k<n;k++){pris[k]=0;choix[k]=null;}
     restaurerBase();applied=apply(n);
     if(applied>meilleur.applied)meilleur={applied,pris:pris.slice(),reason};
    }
    // Dernier essai : séances toujours projetées, comme avant le rattrapage des anciens programmes.
    if(applied<n&&essais>essaisAvant){
     toutProjeter=true;restaurerBase();applied=apply(n);
     if(applied>meilleur.applied)meilleur={applied,pris:pris.slice(),reason,toutProjeter:true};
    }
    return meilleur;
   }
   const essayerRoles=()=>{
    let meilleur=essayer();
    // Repli : journal écrit avant l'alignement des rôles (#1512) sur ce profil d'avant. Mêmes lignes rejouées avec
    // les rôles d'avant ; retenu seulement s'il reprend plus d'actions (la graine notée départage, comme ci-dessus).
    if(meilleur.applied<n&&annulationRoles){
     ctx.nativeAnnulationRoles=annulationRoles;ctx.nativeRolesAvantAlignement=true;
     restaurerBase();
     const autre=essayer();autre.rolesAnciens=true;
     if(autre.applied>meilleur.applied)meilleur=autre;
     else delete ctx.nativeRolesAvantAlignement;
    }
    return meilleur;
   };
   let meilleur=essayerRoles();
   // Repli du banc (voir candidatDemarqueBanc) : rencontres déjà au calendrier en ancien banc, mêmes lignes rejouées.
   if(meilleur.applied<n&&candidatDemarqueBanc&&!demarqueBanc){
    const baseSauvegardee=base;
    delete ctx.nativeRolesAvantAlignement;restaurerBase();
    demarquerBanc();
    base=prendreBase();
    const autre=essayerRoles();
    if(autre.applied>meilleur.applied){meilleur=autre;demarqueBanc=true;cleanSave=null;}
    else base=baseSauvegardee;
   }
   let applied=meilleur.applied;
   if(applied<n){
    if(meilleur.rolesAnciens===true)ctx.nativeRolesAvantAlignement=true;else delete ctx.nativeRolesAvantAlignement;
    toutProjeter=meilleur.toutProjeter===true;
    // Action divergente : retour au profil chargé puis reprise des seules actions confirmées (plus longue suite trouvée).
    applied=meilleur.applied;reason=meilleur.reason;pris.splice(0,n,...meilleur.pris);
    restaurerBase();
    if(apply(applied)!==applied){restaurerBase();applied=0;}
   }
   // Ancien journal (avant la reprise avant le match) qui s'arrête en plein match : reprise jusqu'à la veille de son coup
   // d'envoi ; les lignes du match interrompu sont conservées à part, jamais effacées.
   let matchCut=null;
   if(matchOpenNow()){
    const kick=actions.slice(0,applied).map(a=>a.c).lastIndexOf('begin_match');
    if(kick>=0){
     restaurerBase();
     if(apply(kick)===kick&&!matchOpenNow())matchCut=kick;
     else{restaurerBase();if(apply(applied)!==applied){restaurerBase();applied=0;}}
    }
   }
   // Corrections de fin de reprise. Rejeu avec les rôles d'avant : alignement des rôles maintenant, comme au chargement d'un
   // profil d'alors.
   const rolesAvant=ctx.nativeRolesAvantAlignement===true,annulation=ctx.nativeAnnulationRoles;
   let reprisePartielle=applied<actions.length,migre=false,contratsAdaptes=false;
   if(matchCut!==null){applied=matchCut;matchResumeNotice=PRE_MATCH_NOTICE;}
   const terminer=nombre=>{
    delete ctx.nativeRolesAvantAlignement;
    if(rolesAvant){delete ctx.nativeAnnulationRoles;run('CDStaffCareer.alignRoles(S)');}
    delete ctx.nativeAnnulationRoles;
    ctx.nativeReglesDettesJournal=REGLES_DETTES_JOURNAL;
    migre=(!nombre||versionAction(actions[nombre-1])!==REGLES_DETTES_JOURNAL)&&reprendreFinances();
    contratsAdaptes=run('nativeCorrigerContrats()');
    // Partie en cours : le centre s'ouvre à la reprise, après le rejeu de ses anciennes actions.
    if(centreVoulu()&&run('nativeCentreParDefaut()'))contratsAdaptes=true;
   };
   const reposerRoles=()=>{if(rolesAvant){ctx.nativeAnnulationRoles=annulation;ctx.nativeRolesAvantAlignement=true;}};
   terminer(applied);
   // Filet anti-blocage : carrière reprise et corrigée que le contrôle de la sauvegarde refuse pourtant (action fautive notée
   // par une version d'avant le filet : chaque sauvegarde était refusée, chaque relance la rejouait). Reprise jusqu'à la
   // DERNIÈRE action après laquelle la carrière, corrigée de même, passe le contrôle (une faute réparée depuis ne coûte
   // rien) ; la suite est conservée à part. Doute, ou profil de départ refusé lui aussi : tout est gardé, comme avant.
   let filetCause=null;
   if(filetActif&&applied>0){
    let refus=null;
    try{peek('nativeSectionsFresh=false');if(sectionsOn)run('nativeStateVersions.reset()');run('save()');validerCarriere(true,'reprise du journal');}catch(error){if(error?.validation===true)refus=error;}
    if(refus){
     const total=applied,bons=new Set();let vues=0,doute=false,bon=-1;
     const revenir=k=>{reposerRoles();restaurerBase();if(apply(k)!==k)return false;terminer(k);return true;};
     // Passage unique : après chaque action, corrections et contrôle sur une copie de la carrière.
     const essai=k=>{
      const g=seed,h=clock,m=copyStore(store);vues=k;
      run('globalThis.nativeFiletVraie=S;S=JSON.parse(JSON.stringify(S));');
      try{terminer(k);const etat=filetEtat();if(etat==='bon')bons.add(k);else if(etat==='doute')doute=true;}catch{doute=true;}
      finally{run('S=nativeFiletVraie;delete globalThis.nativeFiletVraie;nativeSaveSections=null;nativeSectionsFresh=false;');seed=g;clock=h;store=m;reposerRoles();}
     };
     try{
      reposerRoles();restaurerBase();apply(total,essai);
      // Suite retenue vérifiée pour de bon, sans copie ; actions que le passage n'a pas pu voir : essayées une à une.
      for(let k=total-1;k>=0&&!doute;k--){
       if(k>0&&k<=vues&&!bons.has(k))continue;
       if(!revenir(k))continue;
       const etat=filetEtat();if(etat==='doute')doute=true;else if(etat==='bon'){bon=k;break;}
      }
     }catch{doute=true;}
     if(doute||bon<0){bon=-1;if(!revenir(total))throw Error('Reprise du journal impossible.');filetSain=doute;}
     else{applied=bon;reprisePartielle=true;if(matchCut!==null){matchCut=null;matchResumeNotice=null;}filetCause=refus;}
    }
   }
   const reprises=actions.slice(0,applied).map((a,i)=>{
    // vMarche et vRecrue restent absentes sur une ligne de main : absente vaut 0 au rejeu suivant.
    const ligne={...a,vDettes:versionAction(a)};
    if(utilise[i]!==undefined)ligne.w=utilise[i];
    return ligne;
   });
   // Un seul geste : une écriture impossible (disque plein) laisse le journal d'origine en place pour le lancement suivant.
   const raison=reprisePartielle?'non-rejoue':matchCut!==null?'avant-match':null,kept=raison?journal.remplacer(raison,loadedSha,reprises):null;
   if(!raison)journal.reset(loadedSha,reprises);
   // Une reprise journalisée peut avoir relancé un ancien direct : après une panne, le manager reprend la main.
   pauseReprise=mettreDirectReprisEnPause();
   // Texte de la carrière reprise en mémoire (copie d'annulation de la prochaine commande, profil d'une écriture directe).
   // Actions rejouées sans projection : versions des sections de la carrière toutes relues à la projection suivante.
   projectionCache.clear();peek('nativeSectionsFresh=false');if(sectionsOn)run('nativeStateVersions.reset()');if(applied||resumeCheckpoint||contratsAdaptes||migre||demarqueBanc||demarque)run('save()');cleanSave=typeof store['bdt-v1']==='string'?store['bdt-v1']:null;
   const ms=Math.round(performance.now()-started);
   // Avis du filet : court (une ligne en pied d'écran), sans nom technique ; `stockage:false` : la sauvegarde, elle, marche.
   if(filetCause){
    const annulees=actions.length-applied;
    journalNotice={alert:true,stockage:false,replayed:applied,total:actions.length,ms,journal:kept,diagnostic:filetCause.filet?.fichier??null,text:(annulees+' action'+(annulees>1?'s annulées':' annulée')+' sur '+actions.length+'. '+filetAntiBlocage.phrase(filetCause.filet?.rapport?.lieu??null)).trim()};
   }else journalNotice=kept&&matchCut===null?{alert:true,replayed:applied,total:actions.length,ms,text:applied+' action'+(applied>1?'s':'')+' sur '+actions.length+' reprise'+(applied>1?'s':'')+' depuis le journal de sauvegarde ; la suite n’a pas pu être rejouée ('+reason+' ; journal conservé : '+kept+').'}
    :{alert:false,replayed:applied,total:actions.length,ms,text:applied+' action'+(applied>1?'s':'')+' reprise'+(applied>1?'s':'')+' depuis le journal de sauvegarde après un arrêt imprévu.'};
   return true;
  }
  let reprise=false;try{reprise=resumeJournal();}catch(e){throw e.syscall===undefined?e:Error('Ta sauvegarde ne peut pas être reprise pour le moment : '+profilSecours.causeClaire(e)+' Rien n’est perdu : relance le jeu ensuite.');}
  if(!reprise){reprendreFinances();const corriges=run('nativeCorrigerContrats()'),centre=centreVoulu()&&run('nativeCentreParDefaut()');if(corriges||centre)run('save()');}
  // Annulation faite en quittant (ou juste avant) : dite maintenant.
  if(filetActif&&!profileError){const avis=filetAntiBlocage.lireAvis(dataDir,loadedSha);if(avis){filetAntiBlocage.retirerAvis(dataDir);if(!journalNotice?.alert)journalNotice={alert:true,stockage:false,text:avis.text};}}
  // Le jalon influe sur l'humeur des tribunes. Rejouer d'abord les actions avec l'objectif qu'elles avaient.
  if(loadedProfile&&!profileError&&run("nativeSystems.domain('clubStrategy').resumePresidentObjective()")){
   resumeCheckpoint??=captureResumeCheckpoint();
   cleanSave=null;
   run('nativeSectionsFresh=false;if(typeof nativeStateVersions!=="undefined")nativeStateVersions.reset();');
   // Cible corrigée et nouvelle base du journal publiées ensemble avant la première commande : après une coupure,
   // le journal se rejoue sur le profil corrigé (même verdict, même confiance). Écriture impossible : la commande
   // suivante réessaie (resumeCheckpoint).
   // Échec visible (indicateur de sauvegarde impossible) ; « Continuer » réessaie lui aussi avant de noter une journée.
   try{fullSave();cleanSave=typeof store['bdt-v1']==='string'?store['bdt-v1']:null;}catch{peek('lastSaveError=true');}
  }
  if(!matchResumeNotice&&!profileError)matchResumeNotice=legacyMatchNotice();
  repriseTerminee=true;
  // Harnais de tests en processus (tests/monde-harness.cjs) : accès direct à la VM de la carrière.
  // Jamais exposé par le protocole stdio (options fixées par le code appelant).
  // Points de reprise des simulations (tests/helpers/carriere-reprise.cjs) : état de la carrière (texte de S), graine
  // et magasin, relevés hors de tout match en cours ; la reprise les pose comme le retour arrière d'une commande
  // refusée, puis vide les mémoires de projection (simples caches).
  // Mémoires du budget (club-budget.cjs, budget…Memo) : valides tant que la carrière est le même objet et que leur clé
  // (saison, semaine, effectifs…) ne change pas, elles gardent des valeurs calculées plus tôt dans la semaine ou la
  // saison. Elles sont donc relevées avec le point de reprise et reposées sur la carrière reprise (membres du staff
  // relus par leur place dans S, ou copiés s'ils n'y sont plus) : sinon la reprise recalcule des charges et des
  // affluences que la partie d'une traite gardait (écart dès la première journée suivante).
  function memosBudgetReprise(){return `({
   noms:['budgetLimitesMemo','budgetRepereMemo','budgetStaffMemo','budgetReceptionsMemo','budgetReputationMemo','budgetConseilsMemo','budgetForcesDemandeMemo'],
   lire(){const gens=(S?.staffCareer?.people||[]).flat(),place=new Map(gens.map((p,i)=>[p,i])),out={};
    for(const nom of this.noms){let m;try{m=eval(nom);}catch(e){continue;}if(!m||m.etat!==S){out[nom]=null;continue;}
     const c={...m};delete c.etat;
     if(nom==='budgetStaffMemo')c.parClub=[...m.parClub].map(([id,l])=>[id,l.map(p=>place.has(p)?{i:place.get(p)}:{copie:p})]);
     if(nom==='budgetForcesDemandeMemo')c.projection=-1;
     out[nom]=c;}
    return JSON.stringify(out,(k,v)=>Object.prototype.toString.call(v)==='[object Map]'?{nativeMap:[...v]}:v);},
   poser(texte){const memos=JSON.parse(texte,(k,v)=>v&&typeof v==='object'&&Array.isArray(v.nativeMap)?new Map(v.nativeMap):v),gens=(S?.staffCareer?.people||[]).flat();
    for(const [nom,c] of Object.entries(memos)){if(!this.noms.includes(nom))continue;let m=null;
     if(c){m={...c,etat:S};
      if(nom==='budgetStaffMemo')m.parClub=new Map(c.parClub.map(([id,l])=>[id,l.map(x=>x.copie??gens[x.i])]));}
     globalThis.nativeMemoReprise=m;try{eval(nom+'=globalThis.nativeMemoReprise');}finally{delete globalThis.nativeMemoReprise;}}}
  })`;}
  const MEMOS_REPRISE=memosBudgetReprise();
  const etatReprise=()=>{flush();if(preMatch||pendingCommit)throw Error('Point de reprise impossible : match ou écriture en cours.');return {seed,clock,store:copyStore(store),state:run('JSON.stringify(S)'),memos:run(MEMOS_REPRISE+'.lire()')};};
  const reprendre=etat=>{
   flush();seed=etat.seed>>>0;clock=etat.clock;store=copyStore(etat.store);cleanSave=null;preMatch=null;undoPending=false;
   ctx.nativeRepriseTexte=etat.state;ctx.nativeRepriseMemos=etat.memos??'{}';
   try{run('S=JSON.parse(nativeRepriseTexte);pendingSave=null;nativeSaveSections=null;nativeSectionsFresh=false;nativeSystems.clearTransient(false);if(typeof nativeStateVersions!=="undefined")nativeStateVersions.reset();'+MEMOS_REPRISE+'.poser(nativeRepriseMemos);');}finally{delete ctx.nativeRepriseTexte;delete ctx.nativeRepriseMemos;}
   projectionCache.clear();sectionMemo.abort();knowledgeMemo.clear();projectionState=null;versionsSynced=false;stateEpoch++;
  };
  if(options.testVm===true)return {handle,close,flush,pending,programme:()=>programmeDeLaCarriere(),vm:{ctx,run:(source,timeout=180000)=>vm.runInContext(source,ctx,{timeout}),seed:()=>seed,setSeed:value=>{seed=value>>>0;},store:()=>store,etat:etatReprise,reprendre}};
  return {handle,close};
 }catch(e){close();throw e;}
}
module.exports={createBridge,nationalFacts,applicationRoot,IMPORT_LIMIT_BYTES,REQUEST_LIMIT_BYTES,WORLD_IMPORT_LIMIT_BYTES,WORLD_REQUEST_LIMIT_BYTES,EXTENDED_IMPORT_LIMIT_BYTES,EXTENDED_REQUEST_LIMIT_BYTES,CHAMP_IMPORT_LIMIT_BYTES,CHAMP_REQUEST_LIMIT_BYTES,CORE_FILES:Object.freeze([...MODULES])};
// Harnais de test : un processus qui charge ce fichier comme bibliothèque prépare des carrières de test (le jeu le
// lance toujours comme programme, engine_bridge.gd, et aucun module du jeu ne le charge). Les Godot qu'il ouvre
// ensuite héritent de ce drapeau et gardent la feuille « historique » des carrières sans réglage (calage, tests
// d'avant la composition « comme FM »). Un test de la vraie règle le retire de l'environnement de son Godot.
if(require.main!==module&&process.env.CD_HARNAIS_FEUILLE_HISTORIQUE===undefined)process.env.CD_HARNAIS_FEUILLE_HISTORIQUE='1';
if(require.main===module){
 let bridge,bridgeOptions;
 // Plusieurs carrières (native/engine/career-slots.cjs) : ranger, rouvrir, supprimer, moteur fermé puis relancé.
 const careerSlots=require('./career-slots.cjs');
 const careerSlotHost={get bridge(){return bridge;},set bridge(value){bridge=value;},get options(){return bridgeOptions;},create:createBridge,archivedOnExit:null};
 const careerSlotCommand=request=>careerSlots.command(request,careerSlotHost);
 const careerLoadCommands=new Set(['new_career','import','restore_checkpoint','recover_profile']);
 try{const rawSeed=process.env.CD_GODOT_SEED;let seed;if(rawSeed!==undefined){seed=Number(rawSeed);if(!/^(0|[1-9]\d*)$/.test(rawSeed)||!Number.isInteger(seed)||seed<0||seed>0xffffffff)throw Error('CD_GODOT_SEED doit être un entier entre 0 et 4294967295.');}const index=process.argv.indexOf('--data-dir');/* Match en temps forts : mode de base du jeu. Repli sur le direct d'origine : CD_MATCH_TEMPS_FORTS=0. */const niveauTempsForts=process.env.CD_MATCH_TEMPS_FORTS==='0'?null:(process.env.CD_MATCH_TEMPS_FORTS_NIVEAU||'dynamique');bridgeOptions={partieJoueur:process.env.CD_HARNAIS_FEUILLE_HISTORIQUE!=='1',dailyCalendar:true,mandatoryPress:true,internationalCareer:true,deferredCommits:true,journal:true,lightErrors:true,/* Poste de sélectionneur sans candidature : jamais dans le jeu (explicitement faux ici, quel que soit partieJoueur) ; seul l'argument du harnais, posé par engine_bridge.gd dans l'éditeur, l'active. */posteDirect:process.argv.includes('--harnais-poste-direct'),...(process.argv.includes('--events')||process.env.CD_EVENTS==='1'?{onEvent:e=>{try{process.stderr.write('CD_EVENT '+JSON.stringify(e)+'\n');}catch{}}}:{}),...(niveauTempsForts?{matchHighlights:niveauTempsForts}:{}),...(seed===undefined?{}:{seed}),dataDir:index>=0?process.argv[index+1]:path.join(process.env.LOCALAPPDATA||require('node:os').homedir(),'CadrageDebordement','PrototypeGodot')};/* Semaine de doublon (écran du 08/12/2026) : active dans le jeu ; coupée pour les suites écrites avant, comme la feuille historique. */bridgeOptions.semaineDoublon=bridgeOptions.partieJoueur;
  bridgeOptions.archivedCareer=dataDir=>careerSlots.archivedCareer(dataDir,careerSlotHost.archivedOnExit);
  bridge=createBridge(bridgeOptions);
 }
 catch(e){process.stdout.write(JSON.stringify({id:null,ok:false,model:null,error:e.message})+'\n');process.exitCode=1;return;}
 const input=readline.createInterface({input:process.stdin,crlfDelay:Infinity}),delta=require('./model-delta.cjs').createEncoder();
 let commandes=0;
 input.on('line',line=>{
  // L'interface Godot annonce la révision du modèle qu'elle détient : réponse différentielle.
  let result,base=null;try{const bytes=Buffer.byteLength(line);if(bytes>CHAMP_REQUEST_LIMIT_BYTES)throw Error('Message trop volumineux.');const request=JSON.parse(line);if(bytes>REQUEST_LIMIT_BYTES){if(request.command!=='import'||typeof request.payload?.text!=='string'||Buffer.byteLength(request.payload.text,'utf8')>CHAMP_IMPORT_LIMIT_BYTES)throw Error('Message trop volumineux.');const document=JSON.parse(request.payload.text),edition=worldEditions.forState(document?.state);/* Export compressé (v4) : son édition n'est connue qu'après décompression ; parseSaveDocument compare alors le fichier au plafond de l'édition. */const compressed=document?.exportVersion===4&&typeof document.data==='string';if(!compressed&&(!edition||bytes>edition.limits.requestBytes||Buffer.byteLength(request.payload.text,'utf8')>edition.limits.saveBytes))throw Error('Message trop volumineux.');}if(Number.isSafeInteger(request?.base))base=request.base;
   if(request?.command==='career_slots'){
    result=careerSlotCommand(request);if(result.reopened&&base!==null)base=-1;
   }else if(request?.command==='restore_previous'){
    // Sauvegarde principale abîmée, ou carrière bloquée : reprise de la précédente, moteur relancé (profil-secours.cjs).
    result=profilSecours.command(request,careerSlotHost);if(result.reopened&&base!==null)base=-1;
   }else{
    result=bridge.handle(request);
    if(result.ok&&careerLoadCommands.has(request.command))careerSlotHost.archivedOnExit=null;
   }
   careerSlots.proposerReprise(bridgeOptions.dataDir,result);
  }catch(e){result={id:null,ok:false,model:null,error:e.message};}
  // La réponse part d'abord ; la décision courante en attente est écrite ensuite, pendant que l'interface affiche.
  // Par étapes (voir flushStep) : une commande arrivée entre deux étapes est lue sans attendre la fin de l'écriture.
  // Contrôle du filet (≈ 0,3 s) : après 0,7 s sans commande, une rafale de décisions n'attend donc pas et n'est contrôlée
  // qu'une fois (coupure avant lui : le chargement contrôle les actions reprises).
  const tour=++commandes;
  const step=()=>{let done=true;try{done=bridge.handle.flushStep();}catch{}if(!done)suite();};
  const suite=()=>{if(bridge.handle.filetSeul?.())setTimeout(()=>{if(tour===commandes)step();},700).unref();else setImmediate(step);};
  process.stdout.write(bridge.handle.afficher(base===null?JSON.stringify(require('./model-delta.cjs').materialize(result)):delta.encode(result,base))+'\n',()=>suite());if(result.ok&&line&&JSON.parse(line).command==='shutdown'){input.close();process.stdin.destroy();}
 });
 input.on('close',()=>bridge.close());process.on('exit',()=>bridge.close());
}
