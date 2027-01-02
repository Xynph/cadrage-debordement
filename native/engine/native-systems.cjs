'use strict';
const academyGroups=require('./academy-groups.cjs'),matchNotes=require('./match-notes.cjs');
// Feuille de statistiques réaliste (match-stats.cjs) : la même que l'écran de match, enregistrée par les notes.
const matchStats=require('./match-stats.cjs');
// Formes féminines des banques de textes pour une manager (accords-manager.cjs).
const accordsManager=require('./accords-manager.cjs');
// Effets d'un match simulé sur les joueurs (effets-simules.cjs) : installé tel quel dans la VM (CDEffetsSimules).
const effetsSimules=require('./effets-simules.cjs');
// Direct du match de la sélection dirigée (selection-direct.cjs, « bulle ») : installé tel quel dans la VM (CDSelectionDirect).
const selectionDirect=require('./selection-direct.cjs');
// Règles de la liste européenne (CDEpcr, liste-europe.cjs) : chargées hors du texte injecté, pour que le nom du
// fichier ne soit pas lu comme un texte du jeu (tests/jeu-base-sans-nom-reel.cjs).
const reglesListeEurope=require('./epcr-eligibility.cjs');
// Niveau calculé selon le poste et le rôle (niveau-calcule.cjs, fonctions pures sans require) : son texte est injecté
// tel quel dans la VM (CDNiveauCalcule), lu par le Niveau du match (role-joueur.cjs).
const niveauCalculeSource=require('node:fs').readFileSync(require('node:path').join(__dirname,'niveau-calcule.cjs'),'utf8');
// Fil du multiplex (multiplex-fil.cjs, fonctions pures sans require) : injecté tel quel dans la VM (CDMultiplexFil).
const multiplexFilSource=require('node:fs').readFileSync(require('node:path').join(__dirname,'multiplex-fil.cjs'),'utf8');
// Closed production manifest. Each domain owns its rules and strict validator;
// the worker remains the only disk transaction and save authority.
const domains={clubMeetings:require('./club-meetings.cjs'),matchTalks:require('./match-talks.cjs'),matchDelegation:require('./match-delegation.cjs'),sceneInvitations:require('./scene-invitations.cjs'),playerMatchHistory:require('./player-match-history.cjs'),staffEmployment:require('./staff-employment.cjs'),customCompetition:require('./custom-competition.cjs'),interclubMarket:require('./interclub-market.cjs'),staffMentoring:require('./staff-mentoring.cjs'),performanceAnalysis:require('./performance-analysis.cjs'),press:require('./press.cjs'),relationships:require('./relationships.cjs'),clubWorld:require('./club-world.cjs'),academyPathways:require('./academy.cjs'),clubStrategy:require('./club-strategy.cjs'),clubSupport:require('./club-support.cjs'),managerCareer:require('./manager-career.cjs'),playbook:require('./playbook.cjs'),coachNotebook:require('./coach-notes.cjs'),staffCareer:require('./staff-career.cjs'),regenScouting:require('./regen-scouting.cjs'),youthDevelopment:require('./youth-development.cjs'),academyIntake:require('./academy-intake.cjs'),jiff:require('./jiff.cjs'),youthNational:require('./youth-national.cjs'),formationFees:require('./formation-fees.cjs'),academyFollowUp:require('./academy-follow-up.cjs'),youthMatches:require('./youth-matches.cjs'),matchNotes,espoirsMatch:require('./espoirs-match.cjs'),preseason:require('./avant-saison.cjs'),reprise:require('./reprise.cjs'),leagueDetail:require('./league-detail.cjs')};
const files=Object.freeze([...new Set(Object.values(domains).flatMap(d=>d.files))]);
const commands=Object.freeze(Object.values(domains).flatMap(d=>d.commands));
if(new Set(commands).size!==commands.length)throw Error('Commandes natives de domaine en double.');
function bootstrap(){
 const definitions=Object.entries(domains).map(([key,d])=>JSON.stringify(key)+':('+d.factory.toString()+')()').join(',');
 return `// Accord des textes qui parlent du manager ou s'adressent à lui (identite-manager.cjs) : forme féminine pour une
 // manager, masculine sinon (toutes les carrières d'avant, sans identité : textes inchangés).
 function accordManager(masculin,feminin){return typeof S!=='undefined'&&S&&S.identiteManager&&S.identiteManager.genre==='f'?feminin:masculin;}
 ${accordsManager.prelude}
 ${domains.clubMail.prelude}
 ${require('./club-world.cjs').prelude}
 ${domains.pretsPros.prelude}
 ${domains.imprevus.prelude}
 ${domains.dilemmes.prelude}
 ${domains.affairesTransferts.prelude}
 ${domains.fragilite.prelude}
 const nativeProgressionAge=${JSON.stringify(require('./progression-age.json'))};
 const nativePyramide=${JSON.stringify(require('./pyramide.json'))};
 ${require('./choix-formation.cjs').prelude}
 ${domains.preSaison.prelude}
 ${domains.jaugeConseil.prelude}
 ${domains.moralVestiaire.prelude}
 ${domains.renvoiManager.prelude}
 ${domains.capPresident.prelude}
 ${domains.reputationManager.prelude}
 ${domains.passeManager.prelude}
 ${domains.diplomesManager.prelude}
 ${domains.attributsStaff.prelude}
 ${domains.attributsManager.prelude}
 ${domains.arriveeClub.prelude}
 ${domains.negoDonnant.prelude}
 ${domains.conversations.prelude}
 ${domains.conversationsStaff.prelude}
 ${domains.conversationsGroupe.prelude}
 const nativeStaffCareerSources=(()=>{const freeze=value=>{if(value&&typeof value==='object'){Object.values(value).forEach(freeze);Object.freeze(value);}return value;};return freeze(typeof nativeStaffCareerSourcesText==='string'?JSON.parse(nativeStaffCareerSourcesText):{});})();
 let nativeStaffTransition=null;
 const CDNiveauCalcule=(()=>{const module={exports:{}};${niveauCalculeSource}
 return module.exports;})();
 const CDMultiplexFil=(()=>{const module={exports:{}};${multiplexFilSource}
 return module.exports;})();
 const CDMatchNotesMoteur=(${matchNotes.moteur.toString()})();
 const CDMatchStats=(${matchStats.fabrique.toString()})();
 const CDEffetsSimules=(${effetsSimules.fabrique.toString()})();
 const CDSelectionDirect=(${selectionDirect.fabrique.toString()})();
 const CDEpcr=(${reglesListeEurope.factory.toString()})();
 const nativeSystems=(()=>{
  const domains={${definitions}},owners=new Map(),memo=new Map(),memoStats={};
  // Domaines mémorisables : projections coûteuses relues sans changement entre deux décisions (marché entre clubs,
  // carrière du manager, staff…), sans état transitoire ni dépendance au déroulé d'une commande.
  const MEMO_DOMAINS=new Set(['interclubMarket','managerCareer','regenScouting','clubSupport','staffCareer','coachNotebook','youthDevelopment','staffMentoring','clubWorld','performanceAnalysis','staffEmployment','staffNegociation','press','rechercheCiblee','conseilJeu']);
  // Domaines dont la liste est faite club par club (interclub-market.cjs).
  const PAR_CLUB=new Set(['interclubMarket']);
  // Domaines mémorisables que les simulations du harnais lisent (rendez-vous médicaux, conférence de presse).
  const MINIMAL_GARDES=new Set(['clubSupport','press']);
  // Réglage hors de S dont dépend une projection mémorisée (d.memoKey, ex. presse obligatoire) : un autre réglage périme la mémoire.
  const extraOf=d=>typeof d.memoKey==='function'?String(d.memoKey()):'';
  ${Object.entries(domains).map(([key,d])=>d.commands.map(c=>`owners.set(${JSON.stringify(c)},domains[${JSON.stringify(key)}]);`).join('')).join('')}
  return {
   domain(id){return domains[id]||null;},
   project(){return S?Object.fromEntries(Object.entries(domains).map(([key,d])=>[key,d.project()])):{};},
   // Texte JSON de project(), identique caractère pour caractère, avec mémoire par domaine : un domaine de MEMO_DOMAINS
   // (projection lourde, sans état transitoire) dont les sections de premier niveau de S lues lors du dernier calcul ont
   // exactement le même texte qu'alors reprend son texte précédent au lieu d'être recalculé. Les sections lues sont
   // relevées par un mandataire posé sur S le temps du calcul ; une énumération des clés de S rend le domaine
   // dépendant de tout l'état. CD_MEMO_DOMAINES=0 coupe la mémoire ; CD_VERIFIER_MEMO=1 recalcule et compare.
   projectText(sections){
    if(!S)return '{}';
    if(!sections||nativeMemoDomains===false){memo.clear();return JSON.stringify(this.project());}
    return '{'+this.projectParts(sections).map(([key,text])=>JSON.stringify(key)+':'+text).join(',')+'}';
   },
   // Même calcul que projectText, domaine par domaine : [clé, texte] dans l'ordre des domaines (texte repris de la
   // mémoire = même chaîne qu'au calcul précédent). « skip » (Set de clés de MEMO_DOMAINS, direct du match) : ces
   // domaines ne sont ni calculés ni repris ; leur texte vaut null et l'appelant garde leur dernière présentation.
   projectParts(sections,skip=null){
    if(!S)return [];
    const parts=[];
    // Simulations de carrière (option projectionMinimale, harnais testVm) : les domaines lourds que le harnais ne lit pas
    // (marché, staff, centre…) ne sont ni calculés ni rendus ; seuls ceux de MINIMAL_GARDES le sont.
    const minimale=typeof nativeProjectionMinimale!=='undefined'&&nativeProjectionMinimale===true;
    for(const [key,d] of Object.entries(domains)){
     let text;
     if(minimale&&MEMO_DOMAINS.has(key)&&!MINIMAL_GARDES.has(key)){continue;}
     if(skip&&skip.has(key)&&MEMO_DOMAINS.has(key)){parts.push([key,null]);continue;}
     if(!MEMO_DOMAINS.has(key)){text=JSON.stringify(d.project());}
     else{
      const hit=memo.get(key);
      const extra=extraOf(d),stale=hit?hit.all||hit.extra!==extra?['*']:hit.deps.filter(([k,t])=>sections.get(k)!==t).map(([k])=>k):null;
      memoStats[key]=stale===null?'calcul':stale.length?'périmé:'+stale.join('+'):'repris';
      if(hit&&stale.length===0){
       text=hit.text;
       if(nativeVerifyMemo){const fresh=JSON.stringify(d.project());if(fresh!==text)throw Error('Mémoire de projection périmée : '+key+'.');}
      }else{
       // Versions des sections de la carrière (state-versions.cjs) : lectures relevées partie par partie (club du
       // manager, joueur par joueur et champ par champ ; manager clé par clé). Sinon, sections de premier niveau.
       const real=S,fine=typeof nativeStateVersions!=='undefined'&&sections===nativeStateVersions.current();
       let read=new Set(),all=false,traced,done=null;
       if(fine){const t=nativeStateVersions.trace(real);traced=t.proxy;read=t.read;all=()=>t.all();done=t.done;}
       else traced=new Proxy(real,{get(t,k,r){if(typeof k==='string')read.add(k);return Reflect.get(t,k,t);},has(t,k){if(typeof k==='string')read.add(k);return Reflect.has(t,k);},ownKeys(t){all=true;return Reflect.ownKeys(t);},getOwnPropertyDescriptor(t,k){if(typeof k==='string')read.add(k);return Reflect.getOwnPropertyDescriptor(t,k);}});
       S=traced;
       // Liste faite club par club : reprise partielle seulement si la santé des autres clubs est le seul changement ; ce que le
       // dernier calcul complet avait lu reste alors lu.
       const partielle=fine&&PAR_CLUB.has(key)&&stale!==null&&stale.length===1&&stale[0]==='clubs~sante';
       try{text=fine&&PAR_CLUB.has(key)?nativeStateVersions.passeListe(key,partielle,()=>JSON.stringify(d.project())):JSON.stringify(d.project());}finally{S=real;done?.();}
       if(partielle)for(const [k] of hit.deps)read.add(k);
       memo.set(key,{text,extra,all:typeof all==='function'?all():all,deps:[...read].map(k=>[k,sections.get(k)])});
      }
     }
     if(text!==undefined)parts.push([key,text]);
    }
    return parts;
   },
   memoDomains(){return [...MEMO_DOMAINS];},
   clearMemo(){memo.clear();},
   memoStats(){return {...memoStats};},
   // Texte gardé d'un domaine (tests : comparé à un calcul complet).
   memoTexte(key){return memo.get(key)?.text??null;},
   validate(state){
    // Only the actual in-flight career may finish its staff clock early. An
    // imported/cloned object never matches this private identity guard.
    if(state&&state===nativeStaffTransition?.state&&state.season===nativeStaffTransition.completed+1&&state.staffCareer?.lastAdvancedSeason===nativeStaffTransition.completed-1)domains.staffCareer.advance(state,nativeStaffTransition.completed);
    if(state)for(const d of Object.values(domains))d.validate(state);
   },
   // keepMemo : carrière rétablie à l'identique (commande refusée) ; la mémoire, indexée par les versions des sections
   // lues, reste juste.
   clearTransient(keepMemo){if(!keepMemo)memo.clear();nativeStaffTransition=null;for(const d of Object.values(domains))if(d.clearTransient)d.clearTransient();},
   execute(command,payload){const owner=owners.get(command);if(!owner)throw Error('Commande de domaine inconnue.');return owner.execute(command,payload);},
   installHooks(){for(const d of Object.values(domains))d.installHooks();}
  };
 })();
 const CDStaffCareer=nativeSystems.domain('staffCareer');
 const CDMatchNotes=nativeSystems.domain('matchNotes');
 const CDYouthDevelopment=nativeSystems.domain('youthDevelopment');
 const CDJiff=nativeSystems.domain('jiff');
 const CDDiscipline=nativeSystems.domain('discipline');
 const CDYouthNational=nativeSystems.domain('youthNational');
 // Suivi du centre : le chantier des compétitions de jeunes s'y branche par CDAcademyFollowUp.connect().
 const CDAcademyFollowUp=nativeSystems.domain('academyFollowUp');
 // Championnats actifs : le monde appelle CDLeagueDetail.quickFixture/simulate pour les résultats rapides.
 const CDLeagueDetail=nativeSystems.domain('leagueDetail');
 // Multiplex de la journée (match-multiplex.cjs) : la validation du monde garde le déroulé montré.
 const CDMultiplex=nativeSystems.domain('multiplex');
 const CDNativeAcademyGroups=(${academyGroups.toString()})();
 const nativeBaseValidator=validateCareer;
 validateCareer=state=>{
  nativeSystems.domain('clubMail').migrerSignaturesLibres(state);CDStaffCareer.alignRoles(state);
  const result=nativeBaseValidator(state);nativeSystems.validate(state);if(state)CDNativeAcademyGroups.validate(state);return result;
 };
 nativeSystems.installHooks();
 CDNativeAcademyGroups.installHooks();
 const staffBaseRoll=rollDevelopmentYear;
 rollDevelopmentYear=function(){
  const before=S?.staffCareer?S.clubs.flatMap(c=>c.players.map(player=>({player,clubId:c.id}))):[];
  const result=staffBaseRoll();
  if(S?.staffCareer){const remaining=new Set(S.clubs.flatMap(c=>c.players.map(p=>p.id)));for(const row of before)if(!remaining.has(row.player.id))CDStaffCareer.captureRetirement(S,row.player,row.clubId);}
  return result;
 };
 const staffBaseAdvance=advanceSeason;
 advanceSeason=function(){const state=S,completed=S?.season,derniere=S?.worldMode?.week??S?.franceMode?.week??S?.round;const prior=nativeStaffTransition;nativeStaffTransition={state,completed};try{const result=staffBaseAdvance();if(S===state&&S?.season===completed+1){CDStaffCareer.advance(S,completed);nativeSystems.domain('staffMentoring').constater(S,[completed,derniere]);}return result;}finally{nativeStaffTransition=prior;}};
 // Capture entrants before their first operation, then measure actual changes.
 // Both observations remain outside import and validation.
 // Preserve existing academy/staff wrappers, their results and hook markers.
 for(const name of ['trainWeek','recordDevelopmentMatch','rollDevelopmentYear','advanceSeason','promoteYouth','managerMobilityOnSeasonStart']){
  const original=globalThis[name];if(typeof original!=='function')continue;
  const observed=function(){if(typeof S!=='undefined'&&S)CDYouthDevelopment.observe(S,name);const result=original.apply(this,arguments);if(typeof S!=='undefined'&&S)CDYouthDevelopment.observe(S,name);return result;};
  Object.assign(observed,original);globalThis[name]=observed;
 }
 nativeSystems.domain('recuperation').autourSeance();`;
}
// Extend the closed registry after its definitions, away from the shared domain list.
domains.managerPlanning=require('./manager-planning.cjs');
// Fiche d'un club (XV type, effectif, clubs suivis) : native/engine/club-sheet.cjs.
domains.clubSheet=require('./club-sheet.cjs');
// Promesses publiques en conférence de presse (native/engine/press-promises.cjs), servies par le domaine press.
domains.pressPromises=require('./press-promises.cjs');
// Courrier du club avec réponses (native/engine/club-mail.cjs) ; ses données sont injectées dans la VM par le prélude.
domains.clubMail=require('./club-mail.cjs');
// Multiplex des autres matchs de la journée et classement en direct (native/engine/match-multiplex.cjs).
domains.multiplex=require('./match-multiplex.cjs');
// Écran Match avant le coup d'envoi : forme, forces en présence, confrontations, joueurs à surveiller, clés de Gabi (native/engine/avant-match.cjs).
domains.avantMatch=require('./avant-match.cjs');
// Doublons et liste élite des Bleus (native/engine/doublons.cjs).
domains.doublons=require('./doublons.cjs');
// Incidents de match : blessures, saignements, choix du manager sur les remplacements forcés (native/engine/incidents-match.cjs).
domains.matchIncidents=require('./incidents-match.cjs');
// Programme de la semaine jour par jour : séance collective, veille, match, récupération (native/engine/programme-semaine.cjs).
domains.weekProgram=require('./programme-semaine.cjs');
// Fragilité physique des joueurs : risque de blessure modulé de −25 % à +25 % (native/engine/fragilite.cjs).
domains.fragilite=require('./fragilite.cjs');
// Familiarité au poste (0-20 par maillot) : efficacité au poste, progression par match et entraînement, oubli (native/engine/familiarite-poste.cjs).
domains.familiarite=require('./familiarite-poste.cjs');
// Staff par service : postes visés au-delà du minimum (bonus et salaire), avis des dirigeants (native/engine/staff-services.cjs).
domains.staffServices=require('./staff-services.cjs');
// Relevé mensuel des qualités (12 mois glissants, courbe de l'onglet Développement) : native/engine/releve-qualites.cjs.
domains.releveQualites=require('./releve-qualites.cjs');
// Caps des joueurs de notre club (palier de lettre franchi, relevé hebdomadaire) : native/engine/caps-joueurs.cjs.
domains.capsJoueurs=require('./caps-joueurs.cjs');
// Entraînement ciblé : chaque séance et l'entraînement au poste / au rôle font progresser leurs qualités (native/engine/entrainement-cible.cjs).
domains.entrainementCible=require('./entrainement-cible.cjs');
// Rôle promis au contrat (titulaire, rotation, espoir, appoint), enregistré à la signature (native/engine/role-contrat.cjs).
domains.roleContrat=require('./role-contrat.cjs');
// Discussion avec un joueur : phrases selon la situation, effet selon le caractère (native/engine/discussion-joueur.cjs).
domains.discussionJoueur=require('./discussion-joueur.cjs');
// Vraies conversations avec un joueur : il répond, on relance, fin naturelle (native/engine/conversations.cjs).
domains.conversations=require('./conversations.cjs');
// Conversations avec le staff (adjoint, médecin, préparateur) : même panneau, estimation selon le niveau (native/engine/conversations-staff.cjs).
domains.conversationsStaff=require('./conversations-staff.cjs');
// Réunion du groupe dans le même panneau : le capitaine répond, une voix discordante peut parler (native/engine/conversations-groupe.cjs).
domains.conversationsGroupe=require('./conversations-groupe.cjs');
// Offre guidée : prime à la signature négociable, clause libératoire, clauses payées par les clubs gérés (native/engine/clauses-contrat.cjs).
domains.clausesContrat=require('./clauses-contrat.cjs');
// Recherche ciblée du recruteur (maillot, rôle, critères, priorité, recruteurs) : native/engine/recherche-ciblee.cjs.
domains.rechercheCiblee=require('./recherche-ciblee.cjs');
// Agents de joueurs nommés : annuaire tiré par la graine, un agent par joueur (native/engine/agents-joueurs.cjs).
domains.agentsJoueurs=require('./agents-joueurs.cjs');
// Discussion avec l'agent : ton (demande, propositions) et relation gardée (native/engine/ton-agent.cjs).
domains.tonAgent=require('./ton-agent.cjs');
// Affaires de transfert, un écran par offre : devis, offre, contrat, signature, ventes (native/engine/affaires-transferts.cjs).
domains.affairesTransferts=require('./affaires-transferts.cjs');
// File « prochain arrêt de jeu », rôles du poste et consignes individuelles en direct (native/engine/match-arrets.cjs).
domains.matchArrets=require('./match-arrets.cjs');
// Banc de finisseurs par vagues : plan avant le match, exécution au prochain arrêt, bilan (native/engine/finisseurs.cjs).
domains.finisseurs=require('./finisseurs.cjs');
// Avis du conseil sur notre jeu : chiffres de la saison, attentes du club, note du jeu au bilan (native/engine/conseil-jeu.cjs).
domains.conseilJeu=require('./conseil-jeu.cjs');
// Tests physiques avant le match et historique des blessures (native/engine/tests-physiques.cjs).
domains.testsPhysiques=require('./tests-physiques.cjs');
// Rôle choisi par le club (p.roleId) et Niveau du match au rôle (niveauMatch) : native/engine/role-joueur.cjs.
domains.roleJoueur=require('./role-joueur.cjs');
// Blessures survenues pendant la saison du club (compteur persisté, récap de fin de saison) : native/engine/blessures-saison.cjs.
domains.blessuresSaison=require('./blessures-saison.cjs');

