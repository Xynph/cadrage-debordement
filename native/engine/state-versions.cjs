'use strict';
// Versions des sections de la carrière (clés de premier niveau de S) pour la projection de l'interface.
//
// La mémoire des projections par domaine (native-systems.cjs, projectParts) compare, pour chaque domaine lourd, les
// sections de S lues lors du dernier calcul. Elle recevait jusqu'ici le texte JSON de chaque section : toute la
// carrière (~22 Mo) était donc resérialisée à chaque réponse, même pour une consigne de jeu. Elle reçoit désormais un
// jeton de version par section : le texte d'une section n'est recalculé que si la commande a pu la modifier.
//
// Sections légères (tout sauf HEAVY, quelques centaines de ko au total) : resérialisées à chaque projection et
// comparées au texte précédent (aucune déclaration nécessaire). Sections lourdes (HEAVY) : resérialisées sauf si la
// commande est déclarée ne pas les toucher (UNTOUCHED ci-dessous), ou si l'état est resté le même objet sans commande
// entre deux (lectures). Une carrière remplacée (création, import, annulation d'une commande refusée) est toujours
// entièrement relue : seuls les textes comptent, jamais l'identité des objets.
//
// Vérification (CD_VERIFIER_PROJECTION=1, option verifyProjection) : toutes les sections sont resérialisées et une
// section déclarée intacte qui a changé lève une erreur nommant la commande et la section.

// Sections lourdes de S (carrière Monde neuve : clubs ~14 Mo, aiRoster ~4 Mo, staffCareer ~1,7 Mo,
// potentialEvolution ~0,8 Mo, worldMode ~0,5 Mo, matchNotes ~0,1 Mo).
const HEAVY = Object.freeze(['clubs', 'aiRoster', 'staffCareer', 'potentialEvolution', 'worldMode', 'matchNotes']);

