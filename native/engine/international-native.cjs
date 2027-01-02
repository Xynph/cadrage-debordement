'use strict';

const competitions = require('./international-competitions.cjs');
const callups = require('./international-callups.cjs');
const manager = require('./international-manager.cjs');
const { createInternationalCareer } = require('./international-career.cjs');
const { projectAvailability } = require('./international-availability.cjs');
const selections = require('./international-selections.cjs');
const worldRanking = require('./classement-mondial.json');

const dateAfter = date => new Date(Date.parse(date) + 86400000).toISOString().slice(0, 10);
const referenceEditions = competitions.COMPETITION_IDS.map(id => competitions.createEdition(id));
const teamIds = [...new Set(referenceEditions.flatMap(edition => edition.teams.map(team => team.id)))];
const editionsByFamily = new Map(referenceEditions.map(edition => [edition.id.replace(/-\d{4}$/, ''), edition]));
const dateFormatter = new Intl.DateTimeFormat('fr-FR', { day: 'numeric', month: 'long', year: 'numeric', timeZone: 'UTC' });
const readableDate = date => dateFormatter.format(new Date(date));
const campKey = camp => [camp.competitionId, camp.nation, camp.from].join('/');
const mailKeys = ['id','kind','title','body','date','action','nation','players','etoile'];
// Profil international : carrière, mandat, courriers ; offres annoncées, feuille de match de la sélection, réputation
// gardée en quittant son club et candidatures aux postes de sélectionneur (07/12/2026) facultatives.
// `annonce` (22/12/2026) : présent = la carrière annonce ses listes ; liste annoncée du prochain rassemblement, ou null.
const profileKeys = ['career','role','mail','offersAnnounced','sheet','feuille','reputationGardee','candidatures','annonce','directSeul'];
// `directSeul` (22/12/2026) : présent (vrai) = le sélectionneur sans club dirige aussi ses matchs en direct.
const annonceKeys = ['competitionId','nation','from','through','playerIds'];
// Réglage de feuille propre à la sélection (décision de Léo, 04/12/2026) : « Je fais moi-même » ou « Le staff complète ».
const NATION_SHEET_MODES = ['manuel','vides'];
// Feuille de match de la sélection (04/12/2026) : {fixtureId, lineup[15], reserves[8]}, place vide = null, joueur unique.
const SHEET_SIZE = 23;
const sheetId = id => id === null || (typeof id === 'string' && id.length > 0 && id.length <= 180);
function validSheet(sheet) {
  if (!sheet || typeof sheet !== 'object' || Array.isArray(sheet) || Object.keys(sheet).sort().join() !== 'fixtureId,lineup,reserves') return false;
  if (typeof sheet.fixtureId !== 'string' || !sheet.fixtureId.length || sheet.fixtureId.length > 240) return false;
  if (!Array.isArray(sheet.lineup) || sheet.lineup.length !== 15 || !Array.isArray(sheet.reserves) || sheet.reserves.length !== 8) return false;
  const ids = [...sheet.lineup, ...sheet.reserves];
  if (!ids.every(sheetId)) return false;
  const chosen = ids.filter(Boolean);
  return new Set(chosen).size === chosen.length;
}
const limit = 45;
const CONSERVATION = require('./club-mail.json').cadence.conservation;
const offerPrefix = 'national-offer/';
const frozenFields = ['salaryMin','salaryMax','contractMin','contractMax','tier','reputationRequired'];
// Chances d'une offre figée : estimation du jour (réputation actuelle face à l'exigence figée), jamais en contradiction avec la jauge.
const chanceFor = gap => gap >= 5 ? 'elevees' : gap >= -5 ? 'moyennes' : 'faibles';
const pick = offer => Object.fromEntries(frozenFields.map(field => [field,offer[field]]));
// Candidatures (décision de Léo, 07/12/2026, « logique FM ») : réponse 7 à 21 jours après l'envoi, favorable selon les
// chances affichées ce jour-là ; une réponse favorable (ou une rare offre spontanée) est une offre valable 21 jours.
const ACCORD = { elevees: 0.70, moyennes: 0.35, faibles: 0.08 };
const VALIDITE_OFFRE = 21;
const MAX_CANDIDATURES = 48;
const isoDate = value => typeof value === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(value) && new Date(value + 'T00:00:00Z').toISOString().slice(0, 10) === value;
const shiftDays = (date, days) => new Date(Date.parse(date + 'T00:00:00Z') + days * 86400000).toISOString().slice(0, 10);
const saison = date => Number(date.slice(0,4)) - (Number(date.slice(5,7)) < 7 ? 1 : 0);
const candidatureKeys = ['nation','envoi','reponse','chance','resultat'];

// Expression VM : joueurs de tous les clubs tels que les sélections les voient.
// Seule source de la règle d'attente de la réouverture (sélection en intersaison) : date de la sélection connue, saison
// du club close, avant la prochaine ouverture. Pure et sans état (`finie` et `ouverture` ne sont lues que si besoin) :
// le moteur l'appelle (attenteReouverture : saison suivante grisée, récap), et « Continuer » en reprend le texte dans
// son signal évalué dans la VM (continuer.cjs, SIGNAL_SOURCE).
const regleAttenteReouverture = (date, finie, ouverture) => date !== null && !!finie() && date < ouverture();
const ROSTER = `(()=>{const liste=typeof nativeSystems!=='undefined'?nativeSystems.domain('doublons').idSet(S):new Set();return S.clubs.flatMap(club=>club.players.map(p=>({
    id:p.id,name:p.name,pos:p.pos,fam:p.fam,age:p.age,rating:p.rating,note:roleNote(p),condition:p.condition,
    ...nativePositionAptitudes.project(p),injury:p.injury,suspension:p.suspension,nationaleQualifications:p.nationaleQualifications,clubId:club.id,
    formeMatch:typeof CDMatchNotes!=='undefined'?CDMatchNotes.effets.selection(p.id):0,
    listeElite:liste.has(p.id),...(p.nationCode?{nationCode:p.nationCode}:{})
  })));})()`;