// Mémoire des saisons du club (bilan, capitaine, marqueurs, affluence), relevée au passage de saison : native/engine/memoire-club.cjs.
domains.memoireClub=require('./memoire-club.cjs');
// Jauges plafond salarial et JIFF / EQP sur trois saisons, lecture seule (native/engine/jauges-reglement.cjs).
domains.jauges=require('./jauges-reglement.cjs');
// Relevé des records du club (lecture seule : mémoire du club + saison en cours), assemblé côté worker : native/engine/records-club-etat.cjs.
domains.recordsClubReleve=require('./records-club-etat.cjs');
// Joueurs passés au club (identité, arrivées, départs, effectif de chaque saison), relevés après les commandes et au passage de saison : native/engine/memoire-joueurs.cjs.
domains.memoireJoueurs=require('./memoire-joueurs.cjs');
// Suspensions après carton, carrières nouvelles (S.suspensionsCartons) : native/engine/suspensions.cjs.
domains.discipline=require('./suspensions.cjs');
// Fiche d'arbitre du courrier de désignation (lecture seule).
domains.arbitreFiche=require('./arbitre-fiche.cjs');
// Santé lisible : niveau de risque, raisons et dossier des blessés, lecture pure (native/engine/sante-lisible.cjs).
domains.santeLisible=require('./sante-lisible.cjs');
// Traits singuliers (manies, goûts, rituels, liens) : récit seulement, lecture pure dérivée de l'identifiant (native/engine/traits-singuliers.cjs).
domains.traitsSinguliers=require('./traits-singuliers.cjs');
// Semaine de doublon : absents et relais, arrêt, bilan de retour, crédit JIFF des 33 ; inactif sans la marque de journal
// `semaineDoublon` (native/engine/semaine-doublon.cjs).
domains.semaineDoublon=require('./semaine-doublon.cjs');
// Imprévus rares (gel, car bloqué, polémique d'arbitrage) : native/engine/imprevus-carriere.cjs (règles : imprevus.cjs).
domains.imprevus=require('./imprevus-carriere.cjs');
// Dilemmes de gestion sans bonne réponse (19/12/2026) : native/engine/dilemmes-carriere.cjs (règles : dilemmes.cjs), marque de journal `dilemmes`.
domains.dilemmes=require('./dilemmes-carriere.cjs');
// Négociation des contrats du staff (maquette B, 07/12/2026) : offres libres, contre-offres, clauses (native/engine/staff-negociation.cjs).
domains.staffNegociation=require('./staff-negociation.cjs');
// Joker médical du club du manager (native/engine/joker-medical.cjs), nouvelles carrières seulement.
domains.jokerMedical=require('./joker-medical.cjs');
// Négociation salariale « donnant-donnant » (maquette B, 10/12/2026) : prolongations, recrues, joueurs libres (native/engine/nego-donnant.cjs).
domains.negoDonnant=require('./nego-donnant.cjs');
// Responsabilités confiées au staff (Club › Staff) : tâches nouvelles, éteintes par défaut (native/engine/responsabilites.cjs).
domains.responsabilites=require('./responsabilites.cjs');
const allFiles=Object.freeze([...new Set([...files,...domains.managerPlanning.files,...domains.clubSheet.files,...domains.pressPromises.files,...domains.clubMail.files,...domains.multiplex.files,...domains.avantMatch.files,...domains.doublons.files,...domains.matchIncidents.files,...domains.weekProgram.files])]);
const allCommands=Object.freeze([...commands,...domains.managerPlanning.commands,...domains.clubSheet.commands,...domains.pressPromises.commands,...domains.clubMail.commands,...domains.multiplex.commands,...domains.avantMatch.commands,...domains.doublons.commands,...domains.matchIncidents.commands,...domains.weekProgram.commands,...domains.familiarite.commands,...domains.tonAgent.commands,...domains.affairesTransferts.commands,...domains.staffServices.commands,...domains.matchArrets.commands,...domains.finisseurs.commands,...domains.roleJoueur.commands,...domains.conversations.commands,...domains.conversationsStaff.commands,...domains.conversationsGroupe.commands,...domains.semaineDoublon.commands,...domains.imprevus.commands,...domains.dilemmes.commands,...domains.staffNegociation.commands,...domains.responsabilites.commands]);
if(new Set(allCommands).size!==allCommands.length)throw Error('Commandes natives de domaine en double.');
// Prêts de pros sortants (native/engine/prets-pros.cjs) : commandes refusées hors du marqueur de journal `vPrets`.
domains.pretsPros=require('./prets-pros.cjs');
// Prêts entrants en cours de saison (native/engine/prets-entrants.cjs) : rien sans un premier emprunt.
domains.pretsEntrants=require('./prets-entrants.cjs');
const commandesPrets=Object.freeze([...allCommands,...domains.pretsPros.commands,...domains.pretsEntrants.commands,...domains.jokerMedical.commands]);
if(new Set(commandesPrets).size!==commandesPrets.length)throw Error('Commandes natives de domaine en double.');
// Liste européenne validée par le manager (native/engine/liste-europe.cjs).
domains.listeEurope=require('./liste-europe.cjs');
// « Même chose que la semaine dernière » : feuille et entraînement de la semaine passée repris en un clic (native/engine/meme-semaine.cjs).
domains.memeSemaine=require('./meme-semaine.cjs');
// Liste de suivi des joueurs (maquette A du 14/12/2026) : épinglage, catégorie, dernier mouvement (native/engine/liste-suivi.cjs).
domains.listeSuivi=require('./liste-suivi.cjs');
// Défis de période du conseil (4 à 6 semaines, cochés seuls) ; inactif sans S.defisConseil, posé à la création par la marque
// de journal `defisConseil` (native/engine/defis-conseil.cjs).
domains.defisConseil=require('./defis-conseil.cjs');
// Consignes de match gardées d'une rencontre à l'autre, capitaine et vice-capitaine ; inactif sans S.consignesCapitaine, posé à
// la création par la marque de journal `consignesCapitaine` (native/engine/consignes-capitaine.cjs).
domains.consignesCapitaine=require('./consignes-capitaine.cjs');
// Une seule confiance du conseil (S.trust) : résultats face à l'objectif, défis et objectif gardés d'un bilan à l'autre (native/engine/jauge-conseil.cjs).
domains.jaugeConseil=require('./jauge-conseil.cjs');
// Moral du vestiaire ramené chaque lundi vers les cinq derniers matchs, pour tous les clubs (native/engine/moral-vestiaire.cjs).
domains.moralVestiaire=require('./moral-vestiaire.cjs');
// Avertissement, ultimatum et renvoi du manager, puis un autre club tout de suite ; inactif sans S.renvoi, posé à la création (native/engine/renvoi-manager.cjs).
domains.renvoiManager=require('./renvoi-manager.cjs');
// Cap du président sur trois saisons, lecture seule (native/engine/cap-president.cjs).
domains.capPresident=require('./cap-president.cjs');
// Réputation nourrie par le parcours et lettre d'un club après une belle saison ; inactif sans S.parcoursManager, posé à la création
// (native/engine/reputation-manager.cjs).
domains.reputationManager=require('./reputation-manager.cjs');
// Le passé du manager compte : appui et poids de chaque choix de la création ; inactif sans S.passeManager, posé à la création
// (native/engine/passe-manager.cjs).
domains.passeManager=require('./passe-manager.cjs');
// Diplômes du manager : formation demandée au président, cours, examen ; inactif sans S.diplomesManager, posé à la création
// (native/engine/diplomes-manager.cjs).
domains.diplomesManager=require('./diplomes-manager.cjs');
// Attributs communs du staff (19, de 1 à 20) et leurs effets ; inactif sans S.attributsStaff, posé à la création
// (native/engine/attributs-staff.cjs).
domains.attributsStaff=require('./attributs-staff.cjs');
// Attributs du manager (17, de 1 à 20) ; inactif sans S.attributsManager, posé à la création (native/engine/attributs-manager.cjs).
domains.attributsManager=require('./attributs-manager.cjs');
// Lettres d'arrivée dans un club et promesse au président ; S.arriveeClub, marque `arriveeClub` (native/engine/courrier-arrivee.cjs).
domains.arriveeClub=require('./courrier-arrivee.cjs');
// Enfants du pays (lot 2 des origines) : moral au derby, bassin visé par les recruteurs, noms et portraits des territoires ;
// inactif sans S.enfantsPays, posé à la création (native/engine/enfants-pays.cjs).
domains.enfantsPays=require('./enfants-pays.cjs');
// Programme de pré-saison du jour de reprise à la 1re journée, pour tous les clubs ; inactif sans S.preSaison (native/engine/programme-presaison.cjs).
domains.preSaison=require('./programme-presaison.cjs');
// Condition du club du manager qui remonte un peu chaque jour jusqu'à la séance de la semaine (native/engine/recuperation-semaine.cjs).
domains.recuperation=require('./recuperation-semaine.cjs');
// Postes sans personne : avertissement quand la liste change, puis la veille du match (native/engine/alerte-postes.cjs).
domains.alertePostes=require('./alerte-postes.cjs');
// Bilan court d'une séance faite : progrès de la semaine, joueurs fatigués (native/engine/bilan-seance.cjs, lecture seule).
domains.bilanSeance=require('./bilan-seance.cjs');
module.exports={files:allFiles,commands:Object.freeze([...commandesPrets,...domains.listeEurope.commands,...domains.negoDonnant.commands,...domains.renvoiManager.commands,...domains.memeSemaine.commands,...domains.listeSuivi.commands,...domains.rechercheCiblee.commands,...domains.consignesCapitaine.commands,...domains.enfantsPays.commands,...domains.diplomesManager.commands]),bootstrap};