// Sections lourdes qu'une commande ne modifie pas (relevé sur le scénario de référence en carrière Monde, puis
// vérifié par tests/reactivite-projection.cjs en mode vérification). Absente de cette table, une commande relit tout.
const NONE = HEAVY;
const except = (...keys) => Object.freeze(HEAVY.filter(key => !keys.includes(key)));
const UNTOUCHED = Object.freeze({
  // Lectures et consultations.
  snapshot: NONE, prets_sheet: NONE, prets_entrants_sheet: NONE, base_joueurs: NONE, effectif_juillet: NONE, club_sheet: NONE, succes_carriere: NONE, match_sheet: NONE, national_xv: NONE, national_groupe: NONE, epcr_preview: NONE, competition_editor_preview: NONE,
  club_preview: NONE, start_challenges: NONE, academy_groups_preview: NONE, interclub_negotiate: NONE, save: NONE,
  // Réglages, consignes, rendez-vous, causeries : sections légères seulement.
  set_tactics: NONE, set_penalty_policy: NONE, set_consignes: NONE, appliquer_staff: NONE, set_role_direct: NONE, cri: NONE, file_arret: NONE, finisseurs_plan: NONE, finisseurs_direct: NONE, set_collective_focus: NONE, set_opponent_level: NONE,
  // Postes visés du staff par service (staff-services.cjs) : S.staffServices seulement.
  staff_services_target: NONE,
  // Liste européenne validée (liste-europe.cjs) : S.listeEurope seulement.
  epcr_validate: NONE,
  set_delegation: NONE, press_policy: NONE, club_follow: NONE, set_lineup: NONE, auto_lineup: NONE,
  set_intensite_auto: NONE,
  // Brassard et consignes de match gardées (consignes-capitaine.cjs) : S.consignesCapitaine et le direct (sections légères).
  brassard: NONE, consignes_match: NONE,
  club_meeting_ack: NONE, club_meeting_continue: NONE, pause: NONE, match_talk_decide: NONE, match_incident_choice: NONE,
  manager_recruitment_watch: NONE, regen_shortlist: NONE,
  // Liste de suivi (liste-suivi.cjs) : S.listeSuivi, S.manager.watch et S.interclubSuivis (sections légères) seulement.
  suivi_epingler: NONE, suivi_retirer: NONE,
  // Joueur d'un autre club suivi depuis le marché entre clubs (interclub-market.cjs) : S.interclubSuivis seulement.
  interclub_follow: NONE,
  // Rallonge du conseil (budget-transferts.cjs) : budgetTransferts, confiance et nouvelles (sections légères).
  transfer_budget_extension: NONE,
  // Virement entre transferts et salaires (budget-salaires.cjs) : budgetSalaires, budgetTransferts et nouvelles.
  salary_budget_shift: NONE,
  // Rallonge salaires (budget-salaires.cjs) : budgetSalaires, confiance et nouvelles.
  salary_budget_extension: NONE,
  // Séance d'un jour remplacée (calendar-planning.cjs swapSession) : planning des entraînements (section légère).
  calendar_session: NONE,
  // Calendrier à deux lignes : même planning ; « suivre l'adjoint » règle aussi les charges des joueurs du club.
  calendar_session_add: NONE, calendar_session_remove: NONE, calendar_session_move: NONE, calendar_week_copy: NONE, calendar_follow_assistant: except('clubs'),
  // Ton donné à l'agent d'une piste (ton-agent.cjs) : section légère tonAgent seulement.
  agent_ton: NONE, agent_question: NONE,
  // Négociation donnant-donnant (nego-donnant.cjs) : S.negoDonnant et S.tonAgent (sections légères) ; nego_signer relit tout.
  nego_ouvrir: NONE, nego_echange: NONE, nego_question: NONE, nego_rompre: NONE,
  // Conversations (conversations.cjs) : S.conversations et le moral (sections légères) ; satisfaction du joueur et promesse
  // de temps de jeu dans la section des clubs (joueur du club du manager seulement).
  conversation_ouvrir: except('clubs'), conversation_dire: except('clubs'),
  // Conversations avec le staff (conversations-staff.cjs) : l'ouverture n'écrit que S.conversationsStaff (section légère).
  // conversation_staff_dire (absente : tout est relu) peut appliquer le conseil suivi (réunion, plan, protocole médical).
  conversation_staff_ouvrir: NONE,
  // Réunion du groupe (conversations-groupe.cjs) : l'ouverture n'écrit que S.conversationsGroupe (section légère).
  // conversation_groupe_dire (absente : tout est relu) tient la réunion par le domaine des invitations (moral, cohésion).
  conversation_groupe_ouvrir: NONE,
  // Affaires de transfert (affaires-transferts.cjs) : S.affairesTransferts et S.tonAgent (sections légères) ; la signature relit tout.
  // affaire_contrat d'un joueur libre crée l'affaire (section légère). affaire_signer (absent : tout est relu) couvre l'achat
  // entre clubs (deux clubs, accords) et le joueur libre, signé par la logique de recruit (clubs, aiRoster, potentialEvolution).
  // Concurrence (30/11/2026) : affaire_abandonner face à un rival en lice et affaire_surencherir perdue font passer le joueur
  // chez le rival (clubs, accords IA) : absentes, tout est relu. Offre, demande acceptée et contrat ne font que poser le rival.
  affaire_devis: NONE, affaire_devis_contrat: NONE, affaire_offre: NONE, affaire_accepter_demande: NONE, affaire_contrat: NONE,
  // Décisions sur les joueurs du club : la section des clubs est relue.
  set_player_load: except('clubs'), meme_semaine: except('clubs'), appliquer_avis_kine: except('clubs'), set_development_focus: except('clubs'), training_plan: except('clubs'),
  // Poste à apprendre (familiarite-poste.cjs) : un champ du joueur du club, appliqué aux prochaines séances.
  set_position_learning: except('clubs'),
  // Rôle choisi par le club (role-joueur.cjs) : un champ du joueur du club (p.roleId).
  set_player_role: except('clubs'),
  staff_meeting: except('clubs'), relationship_conversation: except('clubs'), observe_player: except('clubs'),
  scout_mission: except('clubs'), extend_contract: except('clubs'), press_conference: except('clubs'),
  recruit: except('clubs', 'aiRoster', 'potentialEvolution'), league_detail_set: except('worldMode'),
  train: except('clubs', 'aiRoster', 'potentialEvolution'),
  // Réponse au courrier du club (club-mail.cjs, apply) : moral, confiance, presse, séance, caisse et journal (sections
  // légères), joueur du club ou jeune promu dans l'effectif du club du manager seulement (contrôlé par tests/club-mail.cjs).
  club_mail_reply: except('clubs'),
});

const POSTE = 'prendre_poste';
function untouched(command, payload) {
  // Causerie d'après-match : elle clôt la rencontre (PRESS_PROGRESSION côté worker) ; tout est relu.
  if (command === 'match_talk_continue') return payload && payload.phase === 'post' ? [] : NONE;
  // Poste accepté par un manager sans club (renvoi-manager.cjs) : pris tout de suite un lundi, il change de club ; tout est relu.
  if (command === 'club_mail_reply' && payload?.choice === POSTE) return [];
  return UNTOUCHED[command] || [];
}

// Décisions sur un joueur du club (charge, axe de progression, plan de travail, prolongation de contrat), réunion du
// staff et observation ciblée (prime ou coût débité au club) : parmi les sections lourdes, elles ne touchent que le club
// du manager dans `clubs` (S.clubs[S.club], S.club inchangé). Les autres clubs (~13,8 Mo) ne sont alors pas
// resérialisés ; le club du manager l'est, joueur par joueur et champ par champ (voir SOURCE, parties de la section des
// clubs). Vérifié en mode vérification (les autres clubs sont relus et comparés).
const OWN_CLUB = Object.freeze(new Set(['set_player_load', 'appliquer_avis_kine', 'set_development_focus', 'set_position_learning', 'set_player_role', 'training_plan', 'extend_contract', 'staff_meeting', 'observe_player', 'club_mail_reply', 'calendar_follow_assistant']));
const ownClubOnly = (command, payload) => OWN_CLUB.has(command) && !(command === 'club_mail_reply' && payload?.choice === POSTE);