// `peek` (facultatif) : lecture immédiate de l'état sans minuterie de garde (worker.cjs). `reglages.posteDirect` : harnais
// réservé aux tests et outils (worker.cjs, carrières créées sans `partieJoueur`) ; un poste libre se prend alors aussi sans
// offre, comme avant les candidatures. Jamais dans le jeu : aucun écran n'envoie de prise de poste sans offre.
module.exports = function nativeInternational(run, ctx, facts, enabled, peek = run, reglages = {}) {
  const posteDirect = reglages.posteDirect === true;
  // Noms inventés des joueurs de complément (noms-nationalite.cjs, installé dans la VM de la carrière). Tirés de
  // l'identifiant seul : mémorisés. Harnais sans ce module : « Renfort » comme avant.
  const nomsDuVivier = new Map();
  function nommer(nation, ids, homonymes) {
    const key = JSON.stringify([nation, ids.length, homonymes]);
    if (!nomsDuVivier.has(key)) nomsDuVivier.set(key, JSON.parse(run("JSON.stringify(typeof nativeNomsNationalite!=='undefined'?nativeNomsNationalite.renforts(" +
      JSON.stringify(nation) + ',' + JSON.stringify(ids) + ',' + JSON.stringify(homonymes) + '):null)')));
    return nomsDuVivier.get(key);
  }
  const career = createInternationalCareer(competitions, callups, facts, nommer);
  const teams = teamIds.map(id => ({ id, name: facts.nations[id]?.[0] ?? id, flagCode: facts.nations[id]?.[1] ?? null }));
  // Les Lions jouent des tests sans être une sélection que l'on peut diriger.
  const teamNames = { [competitions.LIONS]: competitions.TEAM_NAMES[competitions.LIONS], ...Object.fromEntries(teams.map(team => [team.id, team.name])) };
  const lionsTeam = { id: competitions.LIONS, name: teamNames[competitions.LIONS], flagCode: null };
  const read = (source = 'S') => JSON.parse(run(`JSON.stringify(${source}?.national??null)`));
  const supported = () => !!run('CDWorldCareer.active(S)&&S.worldMode.day!==undefined');
  // Jour des sélections : le jour de l'avant-saison quand elles la suivent (sélectionneur seul, marqueur
  // `calendrierInternational` = « avant-saison », avant-saison.cjs), sinon la date du calendrier du moteur.
  const worldDay = () => run("typeof CDPreseason!=='undefined'?CDPreseason.followDay(S):null") ?? run('CDWorldCareer.calendarToday(S)');
  const ended = () => peek("S.phase==='ended'");
  const nextOpening = () => run('CDWorldCareer.nextOpening(S)');
  // Jour où « Nouvelle saison » s'ouvre à l'intersaison (14/12/2026) : la reprise du club, la sélection continuant son été en
  // parallèle (reprise.cjs, jourOuverture) ; sans club dirigé, ou ligne de journal d'avant : l'ouverture du calendrier.
  const ouvertureSaison = () => run("typeof CDReprise!=='undefined'?CDReprise.jourOuverture(S):null") ?? nextOpening();
  // Saison du club close, sélection en attente de la prochaine ouverture : « saison suivante » grisée (project,
  // canAdvanceSeason) et récap de fin de saison inaccessible, donc non calculé (season-recap.cjs). Règle : regleAttenteReouverture.
  const attenteReouverture = (date = peek('S?.national?.career?.date??null')) => regleAttenteReouverture(date, ended, ouvertureSaison);
  const role = profile => manager.managerRole(profile?.role);
  const isNationalOnly = () => peek('S?.national?.role?.club===false');
  // Carrière tenue par une manager (identite-manager.cjs) : accord des courriers d’offre.
  const manageuse = () => peek("S?.identiteManager?.genre==='f'") === true;
  // Réglage de feuille de la sélection (S.national.feuille), indépendant de celui du club (double poste). Absent : « Je fais
  // moi-même », sauf réglage club « historique » (carrière d'avant le 03/12/2026, ou harnais de test) : le staff compose,
  // comportement d'avant.
  const sheetMode = profile => NATION_SHEET_MODES.includes(profile?.feuille) ? profile.feuille :
    (run("typeof feuilleMode==='function'?feuilleMode():'historique'") === 'historique' ? 'historique' : 'manuel');
  // Choix encore valables : joueur proposé à cette place ce jour (convoqué, apte), une seule fois ; sinon place vide.
  function validEntries(ids, choices) {
    const slots = choices ? [...choices.lineup, ...choices.reserves] : [];
    const used = new Set();
    return Array.from({ length: SHEET_SIZE }, (_, slot) => {
      const id = ids[slot] ?? null;
      if (!id || used.has(id) || !slots[slot]?.includes(id)) return null;
      used.add(id);
      return id;
    });
  }
  const storedSheet = (profile, choices) => validEntries(profile.sheet ? [...profile.sheet.lineup, ...profile.sheet.reserves] : [], choices);
  // Rassemblement en cours de la sélection dirigée, déjà arrivé pour le manager (avant-saison : jour du jeu). Un joueur dont
  // le club joue ce jour-là ne peut pas être appelé (deux matchs le même jour).
  // Avant le premier jour : la liste annoncée (`annonce`), sans cette limite.
  function contexteGroupe(profile) {
    const { nation } = role(profile);
    const jour = jourVu(profile);
    if (!nation) return null;
    if (!profile.career.callups.some(camp => camp.nation === nation && camp.from <= jour && jour <= camp.through)) {
      return listeAnnoncee(profile) ? { nation, players: roster(), excludedIds: [], annonce: profile.annonce } : null;
    }
    const enMatch = new Set(JSON.parse(run(`JSON.stringify(S.phase==='ended'?[]:(S.worldMode?.fixtures??[]).filter(f=>f.date===${JSON.stringify(jour)}).flatMap(f=>[f.homeId,f.awayId]))`)));
    const players = roster();
    return { nation, players, excludedIds: players.filter(p => enMatch.has(p.clubId)).map(p => p.id) };
  }
  const listeAnnoncee = profile => profile.annonce && jourVu(profile) === profile.career.date ? profile.annonce : null;
  // Rencontre à préparer (celle du jour, sinon la suivante) et choix par place du rassemblement actif.
  function sheetContext(profile) {
    const managed = role(profile);
    if (!managed.nation) return null;
    const overview = career.project(profile.career, { date: profile.career.date, players: roster(), managedNation: managed.nation });
    const current = overview.currentFixture?.result === null ? overview.currentFixture : null;
    const fixture = current ?? overview.nextFixture;
    return overview.choicesBySlot && fixture ? { fixture, choices: overview.choicesBySlot } : null;
  }
  // Joueurs de tous les clubs vus par les sélections. Le texte de l'expression sert aussi à la mémoire de la projection
  // (worker.cjs, nativeInternationalRoster) : même calcul, repris tant que les sections lues de la carrière n'ont pas changé.
  run(`globalThis.nativeInternationalRoster=()=>${ROSTER}`);
  const roster = () => JSON.parse(run(`JSON.stringify(${ROSTER})`));
  // Lignes de la fiche du club des convoqués ([[id, clubId]…], club-sheet.cjs) en texte : Niveau calculé des convoqués,
  // aussi clé de la mémoire de la projection (worker.cjs, memoNational : leurs qualités changent sans changer l'effectif lu).
  function lignesNiveauTexte(paires) {
    if (!Array.isArray(paires) || !paires.length) return '{}';
    ctx.nativeLignesNiveau = paires;
    try { return run("typeof nativeSystems!=='undefined'?JSON.stringify(nativeSystems.domain('clubSheet').lignesNiveau(S,nativeLignesNiveau)):'{}'"); }
    finally { delete ctx.nativeLignesNiveau; }
  }
  const clubReleaseFrom = run('typeof CDWorldCareer !== "undefined" && typeof CDWorldCareer.clubReleaseFrom === "function" ? camp => CDWorldCareer.clubReleaseFrom(S, camp) : camp => camp.from');
  // `dejaJoues` (clés fixtureId/nation) : camps dont les effets sont déjà appliqués (direct de la sélection, selection-direct.cjs).
  function write(profile, { dejaJoues = [] } = {}) {
    const lus = rencontresJouees();
    const avant = lus && [...lus, ...dejaJoues];
    ctx.nativeNationalWrite = profile;
    try { run('S.national=JSON.parse(JSON.stringify(nativeNationalWrite))'); }
    finally { delete ctx.nativeNationalWrite; }
    noterSelections(profile);
    effetsSelections(avant, profile);
  }

  // Effets des matchs de sélection (lot F2, décision de Léo du 07/12/2026) : toute rencontre internationale est simulée
  // (career.advance pour les autres nations, career.play pour la sélection dirigée, résultat sans moteur de match) ;
  // fatigue et blessures des joueurs de club alignés passent par le mécanisme commun (effets-simules.cjs) et restent au
  // club (joueurs de S.clubs). Chaque camp d'une rencontre est compté une fois : les apparitions nouvelles d'une écriture
  // (absentes de la carrière internationale d'avant). Une ligne de journal sans la marque `effetsSelections` (worker.cjs)
  // se rejoue sans ces effets, comme avant ce lot. Tirages par empreinte, jamais Math.random ni le flux de la carrière.
  const rencontresJouees = () => ctx.nativeAncienEffetsSelections === true ? null :
    JSON.parse(run("JSON.stringify((S?.national?.career?.appearances??[]).map(r=>r.fixtureId+'/'+r.nation))"));
  const empreinte = text => { let h = 0x811c9dc5; for (let i = 0; i < text.length; i++) { h ^= text.charCodeAt(i); h = Math.imul(h, 0x01000193) >>> 0; } h ^= h >>> 16; h = Math.imul(h, 0x85ebca6b) >>> 0; h ^= h >>> 13; return (h >>> 0) / 4294967296; };
  // Minutes d'un camp : les 15 premiers de `playedIds` sont les titulaires, les suivants les remplaçants entrés
  // (international-career.cjs, playFixture) ; autant de titulaires remplacés que de remplaçants entrés, comme le suivi de loin.
  function minutesSelection(row, cle) {
    const titulaires = row.playedIds.slice(0, 15), entres = row.playedIds.slice(15);
    const remplaces = new Set(titulaires.map(id => [empreinte(cle + '|remplace|' + id), id]).sort((a, b) => a[0] - b[0] || (a[1] < b[1] ? -1 : 1))
      .slice(0, entres.length).map(([, id]) => id));
    return [...titulaires.map(id => [id, remplaces.has(id) ? 55 + Math.floor(empreinte(cle + '|minutes|' + id) * 16) : 80]),
      ...entres.map(id => [id, 10 + Math.floor(empreinte(cle + '|minutes|' + id) * 16)])];
  }
  function effetsSelections(avant, profile) {
    const state = profile?.career;
    if (!avant || !state || !Array.isArray(state.appearances)) return;
    const vus = new Set(avant);
    const groupes = state.appearances.filter(row => row.completed !== false && Array.isArray(row.playedIds) && !vus.has(row.fixtureId + '/' + row.nation))
      .map(row => { const cle = 'selection|' + state.seed + '|' + row.fixtureId + '|' + row.nation; return { cle, fixtureId: row.fixtureId, nation: row.nation, date: row.date, joueurs: minutesSelection(row, cle) }; });
    if (!groupes.length) return;
    ctx.nativeEffetsSelection = groupes;
    // Un appel par camp (incidents comptés par équipe, comme au moteur complet) ; renforts du vivier : figurants.
    // Crochet de mesure en lecture seule (tests/selections-effets-simules.cjs) : état d'avant et joueurs du camp.
    try {
      run(`(()=>{if(typeof CDEffetsSimules==='undefined')return;const parId=new Map();for(const c of S.clubs)for(const p of c.players)parId.set(p.id,p);
        for(const g of nativeEffetsSelection){const joueurs=[],figurants=[];for(const [id,minutes] of g.joueurs){const p=parId.get(id);if(p)joueurs.push({p,minutes});else figurants.push(minutes);}
         const avant=typeof __mesureSelection==='function'?joueurs.map(({p})=>[p.condition,Number(p.injury)||0]):null;
         const blesses=CDEffetsSimules.appliquer(S,{cle:g.cle,joueurs,figurants});
         // Blessure « en sélection » notée après les tirages (semaine-doublon.cjs, marque de journal seulement).
         if(typeof nativeSemaineDoublon!=='undefined'&&nativeSemaineDoublon===true)nativeSystems.domain('semaineDoublon').noterBlessures(S,g,blesses);
         if(avant)__mesureSelection(g,joueurs,avant);}
        if(typeof CDDiscipline!=='undefined')CDDiscipline.selections(S,nativeEffetsSelection);})()`);
    } finally { delete ctx.nativeEffetsSelection; }
  }

  // Notes des matchs internationaux joués (match-notes.cjs, même calcul que les clubs) : les deux
  // feuilles d'une rencontre et son score, transmis au moteur qui ignore les rencontres déjà notées.
  // Lecture seule de la carrière internationale : aucun tirage, aucun résultat changé.
  function noterSelections(profile) {
    const state = profile?.career;
    if (!state || !Array.isArray(state.appearances) || !run("typeof CDMatchNotes!=='undefined'&&!!S")) return;
    const results = {};
    for (const year of Object.values(state.results || {})) if (year && typeof year === 'object') Object.assign(results, year);
    // Seules les rencontres depuis la dernière notée sont transmises (le moteur ignore les doublons).
    const depuis = JSON.parse(run("JSON.stringify(Object.values(S.matchNotes?.selection?.vus||{}).sort().at(-1)||'')"));
    const parFixture = new Map();
    for (const row of state.appearances) (parFixture.get(row.fixtureId) || parFixture.set(row.fixtureId, []).get(row.fixtureId)).push(row);
    const matchs = [];
    for (const [fixtureId, rows] of parFixture) {
      const result = results[fixtureId];
      if (rows.length !== 2 || !result || rows[0].date < depuis) continue;
      // Côté vainqueur : le score le plus haut (égalité : ordre indifférent).
      const haut = result.home >= result.away ? ['home', 'away'] : ['away', 'home'];
      const gagnant = result.winnerId ?? null;
      const ordre = gagnant && rows[1].nation === gagnant ? [rows[1], rows[0]] : rows;
      const cote = k => (gagnant ? haut[k] : (k === 0 ? 'home' : 'away'));
      const edition = /^(.*?-\d{4})(?:-|$)/.exec(fixtureId)?.[1] || fixtureId;
      const nomCompetition = competitionName(edition);
      matchs.push({ cle: fixtureId, date: rows[0].date, competition: nomCompetition === 'la fenêtre internationale' ? 'Test-match' : nomCompetition,
        equipes: ordre.map((row, k) => ({ nation: row.nation, nom: teamNames[row.nation] || row.nation, ids: row.playedIds,
          points: result[cote(k)], essais: result[cote(k) + 'Tries'] })) });
    }
    if (!matchs.length) return;
    ctx.nativeNotesSelection = matchs;
    try { run('CDMatchNotes.enregistrerSelection(nativeNotesSelection)'); }
    finally { delete ctx.nativeNotesSelection; }
  }

  // Deux semaines de courrier (marque `courrierDeuxSemaines`, club-mail.cjs ranger) : un courrier de sélection plus ancien part, sauf
  // une étoile du manager ou une offre de poste annoncée qui n'est pas encore acceptée (elle attend, et offerAccepted la relit).
  function deuxSemaines(profile, mails, date) {
    if (ctx.nativeAncienCourrierDeuxSemaines !== false) return mails;
    const limite = shiftDays(jourVu({career:{date}}), -CONSERVATION);
    if (!mails.some(mail => mail.date < limite)) return mails;
    const offres = new Set((profile.offersAnnounced ?? []).filter(offer => !offer.accepted).map(offer => offerPrefix + (offer.key ?? offer)));
    return mails.filter(mail => mail.date >= limite || mail.etoile === true || offres.has(mail.id));
  }

  function append(profile, messages) {
    const combined = new Map(profile.mail.map(mail => [mail.id, mail]));
    for (const mail of messages) combined.set(mail.id, mail);
    // Une lettre marquée d'une étoile reste : la place manque d'abord aux plus anciennes des autres.
    const mails = [...combined.values()], trop = mails.length - limit;
    if (trop <= 0 || !mails.some(mail => mail.etoile === true)) return mails.slice(-limit);
    const sorties = new Set(mails.filter(mail => mail.etoile !== true).slice(0, trop));
    return mails.filter(mail => !sorties.has(mail)).slice(-limit);
  }

  function competitionName(id) {
    if (competitions.isExtraEdition(id)) return competitions.familyName(id);
    const family = editionsByFamily.get(id.replace(/-\d{4}$/, ''));
    if (!family) return 'la fenêtre internationale';
    const year = /-(\d{4})$/.exec(id)?.[1];
    return year ? family.name.replace(/\d{4}$/, year) : family.name;
  }

  // Joueurs dont le courrier « Retour de tournée » du jour annonce déjà le retour (reprise.cjs) : un seul courrier.
  function dejaAnnonces(date) {
    return new Set(JSON.parse(run(`JSON.stringify(globalThis.nativeAnciennesGenes!==true&&typeof CDReprise!=='undefined'&&CDReprise.retoursAnnonces?CDReprise.retoursAnnonces(S,${JSON.stringify(date)}):[])`)));
  }

  function dutyMail(before, after, source, clubPlayerIds, annonces = new Set()) {
    const camps = new Map(after.callups.map(camp => [campKey(camp), camp]));
    const club = new Set(clubPlayerIds);
    const messages = source.map(({ forfaits = [], ...mail }) => {
      if (!['international_callup','international_release'].includes(mail.kind)) return mail;
      const camp = camps.get(mail.id.slice(mail.id.indexOf('/')+1));
      if (!camp) return mail;
      const clubRelease = mail.kind === 'international_release';
      const count = clubRelease ? camp.playerIds.filter(id => club.has(id)).length : camp.playerIds.length;
      const start = clubRelease
        ? `${count} ${count === 1 ? 'joueur de ton club rejoint' : 'joueurs de ton club rejoignent'} la sélection de ${teamNames[camp.nation]}`
        : `${count} joueurs sont convoqués avec la sélection de ${teamNames[camp.nation]}`;
      const through = camp.competitionId.startsWith('rugby-world-cup-')
        ? ' La date de retour dépend du parcours dans la compétition.'
        : ` La mise à disposition court jusqu’au ${readableDate(camp.through)} inclus.`;
      const from = clubRelease ? clubReleaseFrom(camp) : camp.from;
      // Joueurs de la liste annoncée forfaits au premier jour, et leurs remplaçants.
      const remplaces = forfaits.length ? ' Forfait' + (forfaits.length > 1 ? 's' : '') + ' : ' +
        forfaits.map(([sorti, entre]) => sorti ? `${sorti}, remplacé par ${entre}` : `un joueur, remplacé par ${entre}`).join(' ; ') + '.' : '';
      const body = `${start} pour ${competitionName(camp.competitionId)} à partir du ${readableDate(from)}.${through}${remplaces}`;
      return {...mail,body:body.length > 1000 ? body.slice(0,999) + '…' : body};
    });
    if (!club.size) return messages;

    const returning = new Set();
    for (const prior of before.callups) {
      const key = campKey(prior);
      const camp = camps.get(key);
      if (!camp || prior.from > before.date || before.date > prior.through || camp.through >= after.date) continue;
      const players = camp.playerIds.filter(id => club.has(id) && !returning.has(id) &&
        !callups.clubReleaseOn(after.callups, id, after.date));
      for (const id of players) returning.add(id);
      for (let i = players.length - 1; i >= 0; i--) if (annonces.has(players[i])) players.splice(i, 1);
      if (!players.length) continue;
      const count = players.length;
      messages.push({
        id:'club-return/'+key,kind:'international_return',title:'Retour de sélection',
        body:`${count} ${count === 1 ? 'joueur revient' : 'joueurs reviennent'} du rassemblement de ${teamNames[camp.nation]} pour ${competitionName(camp.competitionId)}. La mise à disposition prend fin le ${readableDate(after.date)}.`,
        date:after.date,action:'international',nation:camp.nation,players,
      });
    }
    return messages;
  }

  // Un seul courrier par vague (décision de Léo, 16/11/2026) : toutes les convocations de joueurs du club du même
  // jour, toutes sélections confondues, puis tous les retours du même jour. Titre court, une ligne par sélection
  // (pays, compétition, joueurs, dates), identifiants des joueurs pour les liens vers leurs fiches.
  function groupWaves(messages, state, players, clubPlayerIds) {
    const club = new Set(clubPlayerIds);
    const camps = new Map(state.callups.map(camp => [campKey(camp), camp]));
    const out = [], waves = new Map();
    for (const mail of messages) {
      const kind = mail.kind === 'international_release' ? 'release' : mail.kind === 'international_return' && mail.id.startsWith('club-return/') ? 'return' : null;
      const camp = kind ? camps.get(mail.id.slice(mail.id.indexOf('/') + 1)) : null;
      if (!camp) { out.push(mail); continue; }
      const key = kind + '/' + mail.date;
      if (!waves.has(key)) { const wave = { kind, date: mail.date, rows: [] }; waves.set(key, wave); out.push(wave); }
      waves.get(key).rows.push({ camp, ids: kind === 'release' ? camp.playerIds.filter(id => club.has(id)) : mail.players || [] });
    }
    const names = waves.size ? new Map((typeof players === 'function' ? players() : players).map(p => [p.id, p.name])) : null;
    return out.map(item => item.rows ? waveMail(item, names) : item).filter(Boolean);
  }
  function waveMail(wave, names) {
    const release = wave.kind === 'release', rows = wave.rows.filter(row => row.ids.length);
    if (!rows.length) return null;
    const ids = [...new Set(rows.flatMap(row => row.ids))], n = ids.length, s = n > 1 ? 's' : '';
    const lines = rows.map(({ camp, ids }) => {
      const who = ids.map(id => names.get(id) || id).join(', ');
      const dates = !release ? `mise à disposition terminée le ${readableDate(wave.date)}`
        : camp.competitionId.startsWith('rugby-world-cup-') ? `départ le ${readableDate(clubReleaseFrom(camp))}, retour selon le parcours`
        : `du ${readableDate(clubReleaseFrom(camp))} au ${readableDate(camp.through)} inclus`;
      return `${teamNames[camp.nation]} (${competitionName(camp.competitionId)}) : ${who} ; ${dates}.`;
    });
    let body = lines.join('\n');
    if (body.length > 1000) body = body.slice(0, 999) + '…';
    const nations = [...new Set(rows.map(row => row.camp.nation))];
    return { id: (release ? 'club-release-wave/' : 'club-return-wave/') + wave.date, kind: release ? 'international_release' : 'international_return',
      title: release ? `Convocations internationales : ${n} joueur${s}` : `Retour des internationaux : ${n} joueur${s}`,
      body, date: wave.date, action: 'international', ...(nations.length === 1 ? { nation: nations[0] } : {}), players: ids.slice(0, 80) };
  }

  // Même fenêtre internationale : les sélections ne convoquent pas toutes le même jour (Six Nations : 30 et
  // 31 janvier). Une vague arrivée dans les 7 jours suivant le courrier précédent du même type le complète (même
  // identifiant : un seul élément en Réception et pour « Continuer »).
  function mergeWaves(profile, messages) {
    const WAVE_DAYS = 7 * 86400000;
    return messages.map(mail => {
      const kind = /^club-(release|return)-wave\//.exec(mail.id)?.[1];
      if (!kind) return mail;
      const prior = [...profile.mail].reverse().find(m => m.id.startsWith('club-' + kind + '-wave/') && m.date <= mail.date &&
        Date.parse(mail.date) - Date.parse(m.date) <= WAVE_DAYS);
      if (!prior || prior.id === mail.id) return mail;
      const players = [...new Set([...(prior.players || []), ...mail.players])].slice(0, 80), n = players.length;
      let body = [...new Set([...prior.body.split('\n'), ...mail.body.split('\n')])].join('\n');
      if (body.length > 1000) body = body.slice(0, 999) + '…';
      const { nation, ...rest } = prior;
      return { ...rest, title: (kind === 'release' ? 'Convocations internationales : ' : 'Retour des internationaux : ') + n + ' joueur' + (n > 1 ? 's' : ''),
        body, players, ...(nation && nation === mail.nation ? { nation } : {}) };
    });
  }

  function matchMail(state, players, nation, profile) {
    if (!nation) return [];
    const fixture = career.currentFixture ? career.currentFixture(state,nation) : career.project(state, {players:typeof players === 'function' ? players() : players,managedNation:nation}).currentFixture;
    if (!fixture || fixture.result) return [];
    return [{
      id:'match-day/'+fixture.id,kind:'international_match',title:'Jour de match avec ta sélection',
      body:teamNames[fixture.homeId]+' – '+teamNames[fixture.awayId]+'. '+(sheetMode(profile)==='manuel'?'Compose ta feuille de match.':'Ta feuille de match est prête à vérifier.'),
      date:state.date,action:'international',nation,
    }];
  }

  // Une seule source de vérité : la fenêtre de mise à disposition stockée dans `career.callups`. Quand elle est
  // rallongée ou raccourcie après coup (calendrier précisé par les matchs joués), les courriers déjà reçus qui
  // citent sa date de fin sont réécrits pour rester d'accord avec l'écran Sélections.
  function syncMailDates(profile, after) {
    const now = new Map(after.callups.map(camp => [campKey(camp), camp]));
    const changed = profile.career.callups.map(prior => ({ prior, camp: now.get(campKey(prior)) }))
      .filter(({ prior, camp }) => camp && camp.through !== prior.through && !camp.competitionId.startsWith('rugby-world-cup-'));
    if (!changed.length) return profile.mail;
    return profile.mail.map(mail => {
      let body = mail.body;
      for (const { prior, camp } of changed) {
        const oldDate = readableDate(prior.through), newDate = readableDate(camp.through);
        if (mail.id.endsWith('/' + campKey(prior)) && /^(camp|club-release)\//.test(mail.id)) {
          body = body.replace(`jusqu’au ${oldDate} inclus`, `jusqu’au ${newDate} inclus`);
        }
        if (/^club-release-wave\//.test(mail.id)) {
          const head = `${teamNames[camp.nation]} (${competitionName(camp.competitionId)}) : `;
          const oldRange = `du ${readableDate(clubReleaseFrom(prior))} au ${oldDate} inclus`;
          const legacyRange = `du ${readableDate(prior.from)} au ${oldDate} inclus`;
          const newRange = `du ${readableDate(clubReleaseFrom(camp))} au ${newDate} inclus`;
          body = body.split('\n').map(line => line.startsWith(head)
            ? line.replace(oldRange, newRange).replace(legacyRange, newRange) : line).join('\n');
        }
      }
      return body === mail.body ? mail : { ...mail, body };
    });
  }

  function advanceProfile(profile, to, notifyActive = false) {
    // Tous les joueurs du monde : lus au plus une fois, et seulement si le jour en a besoin (rien ne change dans la
    // carrière pendant ce calcul ; le profil avancé est écrit ensuite par l'appelant).
    let lus = null;
    const players = () => lus ??= roster();
    const managed = role(profile);
    const clubPlayerIds = managed.club ? JSON.parse(run('JSON.stringify(S.clubs.filter(c=>c.id===S.club).flatMap(c=>c.players.map(p=>p.id)))')) : [];
    const moved = career.advance(profile.career, {from:profile.career.date,to,players,managedNation:managed.nation,
      clubPlayerIds,notifyActive,annonce:profile.annonce});
    const messages = mergeWaves(profile,groupWaves(dutyMail(profile.career,moved.state,moved.mail,clubPlayerIds,dejaAnnonces(moved.state.date)),moved.state,players,clubPlayerIds));
    messages.push(...matchMail(moved.state,players,managed.nation,profile));
    const annonce = moved.annonce;
    if (annonce && (!profile.annonce || campKey(profile.annonce) !== campKey(annonce))) messages.push({
      id:'annonce/'+campKey(annonce),kind:'international_callup',title:`Ta liste : ${competitionName(annonce.competitionId)}`,
      body:`${annonce.playerIds.length} joueurs proposés par le staff. Rassemblement le ${readableDate(annonce.from)}.`,
      date:moved.state.date,action:'international',nation:annonce.nation});
    return suiteOffres({...profile,...(annonce === undefined ? {} : {annonce}),career:moved.state,mail:append({...profile,mail:deuxSemaines(profile,syncMailDates(profile,moved.state),moved.state.date)},messages)});
  }

  function validAnnonce({ annonce, career: state, role: mandat }) {
    return typeof annonce === 'object' && Object.keys(annonce).length === annonceKeys.length && annonceKeys.every(key => key in annonce) &&
      typeof annonce.competitionId === 'string' && annonce.nation === mandat?.nation && isoDate(annonce.from) && isoDate(annonce.through) &&
      state.date < annonce.from && annonce.from <= annonce.through && Array.isArray(annonce.playerIds) && [30,33].includes(annonce.playerIds.length) &&
      annonce.playerIds.every(id => id && sheetId(id)) && new Set(annonce.playerIds).size === annonce.playerIds.length;
  }

  // `libre` : le mandat sans club est jugé sur la carrière qui porte le profil ; à l'import, celle qu'on lit, pas celle
  // qui est ouverte (sinon la sauvegarde d'après un renvoi est refusée depuis l'écran titre).
  function validate(profile, libre = mandatLibre()) {
    if (profile === null) return;
    if (!profile || Object.keys(profile).some(key => !profileKeys.includes(key)) || !profile.career || !Array.isArray(profile.mail) ||
      (profile.sheet !== undefined && !validSheet(profile.sheet)) ||
      (profile.feuille !== undefined && !NATION_SHEET_MODES.includes(profile.feuille)) ||
      (profile.reputationGardee !== undefined && !(Number.isInteger(profile.reputationGardee) && profile.reputationGardee >= 0 && profile.reputationGardee <= 100)) ||
      (profile.offersAnnounced !== undefined && !(Array.isArray(profile.offersAnnounced) && profile.offersAnnounced.length <= 40 && profile.offersAnnounced.every(offer => typeof offer === 'string' ? offer.length <= 20 :
        offer && typeof offer.key === 'string' && offer.key.length <= 20 && typeof offer.nation === 'string' &&
        (offer.accepted === undefined || offer.accepted === true) && (offer.expire === undefined || isoDate(offer.expire)) &&
        (offer.spontanee === undefined || offer.spontanee === true) && frozenFields.every(field => field in offer)))) ||
      (profile.directSeul !== undefined && profile.directSeul !== true) ||
      (profile.annonce !== undefined && profile.annonce !== null && !validAnnonce(profile)) ||
      (profile.candidatures !== undefined && !(Array.isArray(profile.candidatures) && profile.candidatures.length <= MAX_CANDIDATURES &&
        profile.candidatures.every(item => item && typeof item === 'object' && Object.keys(item).every(key => candidatureKeys.includes(key)) &&
          teamIds.includes(item.nation) && isoDate(item.envoi) && isoDate(item.reponse) && item.envoi < item.reponse && item.chance in ACCORD &&
          (item.resultat === undefined || ['acceptee','refusee'].includes(item.resultat))))) || profile.mail.length > limit ||
      !manager.validateManagerRole(profile.role, { supportedNations: teamIds, date: profile.career.date, libre }) ||
      profile.mail.some(mail => !mail || typeof mail.id !== 'string' || !mail.id.length || mail.id.length > 240 ||
        Object.keys(mail).some(key => !mailKeys.includes(key)) ||
        (mail.etoile !== undefined && mail.etoile !== true) || ['kind','title','body','date'].some(key => typeof mail[key] !== 'string' || !mail[key].length || mail[key].length > 1000) ||
        !['international','national_job'].includes(mail.action) || (mail.nation && !teamIds.includes(mail.nation) &&
          !(mail.nation === competitions.LIONS && mail.action === 'international' && ['international_release','international_return'].includes(mail.kind))) ||
        (mail.players !== undefined && !(Array.isArray(mail.players) && mail.players.length <= 80 && mail.players.every(id => typeof id === 'string' && id.length && id.length <= 180)))) ||
      new Set(profile.mail.map(mail => mail.id)).size !== profile.mail.length) throw Error('Profil international invalide.');
    career.validate(profile.career);
  }

  // `annonceListe` (worker.cjs, marque de journal du même nom) : carrière créée avec l'annonce des listes.
  // `directSelectionSeul` (idem) : le sélectionneur sans club dirige ses matchs en direct.
  function initialize(seed, request = null, { annonceListe = false, directSelectionSeul = false } = {}) {
    const previous = read();
    if (previous) {
      validate(previous);
      if (!supported() || (!ended() && previous.career.date !== worldDay()) ||
        (ended() && (previous.career.date < worldDay() || previous.career.date > nextOpening()))) {
        throw Error('Le calendrier du mandat international ne correspond pas à la carrière.');
      }
      const upgraded = career.upgrade?.(previous.career) ?? previous.career;
      if (upgraded !== previous.career) {
        const profile = advanceProfile({...previous,career:upgraded},upgraded.date,true);
        validate(profile);
        write(profile);
      }
      const current = read();
      const repaired = career.repairCallups(current.career, roster());
      if (repaired !== current.career) {
        const profile = {...current,career:repaired};
        validate(profile);
        write(profile);
      }
      return;
    }
    if (!enabled || !supported()) {
      if (request?.nationalRole && request.nationalRole !== 'club') throw Error('Le mandat international est disponible dans les carrières Monde.');
      return;
    }
    const date = worldDay();
    const assigned = manager.createManagerRole({mode:request?.nationalRole, nation:request?.nation, date}, teamIds);
    const newProfile = {career:career.initial(date, seed), role:assigned, mail:[], ...(annonceListe ? {annonce:null} : {}), ...(directSelectionSeul ? {directSeul:true} : {})};
    const nation = assigned.nation;
    newProfile.mail.push(nation ? {
      id:'national-welcome',kind:'international_job',title:'Ta nomination internationale',
      body:'Tu prends en charge la sélection de ' + teamNames[nation] + '.',date,action:'international',nation,
    } : {
      id:'national-jobs',kind:'international_job',title:'Les postes de sélectionneur',
      body:'Consulte les sélections ouvertes aux candidatures. Tu peux garder ton club ou te consacrer à une sélection.',date,action:'national_job',
    });
    // Aucune offre au départ (07/12/2026) : on postule ; les offres spontanées ne viennent jamais les 3 premiers mois.
    write(advanceProfile(newProfile,date,true));
  }

  function advance(from) {
    const profile = read();
    if (!profile) return false;
    const offSeason = ended();
    const date = profile.career.date;
    if (from !== date) throw Error('La date de carrière a changé.');
    if (offSeason && date >= ouvertureSaison()) throw Error('Commence la saison suivante.');
    const next = advanceProfile(profile,dateAfter(date));
    if (offSeason) run("if(typeof CDReprise!=='undefined')CDReprise.retainNextDefault(S,true)");
    write(next);
    return offSeason;
  }

  // Avant-saison d'un sélectionneur seul : les sélections rejoignent `goal` jour par jour, sur une copie du profil, écrite une
  // seule fois à l'arrivée ; la carrière ne bouge pas si un match de la sélection dirigée tombe avant (« Joue ton match
  // international avant de changer de jour. »). `toward` : s'arrête plutôt au jour de ce match et rend la date atteinte.
  function advanceTo(goal, toward = false) {
    let profile = read();
    if (!profile) throw Error('Les sélections sont indisponibles dans cette carrière.');
    if (goal < profile.career.date) throw Error('La date de carrière a changé.');
    if (goal === profile.career.date) return goal;
    let moved = profile;
    while (moved.career.date < goal) {
      try { moved = advanceProfile(moved, dateAfter(moved.career.date)); }
      catch (error) {
        if (!toward || error.code !== 'INTERNATIONAL_MATCH_PENDING') throw error;
        break;
      }
    }
    if (moved !== profile) { validate(moved); write(moved); }
    return moved.career.date;
  }
  const advanceToward = goal => advanceTo(goal, true);

  function checkSeason() {
    const profile = read();
    if (profile && ended() && profile.career.date < ouvertureSaison()) throw Error('Termine les journées de l’intersaison avant de changer de saison.');
  }

  function command(command, payload) {
    const profile = read();
    if (!profile) throw Error('Les sélections sont indisponibles dans cette carrière.');
    const date = profile.career.date;
    const before = role(profile);
    if (run('!!S.live&&!S.worldMode?.resultConfirmed')) throw Error('Termine et valide le match du club avant cette décision.');
    if (command === 'national_set_feuille_mode') {
      if (!NATION_SHEET_MODES.includes(payload.mode)) throw Error('Réglage de feuille invalide.');
      if (!role(profile).nation) throw Error('Aucune sélection dirigée.');
      write({...profile,feuille:payload.mode});
      return;
    }
    if (command === 'national_set_sheet') {
      // Date facultative (avant-saison : la date de l'écran n'est pas celle du calendrier international).
      if (payload.fromDate !== undefined && payload.fromDate !== date) throw Error('La rencontre internationale a changé.');
      const { lineup, reserves } = payload;
      if (!Array.isArray(lineup) || lineup.length !== 15 || !Array.isArray(reserves) || reserves.length !== 8 ||
        ![...lineup, ...reserves].every(sheetId)) throw Error('Feuille de sélection invalide.');
      const context = sheetContext(profile);
      if (!context) throw Error('Aucune feuille de sélection à préparer.');
      const ids = [...lineup, ...reserves], chosen = ids.filter(Boolean);
      if (new Set(chosen).size !== chosen.length) throw Error('Un joueur figure deux fois sur la feuille.');
      if (validEntries(ids, context.choices).filter(Boolean).length !== chosen.length) throw Error('Joueur indisponible à cette place.');
      write({...profile,sheet:{fixtureId:context.fixture.id,lineup:[...lineup],reserves:[...reserves]}});
      return;
    }
    if (command === 'national_set_groupe') {
      // Groupe du sélectionneur (22/12/2026) : un convoqué contre un joueur appelable. Marque de journal `groupeSelection`.
      if (ctx.nativeAncienGroupeSelection === true) throw Error('Groupe de sélection indisponible.');
      const { sortant, entrant } = payload;
      if (Object.keys(payload).some(key => !['sortant','entrant'].includes(key)) || !sortant || !entrant || !sheetId(sortant) || !sheetId(entrant)) {
        throw Error('Changement de groupe invalide.');
      }
      if (!before.nation) throw Error('Aucune sélection dirigée.');
      const contexte = contexteGroupe(profile);
      if (!contexte) throw Error('Aucun rassemblement en cours.');
      const echange = career.swapCallup(profile.career,{...contexte,outId:sortant,inId:entrant});
      if (contexte.annonce) { write({...profile,annonce:echange.annonce}); return; }
      write({...profile,career:echange.state});
      // Un joueur de mon club appelé ou libéré : absents de l'été relus, et il quitte la feuille du club s'il part.
      run("if(typeof CDReprise!=='undefined')CDReprise.oublierTournee()");
      if (before.club) run("if(typeof viderIndisponiblesFeuille==='function')viderIndisponiblesFeuille()");
      return;
    }
    if (command === 'national_play_match') {
      if (payload.fromDate !== date || typeof payload.fixtureId !== 'string') throw Error('La rencontre internationale a changé.');
      let { lineup, reserves } = payload;
      const mode = sheetMode(profile), fromSheet = lineup === undefined && reserves === undefined;
      // Feuille enregistrée (choix encore valables) ; « Je fais moi-même » : jouée seulement complète, le staff n'y écrit rien.
      if (mode === 'manuel' || (fromSheet && profile.sheet)) {
        const choices = sheetContext(profile)?.choices;
        const ids = fromSheet ? storedSheet(profile, choices) : validEntries([...(lineup ?? []), ...(reserves ?? [])], choices);
        const count = ids.filter(Boolean).length;
        if (mode === 'manuel' && count < SHEET_SIZE) throw Error('Feuille ' + count + '/' + SHEET_SIZE + ' : complète la feuille de match.');
        if (fromSheet) { lineup = ids.slice(0, 15); reserves = ids.slice(15); }
      }
      const played = career.play(profile.career,{date,fixtureId:payload.fixtureId,managedNation:before.nation,
        players:roster(),lineup,reserves});
      write(suivreResultats({...profile,career:played.state,mail:append({...profile,mail:syncMailDates(profile,played.state)},played.mail)},profile.career));
      return;
    }
    if (command === 'national_apply') {
      // Postuler (07/12/2026) : un clic sur un poste libre (vacant ou intérim) sans candidature ni offre cette saison ;
      // réponse par courrier 7 à 21 jours plus tard (délai tiré par empreinte).
      if (ancienOffres()) throw Error('Candidature indisponible.');
      const nation = payload.nation;
      const job = typeof nation === 'string' ? board(profile,reputation(profile)).find(item => item.nation === nation) : undefined;
      if (!job || !['vacant','interim'].includes(job.status) || job.candidature) throw Error('Candidature impossible pour ce poste.');
      const envoi = jourVu(profile);
      const reponse = shiftDays(envoi, 7 + Math.floor(empreinte(cleCandidature(profile,nation,envoi) + '|delai') * 15));
      const candidatures = [...(profile.candidatures ?? []), {nation,envoi,reponse,chance:job.chance}];
      if (candidatures.length > MAX_CANDIDATURES) throw Error('Trop de candidatures en cours.');
      write({...profile,candidatures});
      return;
    }
    if (payload.confirmed !== true) throw Error('Confirme le changement de mandat.');
    const leaving = command === 'national_leave_job';
    const mode = leaving ? 'club' : payload.role;
    if (!leaving && !['dual','nation'].includes(mode)) throw Error('Mandat de sélectionneur invalide.');
    const nation = leaving ? null : payload.nation;
    const job = nation ? board(profile,reputation(profile)).find(job => job.nation === nation) : undefined;
    const offerId = job?.status === 'offre' ? activeOfferId(profile,nation) : undefined;
    // Une décision issue d'une offre affichée reste liée à cette offre, même si le tableau a changé.
    if (!leaving && payload.offerId !== undefined && payload.offerId !== offerId) return;
    if (!leaving && mode === before.mode && nation === before.nation) return;
    // Postes de sélectionneur (30/11/2026) : un poste occupé (« en_place ») ne peut pas être pris.
    if (job?.status === 'en_place') {
      throw Error('Ce poste de sélectionneur est occupé.');
    }
    // Candidatures (07/12/2026) : une autre sélection se prend seulement sur une offre reçue (réponse favorable ou offre
    // spontanée). Ligne de journal sans la marque `offresSelections` et harnais de test (posteDirect) : poste libre direct.
    if (job && !offerId && nation !== before.nation && !ancienOffres() && !posteDirect) throw Error('Une offre de la sélection est nécessaire.');
    const offer = manager.nationalOffers(profile.role,teamIds).includes(nation) ? nation : null;
    // Nomination en plein été (lot B, 07/12/2026) : poste et offre validés ci-dessus sur le tableau actuel ; la carrière
    // internationale d'un club neuf (marqueur « ouverture », sélections encore au 17/08) est retirée au jour du jeu.
    const today = mode === 'nation' && nation ? rebuildDay(profile) : null;
    const base = today ? rebuiltProfile(profile, today) : profile;
    const at = today ?? date;
    // Le dernier choix du joueur gagne : une prise de poste en club déjà acceptée est annulée s'il se consacre ensuite à la seule sélection.
    if (mode === 'nation' && before.club) run("if(typeof managerMobilityActive==='function'&&managerMobilityActive()&&S.managerMobility.pending)managerMobilityCancel()");
    const next = manager.applyManagerRole(base.role,{mode,nation,date:at,fromMode:before.mode,fromNation:before.nation},
      {supportedNations:teamIds,date:at,nationalOffer:offer,matchInProgress:false,libre:mandatLibre()});
    let detail = 'Tu poursuis ton travail en club.';
    if (nation && mode === 'dual') detail = 'Tu gardes ton club et prends en charge la sélection de '+teamNames[nation]+'.';
    if (nation && mode === 'nation') detail = before.club
      ? 'Tu quittes ton poste en club pour te consacrer à la sélection de '+teamNames[nation]+'.'
      : 'Tu prends en charge la sélection de '+teamNames[nation]+'.';
    const mail = {id:`national-job/${at}/${base.role.history.length}/${nation??'club'}`,kind:'international_job',date:at,
      title:nation?'Mandat international confirmé':'Fin de ton mandat international',
      body:detail,action:'international',...(nation?{nation}:{})};
    const updated = {...base,role:next,mail:append(base,[mail,...(nation ? matchMail(base.career,roster(),nation,base) : [])])};
    // Quitter son club pour une sélection : la réputation du club est gardée tant que l'on reste sans club (07/12/2026).
    if (!ancienOffres() && before.club && !manager.managerRole(next).club) updated.reputationGardee = reputation(profile);
    // Autre sélection (ou fin du mandat) : la feuille préparée ne la suit pas.
    if (nation !== before.nation) { delete updated.sheet; if (updated.annonce) updated.annonce = null; }
    if (offerId) updated.offersAnnounced = profile.offersAnnounced.map(announcement => {
      const key = announcement.key ?? announcement;
      if (offerPrefix + key !== offerId) return announcement;
      // Offre reçue après une candidature ou spontanée : son échéance et son origine restent notées.
      return announcement.expire === undefined ? {key,nation,...pick(job),accepted:true} : {...announcement,...pick(job),accepted:true};
    });
    write(updated);
    if (!today) return;
    // Les sélections suivent désormais le jour du jeu (marqueur « avant-saison ») ; rassemblements du jour ouverts.
    run('CDPreseason.follow(S)');
    const opened = advanceProfile(read(),today,true);
    validate(opened);
    write(opened);
  }

  // ------------------------------------------------------------ retour en club du sélectionneur seul (14/12/2026)
  // Comme dans FM : qui a quitté son club pour la seule sélection postule aux clubs par les candidatures de mobilité
  // (manager-career.cjs, phase « saison terminée »), sans réglage à faire : elles s'activent d'elles-mêmes.
  function ouvrirCandidatures() {
    if (!isNationalOnly()) return;
    run("if(typeof managerMobilityActive==='function'&&!managerMobilityActive()&&!S.live)try{managerMobilityEnable()}catch(e){}");
  }
  // Mandat sans club ni sélection : seulement dans une carrière où le conseil peut renvoyer (renvoi-manager.cjs).
  function mandatLibre(etat = 'S') { return run("typeof " + etat + "!=='undefined'&&!!" + etat + "&&!!" + etat + ".renvoi&&globalThis.nativeAncienRenvoi!==true") === true; }
  // Prise de poste effectuée au passage de saison (managerMobilityOnSeasonStart) : le mandat redevient « double »,
  // la sélection est gardée (règle applyManagerRole : une prise de poste effective en club est exigée).
  function reprendreClub() {
    const profile = read();
    if (!profile || ancienOffres()) return;
    const before = role(profile);
    if (before.club) return;
    const arrive = run("(()=>{const h=S.managerMobility?.history?.at(-1);if(h&&h.arrivalSeason===S.season&&h.toClub===S.club)return S.club;const a=S.managerMobility?.applications?.find(x=>x.status==='completed'&&x.season===S.season-1&&x.clubId===S.club&&x.fromClub===S.club);return a?S.club:null})()");
    if (!Number.isInteger(arrive)) return;
    const date = profile.career.date;
    const next = manager.applyManagerRole(profile.role, { mode: before.nation ? 'dual' : 'club', nation: before.nation, date, fromMode: before.mode, fromNation: before.nation },
      { supportedNations: teamIds, date, nationalOffer: null, clubOffer: { status: 'completed', clubId: arrive }, activeClubId: arrive, matchInProgress: false, libre: mandatLibre() });
    const nom = run('S.clubs[S.club].name');
    const mail = { id: `national-job/${date}/${profile.role.history.length}/retour-club`, kind: 'international_job', date, title: 'Retour en club',
      body: 'Tu diriges '+nom+(before.nation ? ' et tu gardes la sélection de '+teamNames[before.nation] : '')+'.', action: 'international', ...(before.nation ? { nation: before.nation } : {}) };
    const updated = { ...profile, role: next, mail: append(profile, [mail]) };
    delete updated.reputationGardee;
    write(updated);
  }

  // ------------------------------------------------------------ direct de la sélection dirigée (double poste, 11/12/2026)
  // Contrat « bulle » (selection-direct.cjs) : le jour d'un match de la sélection, une fois le match du club du jour
  // validé (ou sans match du club ce jour-là), la rencontre de la sélection devient LA rencontre du jour (model.next) ;
  // coup d'envoi avec la feuille de la sélection, direct hors de S, clôture par career.play au score joué. Sélectionneur
  // seul (22/12/2026, carrières `directSeul`) : même direct, tournée d'été comprise (saison des clubs close, le calendrier de la
  // sélection avance seul) ; carrières d'avant : simulation (national_play_match). « Le staff s'en charge » = national_play_match, inchangé.
  function directDuJour() {
    if (!supported()) return null;
    const profile = read();
    const managed = role(profile);
    if (!profile || !managed.nation || (!managed.club && !profile.directSeul)) return null;
    if (ended() ? managed.club : profile.career.date !== worldDay()) return null;
    if (run("(()=>{const d=CDWorldCareer.dailyStatus(S);return !!(d&&d.matchReady)||!!(S.live&&S.worldMode.resultConfirmed!==true)})()")) return null;
    const fixture = career.currentFixture(profile.career, managed.nation);
    if (!fixture || fixture.result || !fixture.homeId || !fixture.awayId) return null;
    return { profile, fixture, nation: managed.nation, opponent: fixture.homeId === managed.nation ? fixture.awayId : fixture.homeId };
  }
  const editionDe = fixture => fixture.competitionId ?? (/^(.*?-\d{4})(?:-|$)/.exec(fixture.id)?.[1] || fixture.id);
  const PALETTE = ['#1d3c78','#9b1c2c','#1f6b3a','#5b2a86','#b35a00','#0f5e6b','#7a1f4d','#3d4a1c'];
  const couleur = nation => PALETTE[Math.floor(empreinte('couleur|' + nation) * PALETTE.length)];
  const equipe = (id, nation) => ({ id, name: teamNames[nation] ?? nation, abbr: nation, color: couleur(nation), flagCode: facts.nations[nation]?.[1] ?? null, nation });
  // Rencontre du jour vue par les écrans (forme du contrat, §3) ; `pair` = index des clubs de la bulle.
  // Heure du coup d'envoi : celle publiée, sinon la règle des rencontres du calendrier Monde (world-model.cjs,
  // nativeWorldSchedule : jour de la semaine, fuseau du pays qui reçoit).
  function horaire(fixture) {
    if (typeof fixture.kickoffLocal === 'string' && fixture.kickoffLocal) return fixture.kickoffLocal;
    const f = { id: fixture.id, competitionId: editionDe(fixture), date: fixture.date, homeId: fixture.homeId, awayId: fixture.awayId, neutral: !!fixture.neutralVenue };
    try { return run(`(()=>{try{return nativeWorldSchedule(${JSON.stringify(f)},CDWorldCareer.edition(S).registry).kickoffLocal||null}catch(e){return null}})()`) || null; } catch (_) { return null; }
  }
  function directRencontre(fixture, nation, pair, week) {
    const edition = editionDe(fixture), opponent = fixture.homeId === nation ? fixture.awayId : fixture.homeId;
    const kickoffLocal = horaire(fixture);
    return { pair, home: equipe(pair[0], fixture.homeId), away: equipe(pair[1], fixture.awayId), label: competitionName(edition),
      competitionId: 'selection', date: fixture.date, round: 0, week, phase: 'league', neutral: !!fixture.neutralVenue, kickoffLocal,
      international: { fixtureId: fixture.id, competitionId: edition, phase: fixture.phase, venue: fixture.venue ?? null, kickoffLocal,
        neutralVenue: !!fixture.neutralVenue, nation, opponent } };
  }
  // Feuilles du coup d'envoi : « Je fais moi-même » exige les 23 places ; sinon le staff complète (même composition que
  // national_play_match). Lu aussi par la VM (nativeSelectionFeuilles, CDSelectionDirect.essai).
  function directFeuilles() {
    const jour = directDuJour();
    if (!jour) throw Error('Aucun match de sélection à jouer aujourd’hui.');
    const { profile, fixture, nation } = jour;
    const mode = sheetMode(profile);
    let lineup, reserves;
    if (mode === 'manuel' || profile.sheet) {
      const ids = storedSheet(profile, sheetContext(profile)?.choices);
      const count = ids.filter(Boolean).length;
      if (mode === 'manuel' && count < SHEET_SIZE) throw Error('Feuille ' + count + '/' + SHEET_SIZE + ' : complète la feuille de match.');
      lineup = ids.slice(0, 15); reserves = ids.slice(15);
    }
    const f = career.sheets(profile.career, { date: profile.career.date, fixtureId: fixture.id, managedNation: nation, players: roster(), lineup, reserves });
    const { pair, ...rencontre } = directRencontre(fixture, nation, [0, 1], run('S.round'));
    return { nation, fixture: { ...rencontre, id: 'selection-' + fixture.id, fixtureId: 'selection-' + fixture.id, season: run('S.season') },
      sides: f.sides.map(side => ({ ...equipe(null, side.nation), lineup: side.lineup, reserves: side.reserves, renforts: side.renforts })) };
  }
  ctx.nativeSelectionFeuilles = directFeuilles;
  // Après la projection : rencontre du jour, direct de la bulle et cadence (« Continuer » s'arrête, pas de jour suivant).
  // `international()` : section `international` du modèle, ou sa présentation reprise quand la projection par sections
  // la reprend (worker.cjs : à ce stade model.international n'en porte que managerReputation et jobs) ; sans lui,
  // model.international est lu tel quel.
  // `remplace(chemin)` : section du modèle réécrite ici (clubLife.avantMatch) ; la projection par sections (worker.cjs)
  // prend alors son texte final au lieu de la présentation mémorisée du club (sinon le mot de Gabi disparaît dès que
  // l'avant-match du club est repris de la mémoire, ex. le 19/09 après le match de championnat).
  function directProjection(model, { international = () => model.international, remplace = () => {} } = {}) {
    const actif = run("typeof CDSelectionDirect!=='undefined'&&CDSelectionDirect.actif()");
    let intl;
    const lire = () => intl === undefined ? (intl = international() ?? null) : intl;
    let next = null;
    if (actif) {
      const info = JSON.parse(run('JSON.stringify(CDSelectionDirect.etat())'));
      const f = info.fixture, intl = f.international;
      const fixture = { id: intl.fixtureId, date: f.date, phase: intl.phase, venue: intl.venue, kickoffLocal: intl.kickoffLocal, neutralVenue: intl.neutralVenue,
        competitionId: intl.competitionId, homeId: f.home?.nation ?? null, awayId: f.away?.nation ?? null };
      next = { ...directRencontre(fixture, intl.nation, f.pair, f.week), home: { ...f.home, id: f.pair[0] }, away: { ...f.away, id: f.pair[1] } };
      model.live = JSON.parse(run('JSON.stringify(CDSelectionDirect.vue())'));
      model.squad = JSON.parse(run('JSON.stringify(CDSelectionDirect.effectif())'));
    } else {
      const jour = directDuJour();
      if (!jour) return;
      next = directRencontre(jour.fixture, jour.nation, [...[0, 1].map(k => run('S.clubs.length') + k)], run('S.round'));
      model.live = null;
      // Avant le coup d'envoi, model.squad reste l'effectif du club (infirmerie, rendez-vous et écrans du club du même
      // jour) : les écrans de la sélection lisent les convoqués dans model.international (tactics_nation.gd, modele).
      // Les convoqués ne remplacent model.squad que pendant le direct de la sélection et son après-match (bulle ouverte).
    }
    // Météo de la rencontre (world-career.cjs, meteoSelection : celle que le direct reprend au coup d'envoi), même forme
    // que celle du club ; avant le coup d'envoi, le mot de Gabi (avant-match.cjs, gabiSelection).
    try {
      const brute = run(`JSON.stringify(CDWorldCareer.meteoSelection(S,${JSON.stringify(next)}))`);
      const meteo = brute && brute !== 'null' ? JSON.parse(run(`JSON.stringify(nativeBaseModel({meteoAffiche:{meteo:${brute},pair:[0,1]}}))`)) : null;
      if (meteo) next.meteo = meteo;
      if (!actif) {
        const gabi = JSON.parse(run(`JSON.stringify(nativeSystems.domain('avantMatch').gabiSelection(S,${JSON.stringify({ r: next, meteo: brute && brute !== 'null' ? JSON.parse(brute) : null,
          convoques: (lire()?.squad ?? []).map(p => ({ condition: p.condition, injury: p.injury, nationalReserve: p.nationalReserve })), classement: (lire()?.rankings ?? []).map(x => ({ nation: x.nation, rank: x.rank })) })}))`));
        if (gabi) { model.clubLife = { ...(model.clubLife ?? {}), avantMatch: { fixtureId: next.international.fixtureId, gabi } }; remplace('clubLife.avantMatch'); }
      }
    } catch (_) { /* présentation seule */ }
    model.next = next;
    // Résultat du jour « non confirmé » tant que la sélection n'est pas jouée (career_progression.kickoff_allowed).
    const { resultConfirmed, ...cadence } = model.meta.calendarCadence ?? {};
    // Feuille du jour = celle de la sélection (international.feuille : mode, compte, complete).
    model.meta.calendarCadence = { ...cadence, matchReady: true, canAdvance: false, resultConfirmed: false,
      ...(lire()?.feuille ? { feuille: { ...lire().feuille } } : {}) };
    model.meta.selectionDirect = { actif: !!actif, fixtureId: next.international.fixtureId };
  }
  // Clôture : effets recopiés sur les vrais joueurs (bulle), score écrit par career.play (résultat imposé), effets simulés
  // de ce match non rejoués (dejaJoues), compte rendu au courrier (score, marqueurs, homme du match).
  function directClore() {
    const profile = read();
    const managed = role(profile);
    const fixture = career.currentFixture(profile.career, managed.nation);
    const r = JSON.parse(run('JSON.stringify(CDSelectionDirect.clore())'));
    if (!fixture || 'selection-' + fixture.id !== r.fixtureId) throw Error('La rencontre internationale a changé.');
    const [h, a] = r.nations[0] === fixture.homeId ? [0, 1] : [1, 0];
    const result = { home: r.score[h], away: r.score[a], homeTries: r.tries[h], awayTries: r.tries[a] };
    // Nul en phase couperet : le moteur de match ne joue ni prolongation ni tirs au but ; épreuve des tirs au but tirée.
    if (result.home === result.away && !['league', 'pool', 'test', 'placement'].includes(fixture.phase)) {
      result.winnerId = empreinte('tirs|' + profile.career.seed + '|' + fixture.id) < 0.5 ? fixture.homeId : fixture.awayId;
      result.decidedBy = 'kicking-competition';
    }
    const parCamp = [0, 1].map(k => r.essais.filter(e => e[0] === k && e[1]).map(e => e[1] + (e[2] > 1 ? ' (' + e[2] + ')' : '')));
    const essais = parCamp.flatMap((noms, k) => noms.length ? [r.noms[k] + ' : ' + noms.join(', ')] : []);
    const compteRendu = (essais.length ? 'Essais — ' + essais.join(' ; ') + '.' : 'Aucun essai.') +
      (result.decidedBy ? ' Qualification de ' + (teamNames[result.winnerId] ?? result.winnerId) + ' aux tirs au but.' : '') +
      (r.homme ? ' Homme du match : ' + r.homme + '.' : '');
    const mine = r.sides[managed.nation];
    const played = career.play(profile.career, { date: profile.career.date, fixtureId: fixture.id, managedNation: managed.nation,
      players: roster(), lineup: mine.lineup, reserves: mine.reserves, imposed: { result, sides: r.sides, compteRendu } });
    write(suivreResultats({...profile,career:played.state,mail:append({...profile,mail:syncMailDates(profile,played.state)},played.mail)},profile.career),
      { dejaJoues: [fixture.id + '/' + fixture.homeId, fixture.id + '/' + fixture.awayId] });
    // Discipline : celle des matchs de sélection simulés (CDDiscipline.selections : même clé, même compteur d'édition, courrier
    // pour la sélection dirigée), à partir des cartons réels du direct ; effetsSelections ne la rejoue pas (dejaJoues).
    // Renforts du vivier (absents de S.clubs) ignorés, comme les figurants de la simulation.
    const edition = /^(.*?-\d{4})(?:-|$)/.exec(fixture.id)?.[1] || fixture.id;
    ctx.nativeCartonsSelection = Object.entries(r.cartons || {}).map(([nation, cartons]) => ({
      cle: 'selection|' + profile.career.seed + '|' + fixture.id + '|' + nation, compteur: edition.slice(0, 60), nation, cartons }));
    try {
      run(`(()=>{if(typeof CDDiscipline==='undefined')return;const dirigee=S.national?.role?.nation;
        for(const g of nativeCartonsSelection)CDDiscipline.appliquer(S,g.cartons,{cle:g.cle,compteur:g.compteur,avertir:()=>!!dirigee&&g.nation===dirigee});
        if(typeof viderIndisponiblesFeuille==='function')viderIndisponiblesFeuille();})()`);
    } finally { delete ctx.nativeCartonsSelection; }
    run('CDSelectionDirect.fermer()');
  }

  // Jour de la reconstruction : avant-saison d'un club neuf (« ouverture »), sélections à l'ouverture, aucune apparition,
  // aucun classement, aucun mandat antérieur ; sinon null (double poste, anciennes parties, après le 17/08 : rien ne change).
  function rebuildDay(profile) {
    if (!run("typeof CDPreseason!=='undefined'&&!!S&&typeof CDPreseason.rebuildable==='function'&&CDPreseason.rebuildable(S)")) return null;
    const state = profile.career;
    if (state.date !== run('CDPreseason.opening(S)') || state.appearances.length || Object.keys(state.rankings ?? {}).length ||
      !Array.isArray(profile.role?.history) || profile.role.history.length) return null;
    const today = run('CDPreseason.pending(S).today');
    return today < state.date ? today : null;
  }
  // Carrière internationale tirée au jour de la nomination (même graine : rencontres d'avant ce jour en historique, comme à
  // la création d'un sélectionneur seul) ; mandat de club daté du jour ; courriers postérieurs retirés, sauf ceux des postes
  // (liste et offres), redatés du jour.
  function rebuiltProfile(profile, today) {
    const mail = profile.mail.filter(item => item.date <= today || item.action === 'national_job')
      .map(item => item.date > today ? {...item,date:today} : item);
    return {...profile,career:career.initial(today,profile.career.seed),role:{...profile.role,since:today},mail};
  }

  // Projection de la carrière internationale. `options.memo(compute)` (worker.cjs, réactivité) : le calcul lourd
  // (sélection, compétitions, disponibilités) ne dépend que de la carrière internationale, des effectifs vus par les
  // sélections, du club, de la phase, de la prochaine ouverture et des absents de la tournée d'été ; il est repris tant
  // que ces entrées n'ont pas changé. Les effets sur le reste du modèle (méta, prochain match) sont appliqués à chaque fois.
  function project(model, options = {}) {
    const profile = read();
    if (!profile) {
      if (enabled && !model.club) model.international = {teams,role:'club'};
      return;
    }
    const compute = () => projectCareer(profile, options);
    const out = options.memo ? options.memo(compute) : compute();
    // Postes et réputation du manager : hors mémoire (la réputation suit le club, la confiance et la presse).
    const managerReputation = reputation(profile);
    const jobs = board(profile,managerReputation,out.international.rankings).map(job => {
      const offerId = job.status === 'offre' ? activeOfferId(profile,job.nation) : undefined;
      return offerId ? {...job,offerId} : job;
    });
    model.international = {...out.international,managerReputation,jobs};
    if (Array.isArray(model.international.mail)) model.international.mail = model.international.mail.map(mail => offerMail(mail,jobs));
    const { date, current, managedClub } = out;
    if (ended()) {
      const waiting = attenteReouverture(date);
      if (waiting) model.meta.canAdvanceSeason=false;
      model.meta.calendarToday=date;
      model.meta.calendarCadence={day:(new Date(date+'T00:00:00Z').getUTCDay()+6)%7,matchReady:false,canAdvance:waiting&&!current};
    }
    if (current && !model.live) model.meta.nationalMatchToday=true;
    // Avant-saison d'un sélectionneur seul : le jour du match de sa sélection, pas de jour suivant avant de l'avoir joué.
    if (current && model.meta.calendarCadence?.preseason && run("typeof CDPreseason!=='undefined'&&CDPreseason.follows(S)")) {
      model.meta.calendarCadence = {...model.meta.calendarCadence, canAdvance:false};
    }
    if (!managedClub) { model.next=null; model.calendar=[]; }
  }
  // Offres de poste (30/11/2026) : un courrier par offre et par saison, mémorisé dans `offersAnnounced`
  // (la liste des courriers est plafonnée, la mémoire non). Facultatif : ne bloque rien.
  // Appelé à chaque avance de la carrière (jamais à la projection, qui reste en lecture seule).
  function announceOffers(profile) {
    const jobs = board(profile,reputation(profile));
    return announce(legacyOffers(profile,jobs),jobs);
  }
  function legacyOffers(profile, jobs) {
    const year = seasonYear(profile);
    // Anciennes sauvegardes : une offre annoncée sans valeurs figées prend celles du poste d'aujourd'hui.
    const legacy = (profile.offersAnnounced ?? []).filter(offer => typeof offer === 'string' && offer.startsWith(year + '/'));
    if (legacy.length) {
      const upgraded = legacy.map(key => jobs.find(job => job.nation === key.slice(key.indexOf('/') + 1))).filter(Boolean)
        .map(job => ({key:year + '/' + job.nation,nation:job.nation,...Object.fromEntries(frozenFields.map(field => [field,job[field]]))}));
      profile = {...profile,offersAnnounced:[...profile.offersAnnounced.filter(offer => typeof offer !== 'string' || !offer.startsWith(year + '/')),
        ...legacy.filter(key => !upgraded.some(item => item.key === key)),...upgraded]};
    }
    return profile;
  }
  // Candidatures et offres (décision de Léo, 07/12/2026, « logique FM ») : appelé à chaque avance de la carrière. Ligne de
  // journal sans la marque `offresSelections` : offres d'avant (announceOffers). Sinon : réponses arrivées à échéance
  // (favorable : offre valable 21 jours ; défavorable ou poste pris entre-temps : courrier de refus), puis rare offre
  // spontanée (international-selections.cjs, offreSpontanee). Tirages par empreinte, jamais Math.random ni la graine.
  function suiteOffres(profile) {
    if (ancienOffres()) return announceOffers(profile);
    const rep = reputation(profile);
    let jobs = board(profile,rep);
    const upgraded = legacyOffers(profile,jobs);
    if (upgraded !== profile) { profile = upgraded; jobs = board(profile,rep); }
    const date = jourVu(profile), year = saison(date);
    // Réponse datée de son échéance (avance de plusieurs jours en avant-saison) ; offre valable 21 jours à partir de là.
    const offres = [], refus = [];
    const candidatures = (profile.candidatures ?? []).map(item => {
      if (item.resultat || item.reponse > date) return item;
      const job = jobs.find(row => row.nation === item.nation);
      const libre = job && ['vacant','interim'].includes(job.status);
      if (libre && empreinte(cleCandidature(profile,item.nation,item.envoi) + '|reponse') < ACCORD[item.chance]) {
        offres.push({...job,recue:item.reponse});
        return {...item,resultat:'acceptee'};
      }
      refus.push({id:`national-candidature/${item.envoi}/${item.nation}`,kind:'international_job',date:item.reponse,
        title:`${teamNames[item.nation]} : candidature refusée`,body:'La fédération a retenu un autre candidat.',action:'national_job',nation:item.nation});
      return {...item,resultat:'refusee'};
    }).filter(item => !item.resultat || saison(item.reponse) === year);
    // Au plus une offre spontanée par saison, jamais pour un poste où l'on a postulé ou déjà reçu une offre.
    const prises = new Set(candidatures.map(item => item.nation));
    const announcements = (profile.offersAnnounced ?? []).filter(offer => (offer.key ?? offer).startsWith(year + '/') ||
      (offer.expire !== undefined && offer.expire >= date));
    if (!announcements.some(offer => offer.spontanee === true && offer.key.startsWith(year + '/'))) {
      const history = [profile.role?.since, ...(profile.role?.history ?? []).map(tenure => tenure.since)].filter(Boolean).sort();
      const spontanee = selections.offreSpontanee({jobs:jobs.filter(job => !prises.has(job.nation)),seed:profile.career.seed,date,
        reputation:rep,debut:history[0] ?? date});
      if (spontanee) offres.push({...spontanee,spontanee:true,recue:date});
    }
    const next = {...profile,mail:append(profile,refus)};
    if (candidatures.length) next.candidatures = candidatures; else delete next.candidatures;
    const frozen = offres.map(job => ({key:saison(job.recue) + '/' + job.nation,nation:job.nation,...pick(job),expire:shiftDays(job.recue,VALIDITE_OFFRE),
      ...(job.spontanee ? {spontanee:true} : {})}));
    if (announcements.length || frozen.length) next.offersAnnounced = [...announcements,...frozen]; else delete next.offersAnnounced;
    if (!offres.length) return next;
    return {...next,mail:append(next,offres.map(job => ({id:`${offerPrefix}${saison(job.recue)}/${job.nation}`,kind:'international_job',date:job.recue,
      title:selections.offerTitle(job.nation,job.name),body:offerBody(job),action:'national_job',nation:job.nation})))};
  }
  // Jour vu par le manager : en avant-saison d'un club, la carrière internationale reste datée de l'ouverture (comme
  // projectCareer) ; candidatures, réponses et échéances des offres suivent le jour du jeu.
  function jourVu(profile) {
    const date = profile.career.date;
    const today = run(`typeof CDPreseason!=='undefined'&&S&&CDPreseason.pending(S)&&CDPreseason.opening(S)===${JSON.stringify(date)}?CDPreseason.pending(S).today:null`);
    return today && today < date ? today : date;
  }
  // Avant-saison d'un club (avant-saison.cjs, après chaque jour ou semaine) : réponses arrivées à échéance. Rien sans
  // candidature en attente, ni sur une ligne de journal sans la marque `offresSelections`.
  function avantSaison() {
    if (ancienOffres()) return;
    const profile = read();
    if (!profile?.candidatures?.some(item => !item.resultat && item.reponse <= jourVu(profile))) return;
    const next = suiteOffres(profile);
    validate(next);
    write(next);
  }
  const cleCandidature = (profile, nation, envoi) => 'candidature|' + profile.career.seed + '|' + nation + '|' + envoi;
  // État de la candidature d'un poste cette saison : envoyée (réponse attendue), refusée, ou offre déjà reçue (expirée,
  // acceptée puis quittée) ; une offre encore valable l'emporte (statut « offre »).
  function etatsCandidatures(profile) {
    const year = seasonYear(profile), etats = new Map();
    for (const offer of profile.offersAnnounced ?? []) {
      const key = offer.key ?? offer;
      if (key.startsWith(year + '/')) etats.set(key.slice(key.indexOf('/') + 1),'expiree');
    }
    for (const item of profile.candidatures ?? []) {
      if (!item.resultat) etats.set(item.nation,'envoyee');
      else if (item.resultat === 'refusee' && saison(item.reponse) === year && etats.get(item.nation) !== 'envoyee') etats.set(item.nation,'refusee');
    }
    return etats;
  }
  // Courrier et valeurs figées des offres pas encore annoncées cette saison.
  function announce(profile, jobs) {
    const year = seasonYear(profile);
    const known = new Set((profile.offersAnnounced ?? []).map(offer => offer.key ?? offer));
    const fresh = jobs.filter(job => job.status === 'offre' && !known.has(year + '/' + job.nation));
    if (!fresh.length) return profile;
    const messages = fresh.map(job => ({id:`${offerPrefix}${year}/${job.nation}`,kind:'international_job',date:profile.career.date,
      title:selections.offerTitle(job.nation,job.name,manageuse()),body:offerBody(job),action:'national_job',nation:job.nation}));
    // Valeurs annoncées figées : l'offre reste la même jusqu'à la fin de la saison (le poste s'affiche toujours « offre »).
    const frozen = fresh.map(job => ({key:year + '/' + job.nation,nation:job.nation,...Object.fromEntries(frozenFields.map(field => [field,job[field]]))}));
    return {...profile,offersAnnounced:[...(profile.offersAnnounced ?? []),...frozen].filter(offer => (offer.key ?? offer).startsWith(year + '/')),
      mail:append(profile,messages)};
  }
  function seasonYear(profile) {
    return saison(profile.career.date);
  }
  // Offre reçue après une candidature ou spontanée (champ `expire`) : valable jusqu'à son échéance, même d'une saison à
  // l'autre ; offre d'avant (sans échéance) : jusqu'à la fin de sa saison.
  const offreValable = (item, jour) => item.expire !== undefined && !item.accepted && jour <= item.expire;
  function activeOfferId(profile, nation) {
    const key = `${seasonYear(profile)}/${nation}`;
    const jour = profile.offersAnnounced?.some(item => item.expire !== undefined) ? jourVu(profile) : null;
    const recue = profile.offersAnnounced?.find(item => item.expire !== undefined && item.nation === nation && offreValable(item,jour));
    if (recue) return offerPrefix + recue.key;
    const announcement = profile.offersAnnounced?.find(item => (item.key ?? item) === key && item.expire === undefined);
    return announcement && !offerAccepted(profile,announcement) ? offerPrefix + key : undefined;
  }
  function offerAccepted(profile, announcement) {
    if (announcement.accepted) return true;
    const mail = profile.mail.find(item => item.id === offerPrefix + (announcement.key ?? announcement));
    // Une carrière créée avant le suivi des offres acceptées conserve l'historique du mandat.
    return !!mail && (profile.role?.history ?? []).some(tenure => tenure.nation === mail.nation && tenure.since >= mail.date);
  }
  const offerBody = job => `Poste de sélectionneur : ${job.salaryMin} à ${job.salaryMax} k€ par an, ${job.contractMin} à ${job.contractMax} ans.`;
  // Courrier d'offre : tant que l'offre tient, titre et conditions sont lus sur le poste affiché dans Offres ;
  // offre expirée (saison suivante, poste pris) : le courrier garde le texte reçu ce jour-là.
  function offerMail(mail, jobs) {
    if (!mail.id.startsWith(offerPrefix)) return mail;
    const job = jobs.find(item => item.offerId === mail.id);
    return job ? {...mail,title:selections.offerTitle(job.nation,job.name,manageuse()),body:offerBody(job)} : {...mail,offerExpired:true};
  }
  // Réputation du manager (0-100) : profil de mobilité du club (manager-mobility, déjà corrigé par la presse) ; sans club
  // dirigé, celle gardée en quittant son club, sinon 50. Lue sur le profil en cours de calcul (07/12/2026 : à la création,
  // S.national n'est pas encore écrit). Ligne de journal sans la marque `offresSelections` (worker.cjs) : règle d'avant.
  const ancienOffres = () => ctx.nativeAncienOffresSelections === true;
  function reputation(profile) {
    const ancien = ancienOffres();
    const sansClub = ancien ? null : profile?.role?.club === false;
    const value = sansClub ? null : run("typeof managerMobilityProfile==='function'&&S&&Number.isInteger(S.club)&&" +
      (ancien ? "S.national?.role?.club!==false" : 'true') + "?managerMobilityProfile():null");
    if (Number.isFinite(value)) return Math.max(0, Math.min(100, Math.round(value)));
    return !ancien && sansClub && Number.isInteger(profile?.reputationGardee) ? profile.reputationGardee : 50;
  }
  // Sélectionneur sans club (07/12/2026, comme dans FM) : après un match de sa sélection, la réputation bouge des points
  // échangés au classement mondial, arrondis (victoire attendue : rien ou presque ; exploit ou défaite surprise : davantage).
  // La sélection dirigée ne joue que par `national_play_match`, écrit en entier avant sa réponse et jamais rejoué du
  // journal : pas de marque de rejeu.
  function suivreResultats(profile, avant) {
    const nation = profile.role?.club === false ? profile.role.nation : null;
    if (!nation) return profile;
    const points = state => career.rankingPoints(state,[nation])[nation];
    const ecart = Math.round((points(profile.career) - points(avant)) * 100) / 100;
    const gain = Math.sign(ecart) * Math.round(Math.abs(ecart));
    return gain ? {...profile,reputationGardee:Math.max(0, Math.min(100, (profile.reputationGardee ?? 50) + gain))} : profile;
  }
  function board(profile, managerReputation, rankings) {
    const ids = [...new Set([...worldRanking.nations.map(row => row.id), ...teamIds])];
    const ranks = rankings ?? selections.worldRankings(worldRanking.nations, career.rankingPoints(profile.career, ids), teams);
    const open = manager.nationalOffers(profile.role,teamIds);
    // Candidatures (07/12/2026) : plus aucun poste promu offre d'office ; ligne sans la marque `offresSelections` : comme avant.
    const ancien = ancienOffres();
    const rows = selections.jobBoard({teams,rankings:ranks,managedNation:role(profile).nation,seed:profile.career.seed,
      date:profile.career.date,reputation:managerReputation,offres:ancien}).filter(job => open.includes(job.nation));
    // Offres déjà annoncées (cette saison) : même statut, mêmes chances, même salaire et même contrat jusqu'à la fin de la saison.
    const year = seasonYear(profile);
    const frozen = new Map();
    const spent = new Set();
    const jour = profile.offersAnnounced?.some(item => item.expire !== undefined) ? jourVu(profile) : null;
    for (const announcement of profile.offersAnnounced ?? []) {
      const key = announcement.key ?? announcement;
      if (announcement.expire !== undefined) {
        if (offreValable(announcement,jour)) frozen.set(announcement.nation,announcement);
        continue;
      }
      if (!key.startsWith(year + '/')) continue;
      const nation = key.slice(key.indexOf('/') + 1);
      if (offerAccepted(profile,announcement)) {
        spent.add(nation);
        continue;
      }
      // Une ancienne annonce sans conditions figées reprend celles du tableau courant.
      const offer = typeof announcement === 'string' ? rows.find(job => job.nation === nation) : announcement;
      if (offer) frozen.set(nation,offer);
    }
    const etats = ancien ? null : etatsCandidatures(profile);
    if (!frozen.size && !spent.size && !etats?.size) return rows;
    const kept = rows.map(job => {
      const offer = frozen.get(job.nation);
      if (offer) return {...job,...pick(offer),chance:chanceFor(managerReputation - offer.reputationRequired),status:'offre',offerReceived:true};
      if (spent.has(job.nation) && job.status === 'offre') {
        return {...job,status:selections.baseStatus(profile.career.seed,profile.career.date,job.nation),offerReceived:false};
      }
      const candidature = etats?.get(job.nation);
      return candidature ? {...job,candidature} : job;
    });
    for (const [nation,offer] of frozen) {
      if (!kept.some(job => job.nation === nation) && open.includes(nation) && nation !== role(profile).nation) {
        kept.push({nation,name:teamNames[nation],rank:null,tier:offer.tier,reputationRequired:offer.reputationRequired,...pick(offer),chance:chanceFor(managerReputation - offer.reputationRequired),status:'offre',offerReceived:true});
      }
    }
    return kept.sort((a,b) => selections.JOB_STATUSES.indexOf(a.status) - selections.JOB_STATUSES.indexOf(b.status) || a.tier - b.tier);
  }
  const withTables = edition => ({ ...edition, tables: edition.standings });

  // Courrier « Résultat international » : la rencontre et ses marqueurs en données (score, sélections, essais, homme du match),
  // tirés du compte rendu écrit à la clôture (directClore) et de la feuille jouée. Affichage seul : copies, rien n'est gardé.
  const APPARENCE = ['pos','age','appearanceId','appearanceAge','appearanceBuild','appearanceBankVersion','sourcePlayerId','portraitPath'];
  function avecResultats(profile, mails, editions, players) {
    if (!mails.some(mail => mail.kind === 'international_result')) return mails;
    const rencontres = new Map(editions.flatMap(edition => edition.fixtures.map(f => [f.id, { edition, f }])));
    return mails.map(mail => {
      const trouvee = mail.kind === 'international_result' ? rencontres.get(mail.id.slice('result/'.length)) : null;
      if (!trouvee?.f.result || !trouvee.f.homeId || !trouvee.f.awayId) return mail;
      const { edition, f } = trouvee, camps = [f.homeId, f.awayId], body = String(mail.body);
      const feuille = career.feuilleJouee(profile.career, f.id, players), noms = new Map(players.map(p => [p.id, p.name]));
      const joueur = (nom, possibles) => {
        for (const nation of possibles) {
          const p = (feuille[nation] ?? []).find(x => (x.name ?? noms.get(x.id)) === nom);
          if (p) return { nom, nation, joueur: p.id, ...(p.name ? { pos: p.pos, age: p.age } : {}) };
        }
        return { nom, nation: possibles.length === 1 ? possibles[0] : null, joueur: null };
      };
      const texte = /Essais — (.+?)\.(?= Qualification de | Homme du match : |$)/.exec(body)?.[1] ?? '';
      const essais = texte ? texte.split(' ; ').flatMap(part => {
        const nation = camps.find(id => part.startsWith(teamNames[id] + ' : '));
        return nation ? part.slice(teamNames[nation].length + 3).split(', ').map(x => {
          const n = / \((\d+)\)$/.exec(x);
          return { ...joueur(n ? x.slice(0, n.index) : x, [nation]), n: n ? Number(n[1]) : 1 };
        }) : [];
      }) : [];
      const homme = / Homme du match : (.+)\.$/.exec(body)?.[1] ?? null;
      const resultat = { home: f.homeId, away: f.awayId, score: [f.result.home, f.result.away], vainqueur: f.result.winnerId ?? null, tirs: !!f.result.decidedBy,
        competition: edition.name, compteRendu: /Essais — |Aucun essai\./.test(body), essais, homme: homme ? joueur(homme, camps) : null };
      const ids = [...new Set([...essais, resultat.homme].filter(x => x?.joueur && !x.pos).map(x => x.joueur))];
      if (ids.length) {
        const fiches = JSON.parse(run(`(()=>{const ids=new Set(${JSON.stringify(ids)}),cles=${JSON.stringify(APPARENCE)},o={};for(const c of S.clubs)for(const p of c.players)if(ids.has(p.id))o[p.id]=Object.fromEntries(cles.filter(k=>p[k]!==undefined&&p[k]!==null).map(k=>[k,p[k]]));return JSON.stringify(o);})()`));
        for (const x of [...essais, resultat.homme]) if (x?.joueur && fiches[x.joueur]) Object.assign(x, fiches[x.joueur]);
      }
      return { ...mail, resultat };
    });
  }

  // Partie lourde de project : {international, date, current (rencontre dirigée du jour), managedClub}.
  function projectCareer(profile, options) {
    const model = {};
    const date = profile.career.date;
    const managed = role(profile);
    let convoques = [], niveaux = '{}';
    const players = options.roster ? options.roster() : roster();
    const clubId = run('S.club');
    const clubPlayerIds = managed.club ? players.filter(p => p.clubId === clubId).map(p => p.id) : [];
    // Avant-saison (avant-saison.cjs) : la carrière internationale est déjà datée de l'ouverture ; l'écran suit le
    // jour du jeu (résultats, classements, prochain match, convocations, absences, courriers). Rien n'est écrit.
    // Seulement tant que la carrière internationale est datée de l'ouverture (état d'une avant-saison).
    const today = run(`typeof CDPreseason!=='undefined'&&S&&CDPreseason.pending(S)&&CDPreseason.opening(S)===${JSON.stringify(date)}?CDPreseason.pending(S).today:null`);
    const shown = today && today < date ? today : date;
    const overview = career.project(profile.career,{date,today,players,managedNation:managed.nation,clubPlayerIds,annonce:profile.annonce ?? null});
    const competitionNames = Object.fromEntries(overview.competitions.map(item => [item.id,item.name]));
    const relevant = new Map(players.filter(p => managed.club && p.clubId === clubId).concat(overview.squad).map(p => [p.id,p]));
    const current = overview.currentFixture?.result === null ? overview.currentFixture : null;
    model.international = {
      role:managed.mode,nation:managed.nation,teams,teamNames,
      mail:avecResultats(profile,profile.mail.filter(mail=>shown===date||mail.date<=shown).reverse(),overview.competitions,players),
      jobs:manager.nationalOffers(profile.role,teamIds).map(nation => ({nation,name:teamNames[nation]})),
      editions:overview.competitions.map(withTables),archivedEditions:overview.archivedEditions,
      callups:overview.callups.filter(camp=>camp.from<=shown&&shown<=camp.through).map(camp=>({...camp,
        players:camp.playerIds.filter(id=>relevant.has(id)).map(id=>relevant.get(id))
      })).filter(camp=>camp.players.length),
      currentManagedFixture:current,nextManagedFixture:current??overview.nextFixture,squad:overview.squad,sheet:overview.sheet,
      choicesBySlot:overview.choicesBySlot,
      availability:projectAvailability({date:shown,clubManaged:managed.club,clubId,players,callups:overview.callups,pending:overview.pendingLists,
        releaseWindows:overview.releaseWindows,editions:overview.competitions,teams:[...teams,lionsTeam],clubReleaseFrom}),
      // Écran Sélections (30/11/2026) : rang mondial, pressentis de mon club pour la prochaine fenêtre.
      rankings:selections.worldRankings(worldRanking.nations,overview.rankingPoints,teams),
      // `releaseFrom` : jour où le club le laisse partir, s'il diffère du début du rassemblement (dimanche).
      pressentis:selections.pressentis(overview.prospects,{date,seed:profile.career.seed,players,names:teamNames,competitionNames})
        .map(row=>{const releaseFrom=clubReleaseFrom(row);return releaseFrom===row.from?row:{...row,releaseFrom};}),
    };
    // Candidatures en cours (07/12/2026) : les postes (`jobs`) sont calculés hors de la mémoire de la projection, dont la
    // présentation est reprise tant que ce texte ne change pas (worker.cjs, memoNational) ; une candidature le change.
    if (profile.candidatures) model.international.candidatures = profile.candidatures;
    // Liste annoncée (22/12/2026) : le groupe se retouche avant le rassemblement (selections_echange.gd).
    if (profile.annonce && shown === date) model.international.annonce = profile.annonce;
    // Feuille de match de la sélection (04/12/2026) : choix du manager encore valables, compteur n/23 ; « complète » sauf
    // en « Je fais moi-même » avec une place vide (les autres réglages laissent le staff combler au coup d'envoi).
    // Dépend du réglage de feuille : entrée de la mémoire de projection (worker.cjs, memoNational).
    if (overview.choicesBySlot && managed.nation) {
      const ids = storedSheet(profile, overview.choicesBySlot), compte = ids.filter(Boolean).length, mode = sheetMode(profile);
      model.international.feuille = {mode,lineup:ids.slice(0,15),reserves:ids.slice(15),compte,requis:SHEET_SIZE,
        complete:mode !== 'manuel' || compte === SHEET_SIZE};
    }
    // Niveau des convoqués visible du sélectionneur, comme en club (décision de Léo, 04/12/2026) : joueurs du rassemblement
    // en cours de SA sélection, et renforts du vivier seulement s'ils sont convoqués ou sur sa feuille. Marque lue par la
    // frontière de connaissance (player-knowledge.cjs, connuSelection) ; copies seulement, le vivier n'est pas touché.
    if (managed.nation) {
      const connus = new Set(overview.callups.filter(camp => camp.nation === managed.nation && camp.from <= shown && shown <= camp.through)
        .flatMap(camp => camp.playerIds));
      if (overview.choicesBySlot) for (const id of storedSheet(profile, overview.choicesBySlot)) if (id) connus.add(id);
      // Club du convoqué (renfort du vivier : aucun) : l'interface lit à l'affichage sa ligne de la fiche de son club
      // (commande club_sheet, mêmes règles de connaissance que la fiche d'un joueur d'un autre club).
      const clubDe = new Map();
      for (const p of players) if (connus.has(p.id) && p.clubId != null) clubDe.set(p.id, p.clubId);
      // Niveau des convoqués d'un club : une seule source, prête dès l'ouverture de la feuille. Leur ligne de la fiche de
      // leur club (club-sheet.cjs, lignesNiveau) part avec la copie ; la projection de connaissance (player-knowledge.cjs)
      // en tire le même `niveauCalcule` que la commande club_sheet, puis la retire (aucune qualité ajoutée à la copie).
      convoques = [...clubDe].sort((a, b) => (a[0] < b[0] ? -1 : a[0] > b[0] ? 1 : 0));
      niveaux = lignesNiveauTexte(convoques);
      const lignes = JSON.parse(niveaux);
      const marquer = p => connus.has(p.id) ? {...p,connuSelection:true,...(clubDe.has(p.id) ? {clubId:clubDe.get(p.id)} : {}),
        ...(lignes[p.id] ? {niveauLigne:lignes[p.id]} : {})} : p;
      model.international.squad = model.international.squad.map(marquer);
      for (const camp of model.international.callups) if (camp.nation === managed.nation) camp.players = camp.players.map(marquer);
    }
    model.international.availability.seasonWindows = selections.seasonWindows(overview.releaseWindows,shown,teamNames,competitionNames);
    model.international.availability.nationWindows = selections.nationWindows(overview.releaseWindows,shown,competitionNames);
    // Tournée d'été (reprise.cjs) : mêmes internationaux et mêmes dates de retour que « La reprise ».
    if (model.international.availability.clubManaged && run("typeof CDReprise!=='undefined'")) {
      const tour = JSON.parse(run('JSON.stringify(CDReprise.absentees(S))'));
      const availability = model.international.availability, known = new Map(availability.players.map(item => [item.id, item]));
      for (const item of tour) {
        const camp = known.get(item.id);
        if (camp) { if (camp.returnDate < item.returnDate) camp.returnDate = item.returnDate; continue; }
        availability.players.push({ ...item, nationName: teamNames[item.nation] ?? item.nation, competitionId: 'tournee-ete', competitionName: 'Tournée d’été' });
      }
      if (tour.length) {
        availability.players.sort((a, b) => (a.returnDate < b.returnDate ? -1 : a.returnDate > b.returnDate ? 1 : a.name < b.name ? -1 : 1));
        availability.absentCount = availability.players.length;
        availability.nextReturn = availability.players[0].returnDate;
      }
    }
    return { international: model.international, date, current: !!current, managedClub: !!managed.club, convoques, niveaux };
  }

  // Effets de project() sur le calendrier du manager (même règle) : date du jour de la sélection quand la saison du club
  // est close, calendrier vidé sans club dirigé. Lecture seule, sans le calcul lourd de la carrière internationale :
  // sert au programme de la semaine (worker.cjs, programmeDeLaCarriere). null sans carrière internationale.
  function calendarOverride() {
    const profile = read();
    if (!profile) return null;
    return { today: ended() ? profile.career.date : null, empty: !role(profile).club };
  }
  function archivedEdition(id) {
    const profile = read();
    const edition = profile && career.archivedEdition(profile.career, id);
    if (!edition) throw Error('Cette édition internationale archivée est indisponible.');
    return withTables(edition);
  }

  // XV d'une sélection pour sa fiche (07/12/2026). LECTURE SEULE, comme national_edition : la feuille du manager quand
  // c'est la sienne et qu'elle existe, sinon le XV que le moteur retiendrait aujourd'hui. Le Niveau reste derrière la
  // frontière de connaissance : ligne de la fiche du club du joueur (club-sheet.cjs), projetée par le worker.
  function probableXV(nation) {
    const profile = read();
    if (!profile || !teamIds.includes(nation)) throw Error('Sélection indisponible.');
    const managed = role(profile);
    const context = managed.nation === nation ? sheetContext(profile) : null;
    const stored = context ? storedSheet(profile, context.choices) : [];
    const players = roster();
    const date = jourVu(profile);
    const result = career.probableSheet(profile.career, { nation, date, players,
      preferredLineup: stored.slice(0, 15), preferredReserves: stored.slice(15),
      annonce: managed.nation === nation ? listeAnnoncee(profile) : null });
    const out = { nation, source: context ? 'feuille' : result?.called ? 'groupe' : 'probable', players: [] };
    if (!result) return out;
    // « Je fais moi-même » : seules les places que le manager a remplies.
    const ids = context && sheetMode(profile) === 'manuel' ? stored.slice(0, 15) : result.lineup;
    const connus = managed.nation === nation ? new Set([...(result.called ? result.playerIds : []), ...stored.filter(Boolean)]) : new Set();
    const lignes = JSON.parse(lignesNiveauTexte(ids.map(id => result.byId.get(id)).filter(p => p && p.clubId != null).map(p => [p.id, p.clubId])));
    out.players = ids.map(id => {
      const p = id && result.byId.get(id);
      if (!p) return null;
      const base = { id: p.id, name: p.name, pos: p.pos, fam: p.fam, age: p.age, rating: p.rating, renfort: !!p.nationalReserve,
        ...(p.clubId != null ? { clubId: p.clubId } : {}) };
      if (connus.has(p.id)) return { ...base, connuSelection: true, ...(lignes[p.id] ? { niveauLigne: lignes[p.id] } : {}) };
      return { ...lignes[p.id], ...base };
    });
    return out;
  }

  // Groupe de la sélection dirigée (22/12/2026, commande national_groupe, LECTURE SEULE) : convoqués (`joue` : déjà aligné
  // pendant ce rassemblement, il reste) et joueurs appelables, les premiers choix du staff à chaque famille de postes. Niveau
  // d'un joueur hors du groupe derrière la frontière de connaissance, comme le XV probable.
  const APPELABLES_PAR_FAMILLE = 8;
  function groupe() {
    const profile = read();
    const contexte = profile && contexteGroupe(profile);
    const vu = contexte && career.group(profile.career, contexte);
    if (!vu) throw Error('Aucun rassemblement en cours.');
    const parFamille = new Map();
    const candidats = vu.candidates.filter(p => {
      const n = (parFamille.get(p.fam) ?? 0) + 1;
      parFamille.set(p.fam, n);
      return n <= APPELABLES_PAR_FAMILLE;
    });
    const convoques = vu.camp.playerIds.map(id => vu.byId.get(id)).filter(Boolean);
    const lignes = JSON.parse(lignesNiveauTexte([...convoques, ...candidats].filter(p => p.clubId != null).map(p => [p.id, p.clubId])));
    const joues = new Set(vu.played);
    const base = p => ({ id: p.id, name: p.name, pos: p.pos, fam: p.fam, age: p.age, rating: p.rating, renfort: !!p.nationalReserve,
      ...(p.clubId != null ? { clubId: p.clubId } : {}) });
    return { nation: contexte.nation, from: vu.camp.from, through: vu.camp.through,
      convoques: convoques.map(p => ({ ...base(p), joue: joues.has(p.id), blesse: !!p.injury, suspendu: !!p.suspension, connuSelection: true, ...(lignes[p.id] ? { niveauLigne: lignes[p.id] } : {}) })),
      candidats: candidats.map(p => ({ ...lignes[p.id], ...base(p), estimeSelection: true })) };
  }

  return { groupe, directDuJour, directFeuilles, directProjection, directClore, initialize, validate, mandatLibre, advance, avantSaison, advanceTo, advanceToward, checkSeason, ouvrirCandidatures, reprendreClub, command, project, lignesNiveauTexte, isNationalOnly, read, calendarOverride, archivedEdition, probableXV, attenteReouverture };
};
module.exports.regleAttenteReouverture = regleAttenteReouverture;