// Commandes sans effet sur la note et les qualités des joueurs, même si elles touchent la section des clubs (consigne de
// charge, axe de progression : appliqués à la prochaine séance).
const PLAYERS_STABLE = Object.freeze(new Set(['set_player_load', 'appliquer_avis_kine', 'set_development_focus', 'set_position_learning', 'set_player_role', 'calendar_follow_assistant']));

// Commande sans effet sur aucune section lourde (clubs et centres compris), ou déclarée sans effet sur les qualités : la
// note et les qualités des joueurs ne bougent pas ; la complétion des attributs détaillés n'a pas à relever leurs
// qualités (player-attributes.cjs, mode `stable`). Vérifié en mode vérification (toute progression constatée lève une
// erreur).
const playersUntouched = (command, payload) => PLAYERS_STABLE.has(command) || untouched(command, payload).length === HEAVY.length;

// Code exécuté dans la VM de la carrière : `nativeStateVersions.refresh(trusted, verify, ownClub)` rend une Map
// clé → jeton (« clé#n »), à passer à nativeSystems.projectParts.
//
// Parties de sections (jetons « section~partie ») : une lecture ne dépend que de ce qu'elle lit vraiment.
//   - clubs : `clubs~others` (tous les clubs sauf celui du manager, hors santé de leurs joueurs), `clubs~sante` (leur santé), `clubs~own` (club du manager sans ses joueurs),
//     `clubs~roster` (liste des clés de chaque joueur du club, dans l'ordre), `clubs~p:<champ>` (valeurs d'un champ pour
//     les joueurs du club). Sans club du manager exploitable, la section garde un seul jeton `clubs`.
//   - manager : `manager~keys` (clés) et `manager~.<clé>` (valeur de chaque clé).
//   - national : pareil, et un niveau plus bas pour la carrière internationale (`national~.career~keys`,
//     `national~.career.<clé>`) : sa date change chaque jour dès la 2e saison, ses convocations rarement. Lue en entier, la
//     section faisait recalculer toutes les listes du marché à chaque journée.
//   - worldMode : pareil (un niveau) : le jour de la semaine (`worldMode~.day`) change à chaque journée, les rencontres et
//     les championnats presque seulement en fin de semaine.
// Le relevé des lectures (trace) passe par des mandataires sur S, S.clubs, le club du manager, ses joueurs et S.manager.
// Lire un champ absent rend aussi dépendant de la liste des clés (un champ qui apparaît périme la lecture) ; une
// énumération (clés, JSON, copie) dépend de la liste des clés et de chaque valeur lue.
const SOURCE = `const nativeStateVersions=(()=>{
 const HEAVY=new Set(${JSON.stringify(HEAVY)});
 let state=null,counter=0,current=null;const texts=new Map(),versions=new Map(),dirty=new Set(),partsOf=new Map();
 // Valeur dérivée (derive) : un calcul mémorisé dépend du RÉSULTAT d'une petite fonction de la carrière (fenêtre des transferts
 // ouverte ou non…), pas de ce qu'elle lit (la date du jour). Jeton « =nom », réévalué une fois par projection, à la demande.
 const derives=new Map(),derivesTextes=new Map();
 class Jetons extends Map{get(k){return k.charCodeAt(0)===61?jetonDerive(this,k):super.get(k);}}
 function jetonDerive(jetons,k){
  const connu=Map.prototype.get.call(jetons,k);if(connu!==undefined)return connu;
  const fn=derives.get(k);if(!fn||jetons!==current||!state)return undefined;
  // Hors de tout relevé et de toute mémoire de passe : sur la carrière elle-même.
  const pile=stack.splice(0),fines=fineDepth,avant=S;fineDepth=0;resetFast();let text;
  try{S=state;text=String(JSON.stringify(typeof recrueMemoSans==='function'?recrueMemoSans(fn):fn()));}
  finally{S=avant;stack.push(...pile);fineDepth=fines;resetFast();}
  const vu=derivesTextes.get(k);if(!vu||vu.text!==text)derivesTextes.set(k,{text,jeton:k+'#'+(++counter)});
  const jeton=derivesTextes.get(k).jeton;jetons.set(k,jeton);return jeton;
 }
 // fn : fonction pure de la carrière S seule (aucun paramètre capturé). Hors d'un relevé fin : appel direct.
 function derive(nom,fn){
  if(!fineDepth||!stack.length||!state)return fn();
  const k='='+nom;derives.set(k,fn);
  if(current.get(k)===undefined)return fn();
  note(k);const text=derivesTextes.get(k).text;return text==='undefined'?undefined:JSON.parse(text);
 }
 current=new Jetons();
 let verifying=false;const memos=new Map(),computed=Object.create(null),later=new Map();
 const plain=v=>!!v&&typeof v==='object'&&!Array.isArray(v);
 const isIndex=k=>typeof k==='string'&&/^(0|[1-9][0-9]*)$/.test(k);
 // Club du manager isolable dans la section des clubs (sinon null : jeton unique pour la section).
 function ownClub(s){
  const clubs=s.clubs,o=s.club;
  if(!Array.isArray(clubs)||!Number.isSafeInteger(o)||o<0||o>=clubs.length||!Object.hasOwn(clubs,o))return null;
  const c=clubs[o];if(!plain(c)||!Object.hasOwn(c,'players')||!Array.isArray(c.players))return null;
  for(let i=0;i<c.players.length;i++)if(!Object.hasOwn(c.players,i)||!plain(c.players[i]))return null;
  return c;
 }
 // Champs objets des joueurs du club suivis clé par clé ; SUBSPLIT : sous-objets suivis un niveau plus bas (axe de
 // progression : focus et XP changent au choix d'un axe, les bonus acquis seulement à la séance).
 const NESTED=new Set(['dev']),SUBSPLIT=new Set(['dev.specialization']);
 // Jetons d'un champ objet (chemin « dev » ou « dev.specialization ») : nature par joueur, clés, puis valeur clé par clé.
 const ABSENT={};
 function fieldParts(out,path,values){
  const obj=v=>v!==ABSENT&&plain(v);
  out.set('clubs~p:'+path+'~kind',JSON.stringify(values.map(v=>v===ABSENT?0:obj(v)?1:'v'+JSON.stringify(v))));
  out.set('clubs~p:'+path+'~keys',JSON.stringify(values.map(v=>obj(v)?Object.keys(v):0)));
  const inner=new Set();for(const v of values)if(obj(v))for(const k of Object.keys(v))inner.add(k);
  for(const k of inner){
   const sub=path+'.'+k;
   if(SUBSPLIT.has(sub)){fieldParts(out,sub,values.map(v=>obj(v)&&Object.hasOwn(v,k)?v[k]:ABSENT));continue;}
   out.set('clubs~p:'+sub,JSON.stringify(values.map(v=>obj(v)&&Object.hasOwn(v,k)?v[k]:undefined)));
  }
 }
 // Sections de la sauvegarde encore exactes pour s (S inchangé depuis nativeSaveText) ; jamais en vérification.
 function savedSections(s){
  if(verifying||typeof nativeSectionsFresh==='undefined'||!nativeSectionsFresh||typeof nativeSaveSections==='undefined')return null;
  return nativeSaveSections&&nativeSaveSections.state===s?nativeSaveSections:null;
 }
 // Autres clubs : deux numéros au lieu de leur texte. « clubs~sante » change dès qu'un de leurs textes change ; « clubs~others »
 // seulement si autre chose que la santé des joueurs (SANTE) a changé. Un jour ordinaire, seuls quelques blessés bougent ailleurs.
 const SANTE=new Set(['injury','injuryType','injuryDate','injuryCause','injuryOrigin','injuryRelapse','commotion','suspension']);
 const sansSante=c=>plain(c)&&Array.isArray(c.players)?JSON.stringify({...c,players:c.players.map(p=>{if(!plain(p))return p;const q={};for(const k of Object.keys(p))if(!SANTE.has(k))q[k]=p[k];return q;})}):JSON.stringify(c);
 let autres={liste:null,o:-1,n:0,sante:0,clubs:[]};
 function autresClubs(s,liste,o){
  const avant=autres.liste;let changes=[],reste=!avant||avant.length!==liste.length||autres.o!==o;
  if(!reste)for(let i=0;i<liste.length;i++)if(avant[i]!==liste[i])changes.push(i);
  // Beaucoup de clubs changés (séance, journée) : pas de comparaison fine, la réponse est connue.
  if(!reste&&changes.length)reste=changes.length>40||changes.some(i=>sansSante(JSON.parse(avant[i]))!==sansSante(JSON.parse(liste[i])));
  // Version de chaque club (parClub) : change avec son texte.
  if(!avant||avant.length!==liste.length)autres.clubs=liste.map(()=>++counter);else for(let i=0;i<liste.length;i++)if(avant[i]!==liste[i])autres.clubs[i]=++counter;
  if(reste)autres.n++;
  if(reste||changes.length)autres.sante++;
  autres.liste=liste;autres.o=o;
  return ['n'+autres.n,'n'+autres.sante];
 }
 function clubParts(s,c,others){
  const out=new Map(),o=s.club,players=c.players;
  if(others){
   // Textes de la sauvegarde qui vient d'être assemblée (worker.cjs, nativeSaveText) : même carrière, même texte.
   const saved=savedSections(s);let list;
   if(saved&&saved.clubs&&saved.clubs.length===s.clubs.length){list=saved.clubs.slice();saved.clubs=null;/* servi une fois : ~30 Mo rendus */}
   else list=s.clubs.map((x,i)=>i===o?'0':JSON.stringify(x)??'null');
   list[o]='0';
   const [autres,sante]=autresClubs(s,list,o);out.set('clubs~others',autres);out.set('clubs~sante',sante);
  }
  const shell={};for(const k of Object.keys(c))shell[k]=k==='players'?0:c[k];
  out.set('clubs~own',JSON.stringify([o,shell]));
  const keys=players.map(p=>Object.keys(p)),fields=new Set();for(const list of keys)for(const k of list)fields.add(k);
  out.set('clubs~roster',JSON.stringify(keys));
  for(const f of fields){
   if(!NESTED.has(f)){out.set('clubs~p:'+f,JSON.stringify(players.map(p=>Object.hasOwn(p,f)?p[f]:undefined)));continue;}
   // Champ objet découpé un niveau plus bas (dev : progression, potentiel, axe de travail…).
   fieldParts(out,f,players.map(p=>Object.hasOwn(p,f)?p[f]:ABSENT));
  }
  return out;
 }
 // Sous-objets suivis clé par clé dans une section découpée (chemin « section~.clé »).
 const INNER=new Set(['national~.career']);
 function objectParts(key,v){
  const out=new Map();
  if(!plain(v)){out.set(key+'~keys','v'+JSON.stringify(v));return out;}
  out.set(key+'~keys',JSON.stringify(Object.keys(v)));
  for(const k of Object.keys(v)){
   const path=key+'~.'+k,w=v[k];
   if(!INNER.has(path)){out.set(path,String(JSON.stringify(w)));continue;}
   // Sous-objet : nature et clés, puis valeur clé par clé (valeur non objet : tout est dans « ~keys »).
   out.set(path+'~keys',plain(w)?JSON.stringify(Object.keys(w)):'v'+JSON.stringify(w));
   if(plain(w))for(const x of Object.keys(w))out.set(path+'.'+x,String(JSON.stringify(w[x])));
  }
  return out;
 }
 const SPLIT=new Set(['manager','national','worldMode']);
 const changed=(key,command)=>Error('Section de carrière modifiée par une commande déclarée sans effet sur elle : '+key+' ('+command+').');
 function refresh(trustedList,verify,ownList){
  const trusted=new Set(trustedList||[]),own=new Set(ownList||[]),same=S===state,out=new Jetons();verifying=!!verify;
  const command=typeof nativeCommand==='string'?nativeCommand:'lecture';
  if(!S){state=null;current=out;return out;}
  const put=(key,parts,check)=>{
   const list=[];
   for(const [k,text] of parts){
    if(check&&check(k)&&text!==texts.get(k))throw changed(k,command);
    if(texts.get(k)!==text){texts.set(k,text);versions.set(k,k+'#'+(++counter));}
    out.set(k,versions.get(k));list.push(k);
   }
   partsOf.set(key,list);
  };
  for(const key of Object.keys(S)){
   const known=partsOf.get(key);
   // Section lourde touchée pendant le direct sans être relue : nouveau jeton à chaque projection (tout ce qui la lit
   // est recalculé), texte relu à la prochaine projection complète.
   if(same&&known&&dirty.has(key)&&trusted.has(key)&&!verify){for(const k of known){versions.set(k,k+'#'+(++counter)+'~');out.set(k,versions.get(k));}continue;}
   const keep=same&&!!known&&HEAVY.has(key)&&trusted.has(key)&&!dirty.has(key);
   if(keep&&!verify){for(const k of known)out.set(k,versions.get(k));continue;}
   if(key==='clubs'){
    const c=ownClub(S);
    if(c){
     // Décision sur le club du manager : les autres clubs gardent leur jeton (relus et comparés en vérification).
     const ownOnly=!keep&&same&&own.has(key)&&!dirty.has(key)&&!!known&&known.includes('clubs~others');
     if(ownOnly&&!verify)put(key,[...['clubs~others','clubs~sante'].map(k=>[k,texts.get(k)]),...clubParts(S,c,false)]);
     else put(key,clubParts(S,c,true),keep?()=>true:ownOnly?k=>k==='clubs~others'||k==='clubs~sante':null);
     dirty.delete(key);continue;
    }
   }
   if(SPLIT.has(key)){put(key,objectParts(key,S[key]),keep?()=>true:null);dirty.delete(key);continue;}
   const saved=savedSections(S),text=saved&&saved.texts.has(key)?saved.texts.get(key):JSON.stringify(S[key]);
   if(text===undefined){partsOf.delete(key);continue;}
   put(key,[[key,text]],keep?()=>true:null);dirty.delete(key);
  }
  for(const key of [...partsOf.keys()])if(!Object.hasOwn(S,key)||!partsOf.get(key).every(k=>out.has(k)))partsOf.delete(key);
  for(const key of [...texts.keys()])if(!out.has(key)){texts.delete(key);versions.delete(key);}
  state=S;current=out;return out;
 }
 // Relevé des lectures : pile de collecteurs actifs (un calcul mémorisé, éventuellement imbriqué dans un autre via part) ;
 // chaque jeton lu va dans tous les collecteurs de la pile. « fast » retient les jetons déjà notés depuis le dernier
 // changement de pile (les mandataires sont sur des chemins chauds : salaires, devis…).
 const stack=[];let fast=Object.create(null),fastField=Object.create(null),fastSection=Object.create(null),fineDepth=0;
 const FK=Object.create(null);
 const note=k=>{if(fast[k]===1)return;fast[k]=1;for(const c of stack)c.read.add(k);};
 const resetFast=()=>{fast=Object.create(null);fastField=Object.create(null);fastSection=Object.create(null);};
 const push=fine=>{const c={read:new Set(),all:false,fine};stack.push(c);if(fine)fineDepth++;resetFast();return c;};
 const pop=c=>{const i=stack.lastIndexOf(c);if(i>=0)stack.splice(i,1);if(c.fine)fineDepth--;resetFast();};
 const noteAll=()=>{for(const c of stack)c.all=true;};
 // Mandataire de real (S) pour un calcul mémorisé : lectures notées partie par partie si les versions courantes
 // décrivent real (après refresh, dans la même projection), sinon par section de premier niveau. done() referme le relevé.
 // « opts.sansSante » : calcul déclaré indépendant de la santé des joueurs des autres clubs (SANTE) ; il n'est pas refait quand
 // elle seule change. En vérification, la lire lève une erreur.
 function trace(real,opts=null){
  const fine=real===state,c=push(fine);
  const clubsKeys=fine?partsOf.get('clubs'):null;
  const own=clubsKeys&&clubsKeys.includes('clubs~others')?ownClub(real):null;
  // Tableaux ou objets figés : pas de mandataire (invariants des Proxy), section lue en entier.
  const club=own&&Object.isExtensible(real.clubs)&&Object.isExtensible(own)&&Object.isExtensible(own.players)?own:null;
  // Sections découpées clé par clé (SPLIT) que cette carrière permet de suivre ainsi.
  const splitFine=k=>SPLIT.has(k)&&fine&&!!partsOf.get(k)&&plain(real[k])&&Object.isExtensible(real[k]);
  const fineOf=new Map([...SPLIT].map(k=>[k,splitFine(k)]));
  const addAll=filter=>{for(const k of clubsKeys)if(filter(k))note(k);};
  const everything=()=>addAll(()=>true),playersAll=()=>addAll(k=>k==='clubs~roster'||k.startsWith('clubs~p:'));
  const roster=()=>{if(fast['clubs~roster']!==1)note('clubs~roster');};
  let clubsP=null,ownP=null,playersP=null;const pp=new Map();
  const nested=new Map(),NK=Object.create(null);
  // Sous-objet suivi clé par clé (chemin f : « dev », « dev.specialization ») ; un sous-objet de SUBSPLIT est mandaté à
  // son tour, sinon (valeur non objet ou figée) toutes ses parties sont lues.
  const inner=(f,v)=>{let x=nested.get(v);if(!x){const keys='clubs~p:'+f+'~keys';x=new Proxy(v,{
   get(t,k){
    if(typeof k==='string'){
     const sub=f+'.'+k;
     if(!Object.hasOwn(t,k))note(keys);
     if(SUBSPLIT.has(sub)){const w=t[k];note('clubs~p:'+sub+'~kind');if(!plain(w))return w;if(Object.isExtensible(w))return inner(sub,w);addAll(x=>x.startsWith('clubs~p:'+sub+'.')||x==='clubs~p:'+sub+'~keys');return w;}
     note(NK[sub]??=('clubs~p:'+sub));
    }
    return t[k];},
   has(t,k){note(keys);return k in t;},
   ownKeys(t){note(keys);return Reflect.ownKeys(t);},
   getOwnPropertyDescriptor(t,k){note(keys);return Reflect.getOwnPropertyDescriptor(t,k);}});nested.set(v,x);}return x;};
  const player=p=>{let x=pp.get(p);if(!x){x=new Proxy(p,{
   get(t,k){
    if(typeof k==='string'&&NESTED.has(k)){
     if(!Object.hasOwn(t,k))roster();
     // Valeur non objet (champ absent compris) : entièrement décrite par le jeton « ~kind ».
     const v=t[k];note('clubs~p:'+k+'~kind');
     if(!plain(v))return v;
     if(Object.isExtensible(v))return inner(k,v);
     addAll(x=>x.startsWith('clubs~p:'+k+'.')||x==='clubs~p:'+k+'~keys');return v;
    }
    if(typeof k==='string'&&fastField[k]!==1){
     if(fast['clubs~roster']!==1&&!Object.hasOwn(t,k)){note('clubs~roster');}
     else fastField[k]=1;
     note(FK[k]??=('clubs~p:'+k));
    }
    return t[k];
   },
   has(t,k){roster();return k in t;},
   ownKeys(t){roster();return Reflect.ownKeys(t);},
   getOwnPropertyDescriptor(t,k){roster();return Reflect.getOwnPropertyDescriptor(t,k);}});pp.set(p,x);}return x;};
  const players=()=>playersP??=new Proxy(club.players,{
   get(t,k){if(typeof k==='string'){roster();if(isIndex(k)){const v=t[k];return plain(v)&&Object.isExtensible(v)?player(v):(playersAll(),v);}}return t[k];},
   has(t,k){roster();return k in t;},
   ownKeys(t){roster();return Reflect.ownKeys(t);},
   getOwnPropertyDescriptor(t,k){roster();if(isIndex(k))playersAll();return Reflect.getOwnPropertyDescriptor(t,k);}});
  const ownClubP=()=>ownP??=new Proxy(club,{
   get(t,k){if(k==='players')return players();if(typeof k==='string')note('clubs~own');return t[k];},
   has(t,k){note('clubs~own');return k in t;},
   ownKeys(t){note('clubs~own');return Reflect.ownKeys(t);},
   getOwnPropertyDescriptor(t,k){note('clubs~own');if(k==='players')playersAll();return Reflect.getOwnPropertyDescriptor(t,k);}});
  const o=club?String(real.club):null,indifferent=opts?.sansSante===true,temoins=new Map();
  const garde=i=>({get(t,k){if(SANTE.has(k)&&(indifferent||clubEnCours!==null&&clubEnCours!==i))throw Error('Calcul déclaré indépendant de la santé des autres clubs : '+k+' lu.');return t[k];}});
  const temoin=(c,i)=>{let x=temoins.get(c);if(!x){const g=garde(i),l=plain(c)&&Array.isArray(c.players)&&Object.isExtensible(c)?c.players.map(p=>plain(p)&&Object.isExtensible(p)?new Proxy(p,g):p):null;temoins.set(c,x=l?new Proxy(c,{get:(t,k)=>k==='players'?l:t[k]}):c);}return x;};
  const clubs=()=>clubsP??=new Proxy(real.clubs,{
   get(t,k){if(k===o)return ownClubP();if(typeof k==='string'&&fast['clubs~others']!==1){note('clubs~others');if(!indifferent)note('clubs~sante');}return verifying&&(indifferent||clubEnCours!==null)&&isIndex(k)?temoin(t[k],Number(k)):t[k];},
   has(t,k){note('clubs~others');return k in t;},
   ownKeys(t){everything();return Reflect.ownKeys(t);},
   getOwnPropertyDescriptor(t,k){note('clubs~others');if(k===o)everything();return Reflect.getOwnPropertyDescriptor(t,k);}});
  const splitKeys=key=>{for(const k of partsOf.get(key)||[key+'~keys'])note(k);};
  // Mandataire d'un objet découpé : keys, jeton de ses clés ; at, préfixe de ses valeurs.
  const splitP=new Map();
  const split=(id,real,keys,at)=>{let x=splitP.get(id);if(!x){const NK=Object.create(null);x=new Proxy(real,{
   get(t,k){
    if(typeof k!=='string')return t[k];
    if(!Object.hasOwn(t,k))note(keys);
    const path=NK[k]??=(at+k);
    if(!INNER.has(path)){note(path);return t[k];}
    // Sous-objet suivi à son tour ; figé, il est lu en entier.
    const v=t[k],all=()=>{for(const p of partsOf.get(id))if(p===path+'~keys'||p.startsWith(path+'.'))note(p);};
    note(path+'~keys');if(!plain(v))return v;
    if(!Object.isExtensible(v)){all();return v;}
    return split(path,v,path+'~keys',path+'.');
   },
   has(t,k){note(keys);return k in t;},
   ownKeys(t){note(keys);return Reflect.ownKeys(t);},
   getOwnPropertyDescriptor(t,k){note(keys);return Reflect.getOwnPropertyDescriptor(t,k);}});splitP.set(id,x);}return x;};
  const section=k=>split(k,real[k],k+'~keys',k+'~.');
  const proxy=new Proxy(real,{
   get(t,k){
    // Section simple déjà notée par tous les relevés en cours : lecture directe (des millions de lectures par liste).
    if(fastSection[k]===1)return t[k];
    if(typeof k==='string'){
     if(k==='clubs'){if(club)return clubs();if(own)everything();else note(k);}
     // Section absente ou figée : tous ses jetons (« ~keys » seul si absente : la lecture périme quand elle apparaît).
     else if(fineOf.has(k)){if(fineOf.get(k))return section(k);splitKeys(k);}
     else{note(k);fastSection[k]=1;}
    }
    return Reflect.get(t,k,t);
   },
   has(t,k){if(typeof k==='string'){if(k==='clubs'&&own)note('clubs~others');else if(fineOf.has(k))note(k+'~keys');else note(k);}return Reflect.has(t,k);},
   ownKeys(t){noteAll();return Reflect.ownKeys(t);},
   getOwnPropertyDescriptor(t,k){if(typeof k==='string'){if(k==='clubs'&&own)everything();else if(fineOf.has(k))splitKeys(k);else note(k);}return Reflect.getOwnPropertyDescriptor(t,k);}
  });
  return {proxy,read:c.read,all:()=>c.all,done:()=>pop(c)};
 }
 // Liste faite club par club (« Entre clubs », native-systems.cjs projectParts). passe.partielle : depuis le dernier calcul de
 // TOUTE la liste, rien de ce qu'elle avait lu n'a changé sauf « clubs~sante » (budget, prêts, accords, dates, notre club…
 // compris, lus ou non pendant le calcul d'un club). Alors seulement, les lignes d'un club dont le texte est le même sont
 // gardées ; au moindre autre changement, tout est refait. Déclaré : les lignes d'un club ne dépendent de la santé d'aucun
 // autre. En vérification, la lire lève une erreur et chaque ligne gardée est recalculée et comparée. Hors passe : calcul direct.
 const listes=new Map();let passe=null,clubEnCours=null;
 function passeListe(nom,partielle,fn){
  const avant=passe;if(!partielle)listes.delete(nom);
  passe={lignes:listes.get(nom)||new Map(),partielle:partielle===true};listes.set(nom,passe.lignes);
  try{return fn();}catch(e){listes.delete(nom);throw e;}finally{passe=avant;}
 }
 function parClub(i,fn){
  const p=passe,version=autres.clubs[i];
  if(!p||version===undefined||!fineDepth||!stack.length)return fn();
  const hit=p.partielle?p.lignes.get(i):undefined,garde=hit!==undefined&&hit.version===version;
  if(garde&&!verifying)return hit.lignes;
  const avant=clubEnCours;clubEnCours=i;let lignes;
  try{lignes=fn();}finally{clubEnCours=avant;}
  if(garde&&JSON.stringify(lignes)!==JSON.stringify(hit.lignes))throw Error('Mémoire de projection périmée : lignes du club '+i+'.');
  p.lignes.set(i,{version,lignes});
  return lignes;
 }
 // Partie d'un calcul mémorisé (dans un relevé fin en cours) reprise tant que les jetons qu'elle a lus n'ont pas changé ;
 // ses lectures sont reportées au calcul englobant. Hors relevé fin : calcul direct. Valeur JSON seulement.
 const partMemos=new Map();
 function part(name,compute){
  if(!fineDepth||!stack.length||!stack[stack.length-1].fine&&!stack.some(c=>c.fine))return compute();
  const hit=partMemos.get(name);
  if(hit&&!hit.all&&hit.deps.every(([k,v])=>current.get(k)===v)&&!verifying){for(const [k] of hit.deps)note(k);return JSON.parse(hit.text);}
  const c=push(true);let text;
  try{text=JSON.stringify(compute());}finally{pop(c);}
  if(c.all)noteAll();
  if(hit&&verifying&&!hit.all&&hit.deps.every(([k,v])=>current.get(k)===v)&&text!==hit.text)throw Error('Mémoire de projection périmée : '+name+'.');
  partMemos.set(name,{text,all:c.all,deps:[...c.read].map(k=>[k,current.get(k)])});
  return text===undefined?undefined:JSON.parse(text);
 }
 return {
  refresh,trace,part,passeListe,parClub,derive,
  current(){return current;},
  // Nombre de calculs (hors reprise) de chaque texte mémorisé par memoText (tests).
  computed(){return {...computed};},
  // Texte JSON de compute(S) repris tant que les jetons lus lors du dernier calcul n'ont pas changé (relevé par trace).
  // Fonctions de S seulement : à n'utiliser qu'après refresh, dans la même projection. En vérification, recalcul et
  // comparaison.
  // \`stringify\` (facultatif) : mise en texte de la valeur, identique à JSON.stringify pour elle.
  // « opts » : voir trace (sansSante).
  memoText(name,compute,stringify=JSON.stringify,opts=null){
   const hit=memos.get(name);
   if(hit&&!hit.all&&hit.deps.every(([k,v])=>current.get(k)===v)){
    if(verifying){const fresh=stringify(compute(S));if(fresh!==hit.text)throw Error('Mémoire de projection périmée : '+name+'.');}
    return hit.text;
   }
   const real=S,t=trace(real,opts);computed[name]=(computed[name]||0)+1;
   let text;S=t.proxy;
   try{text=stringify(compute(t.proxy));}finally{S=real;t.done();}
   memos.set(name,{text,all:t.all(),deps:[...t.read].map(k=>[k,current.get(k)])});
   return text;
  },
  // Comme memoText, sans relevé au calcul : sur une mémoire périmée, calcul direct (sans mandataires, environ deux fois
  // plus rapide) et relevé différé, fait par warm() après la réponse si la carrière n'a pas bougé entre-temps. En
  // vérification, relevé immédiat (memoText).
  memoTextLater(name,compute,stringify=JSON.stringify){
   const hit=memos.get(name);
   if(verifying||hit&&!hit.all&&hit.deps.every(([k,v])=>current.get(k)===v))return this.memoText(name,compute,stringify);
   computed[name]=(computed[name]||0)+1;
   const text=stringify(compute(S));
   later.set(name,{compute,stringify,state:S,current,text});
   return text;
  },
  // Relevés différés (après la réponse) : seulement sur la même carrière et les mêmes versions qu'au calcul direct,
  // sinon abandonnés. Le texte relevé doit être celui du calcul direct.
  warm(){
   for(const [name,w] of later){
    later.delete(name);
    if(w.state!==S||w.current!==current||!S)continue;
    memos.delete(name);
    if(this.memoText(name,w.compute,w.stringify)!==w.text){memos.delete(name);throw Error('Mémoire de projection : relevé différé différent du calcul direct ('+name+').');}
   }
  },
  dropLater(){later.clear();},
  hasLater(){return later.size>0;},
  // Sections lourdes modifiées sans être relues (direct du match) : relues à la prochaine projection complète.
  markDirty(keys){for(const key of keys)dirty.add(key);},
  // Carrière rétablie à l'identique (commande refusée, état relu depuis son texte d'avant) : les textes connus la décrivent.
  adopt(){if(S)state=S;},
  reset(){state=null;memos.clear();later.clear();partMemos.clear();texts.clear();versions.clear();dirty.clear();partsOf.clear();derives.clear();derivesTextes.clear();autres={liste:null,o:-1,n:autres.n,sante:autres.sante,clubs:[]};listes.clear();current=new Jetons();}
 };
})();`;

module.exports = { HEAVY, UNTOUCHED, OWN_CLUB, untouched, ownClubOnly, playersUntouched, SOURCE };
