'use strict';

const assert = require('node:assert/strict');
const { createHash } = require('node:crypto');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const { createJournal } = require('../native/engine/action-journal.cjs');
const worldCareer = require('../native/engine/world-career.cjs');

// Lignes écrites par le moteur e1a6d6e49, de l'aller au lendemain du retour.
const clock = 1794315600000;
const seedAvant = 2479331012, seedAller = 1008242215, seedRetour = 1354118229;
const programme = (weekStart, round) => ({
  weekStart,
  counts: { strength: 0, speed: 0, team: 0, skills: 0, kicking: 0, tactics: 0, video: 0, recovery: 0 },
  effects: { fatigue: 0, condition: 0, avants: 0, arrieres: 0, cohesion: 0, blessure: 0, moral: 0 },
  seances: [], season: 1, round,
});
const semaineAller = programme('2027-05-17', 39);
const semaineRetour = programme('2027-05-24', 40);
const semaineApres = programme('2027-05-31', 41);
const action = (c, p, w, s = seedAller, e = s) => ({ c, p, k: clock, s, e, w });
const jour = (date, w, s, e) => action('advance_day', { fromDate: '2027-05-' + date }, w, s, e);
const presse = (w, questions, s) => action('press_conference', {
  context: { season: 1, week: w.round, club: 82 },
  answers: questions.map(questionId => ({ questionId, answerId: 'r3' })),
}, w, s);
const reunion = (c, w, id, s) => action(c, { meetingId: 'club-meeting:1:' + w.round + ':82:' + id }, w, s);
const actions = [
  jour(23, semaineAller, seedAvant, seedAller),
  presse(semaineRetour, ['classement-0-0', 'phase_finale-0-1', 'avant_match-0-0', 'attaque-0-0']),
  reunion('club_meeting_continue', semaineRetour, 3),
  reunion('club_meeting_ack', semaineRetour, 4),
  reunion('club_meeting_continue', semaineRetour, 4),
  ...[24, 25, 26, 27, 28, 29].map(date => jour(date, semaineRetour)),
  jour(30, semaineRetour, seedAller, seedRetour),
  presse(semaineApres, ['classement-0-2', 'phase_finale-0-0'], seedRetour),
  reunion('club_meeting_continue', semaineApres, 5, seedRetour),
];

const profileDir = dir => path.join(dir, 'PrototypeGodot');
const hash = data => createHash('sha256').update(data).digest('hex');
const ouvrirProfil = dataDir => ouvrir({
  dataDir, journal: true, savePolicy: 'mois', testVm: true, leanModel: true,
  dailyCalendar: true, mandatoryPress: false, internationalCareer: false, seed: 4242, now: clock,
});

// Le classement précédent est préparé avec des résultats valides (un essai
// transformé et une pénalité d'écart). Les deux semaines du barrage, elles,
// sont jouées par le moteur complet, avec les commandes du journal.
function preparer(jeu) {
  creer(jeu, 82);
  jeu.bridge.vm.run(`
    CDPreseason.open(S);
    const calendrier = (${worldCareer.toString()})(CDWorldCareer.edition(S), CDWorldCareer.active,
      CDWorldInitialContracts, CDWorldLnrCalendar, CDWorldSeniorCalibration, CDWorldPlayerCorrections);
    const coupeJapon = f => f.competitionId === 'jlo-d1-d2' && f.phase === 'promotion';
    const avantAller = () => !CDWorldCareer.fixtures(S).some(coupeJapon);
    while (avantAller() && S.round < 40) {
      for (const f of CDWorldCareer.fixtures(S)) {
        const homeWins = f.homeId < f.awayId;
        const stats = [makeStats(), makeStats()];
        for (const st of stats) st.conversions = st.conversionAttempts = 1;
        stats[homeWins ? 0 : 1].goals = stats[homeWins ? 0 : 1].goalAttempts = 1;
        const r = { pair: [f.homeId, f.awayId], score: homeWins ? [10, 7] : [7, 10],
          tries: [1, 1], stats, weather: 'Sec', duration: 80 };
        if (f.phase !== 'league' && f.phase !== 'pool') {
          r.winner = homeWins ? f.homeId : f.awayId;
          r.decision = { method: 'score', extraTime: false, redCards: [0, 0] };
        }
        S.history.push(CDWorldCareer.multiplex(S).entry(f, r));
      }
      S.worldMode.week++;
      calendrier.planStages(S);
      calendrier.sync(S);
    }
    const matches = S.worldMode.fixtures.filter(coupeJapon);
    if (matches.length !== 4 || matches[0].week !== S.round || matches.some(f => [f.homeId, f.awayId].includes(S.club)))
      throw Error('Les deux barrages de l’IA doivent être au calendrier');
    const [a, b] = [matches[0].homeId, matches[0].awayId].sort((a,b) => a-b);
    const w = S.interclubWorld = CDInterclubWorld.state(S);
    w.observedSeason = S.season;
    w.pairs[a+':'+b] = {a,b,games:4,winsA:2,winsB:2,draws:0,tension:59,years:[1],lastWinner:a,lastSeason:1};
    S.worldMode.day = 6;
    validateCareer(S);
  `);
  jeu.call('save');
}

// Visages sans doublon dans un club (visages-clubs.cjs, 17/12/2026) : une carrière neuve porte la marque S.visagesClub et un
// appearanceId par joueur ; une carrière d'avant n'en porte aucun (CD_VISAGES_CLUB=0 = création d'avant).
function empreinte(jeu, sans = false) {
  // L'historique des rencontres et tout l'état de jeu, mémoire consultable
  // exceptée, doivent rester identiques au parent.
  // Mémoire consultable : interclubWorld et memoireJoueurs (passés au club ; accord du directeur, 08/12/2026). Seule
  // différence avec main : la section S.memoireJoueurs ajoutée, tout le reste identique au bit près.
  // « Même chose que la semaine dernière » (#1820, 12/12/2026) : S.memeSemaine (feuille et entraînement de la semaine
  // passée, posée à chaque clôture de semaine) est la seule clé ajoutée ; exclue de l'empreinte, contrôlée plus bas.
  // `sans` : même état sans la marque ni les appearanceId (seules clés ajoutées par les visages), pour prouver qu'ils sont la seule différence.
  return hash(jeu.bridge.vm.run(`JSON.stringify(S, (key, value) =>
    key === 'interclubWorld' || key === 'memoireJoueurs' || key === 'memeSemaine'${sans ? " || key === 'visagesClub' || key === 'appearanceId' || key === 'defisConseil'" : ''} ? undefined : value)`));
}

// Deux carrières de départ : créée comme avant les noms par nationalité (CD_NOMS_NATIONALITE=0, sans repère), puis
// comme aujourd'hui (repère nomsNationaliteVersion). Le moteur lit la variable à la création du pont.
function rejouer(sansRepere, visages = true) {
  // Défis du conseil (defis-conseil.cjs, 19/12/2026) : même règle que les visages ; une carrière d'avant n'a ni marque ni état.
  const avant = process.env.CD_NOMS_NATIONALITE, avantVisages = process.env.CD_VISAGES_CLUB, avantDefis = process.env.CD_DEFIS_CONSEIL;
  if (sansRepere) process.env.CD_NOMS_NATIONALITE = '0'; else delete process.env.CD_NOMS_NATIONALITE;
  if (visages) delete process.env.CD_VISAGES_CLUB; else process.env.CD_VISAGES_CLUB = '0';
  if (visages) delete process.env.CD_DEFIS_CONSEIL; else process.env.CD_DEFIS_CONSEIL = '0';
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-rejeu-barrage-japon-'));
  try {
    const producteur = ouvrirProfil(racine);
    const journal = createJournal(profileDir(racine));
    const fichier = path.join(profileDir(racine), 'donnees.json');
    // Carrière de départ du moteur parent, comme ses lignes (sans marque « vedettes ») : les joueurs libres des petits
    // clubs gardent leurs qualités d'avant ; l'empreinte reste celle d'avant ce lot.
    producteur.bridge.vm.run('globalThis.nativeAncienVedettes=true');
    // Même règle pour les berceaux (22/12/2026) : la carrière de départ n'a pas leur repère (S.berceauxVersion).
    producteur.bridge.vm.run('globalThis.nativeAncienBerceaux=true');
    // Même règle pour les consignes gardées et le brassard (22/12/2026) : la carrière de départ n'a pas S.consignesCapitaine.
    producteur.bridge.vm.run('globalThis.nativeAncienConsignesCapitaine=true');
    // Même règle pour l'enveloppe de transferts (20/12/2026) : 1,5 % des recettes, comme les lignes sans marque « enveloppeBudget ».
    producteur.bridge.vm.run('globalThis.nativeAncienEnveloppe=true');
    // Même règle pour la pyramide des championnats (28/12/2026) : les renforts créés par le jeu gardent leurs notes d'avant.
    producteur.bridge.vm.run('globalThis.nativeAncienPyramideStable=true');
    // Même règle pour les 17-19 ans du monde de départ (30/12/2026, marque eliteStable) : potentiels d'avant à la création.
    producteur.bridge.vm.run('globalThis.nativeAncienEliteStable=true');
    // Même règle pour la masse tenue (29/12/2026) : à la création, les clubs gérés gardent leurs salaires d'avant.
    producteur.bridge.vm.run('globalThis.nativeAncienMasseTenue=true');
    try { preparer(producteur); } finally { producteur.fermer(); }

    const base = fs.readFileSync(fichier);
    journal.reset(hash(base), actions);
    const reprise = ouvrirProfil(racine);
    try {
      const notice = reprise.call('snapshot').meta.autosave.notice;
      assert.equal(notice?.alert, false, notice?.text);
      assert.equal(notice.replayed, actions.length, notice.text);
      assert.equal(notice.total, actions.length);
      assert.equal(reprise.bridge.vm.seed(), seedRetour);
      assert.equal(reprise.bridge.vm.run('S.nomsNationaliteVersion'), sansRepere ? undefined : 1, 'repère des noms par nationalité');
      // Exclue de l'empreinte, donc contrôlée ici : la mémoire des joueurs est bien remplie.
      assert.ok(reprise.bridge.vm.run('S.memoireJoueurs?.courant?.club === S.club && S.memoireJoueurs.courant.joueurs.length >= 23'), 'mémoire des joueurs remplie');
      assert.equal(reprise.bridge.vm.run('S.memeSemaine?.v'), 1, 'historique de la semaine posé');
      assert.equal(reprise.bridge.vm.run('S.visagesClub'), visages ? 1 : undefined, 'marque des visages sans doublon');
      assert.equal(reprise.bridge.vm.run('S.defisConseil?.version'), visages ? 1 : undefined, 'défis du conseil');
      return { plein: empreinte(reprise), sans: empreinte(reprise, true) };
    } finally { reprise.fermer(); }
  } finally {
    fs.rmSync(racine, { recursive: true, force: true });
    if (avant === undefined) delete process.env.CD_NOMS_NATIONALITE; else process.env.CD_NOMS_NATIONALITE = avant;
    if (avantVisages === undefined) delete process.env.CD_VISAGES_CLUB; else process.env.CD_VISAGES_CLUB = avantVisages;
    if (avantDefis === undefined) delete process.env.CD_DEFIS_CONSEIL; else process.env.CD_DEFIS_CONSEIL = avantDefis;
  }
}

// Empreinte recalculée après le rebase sur main (23bf99028) : la carrière de départ créée par main a changé
// (rôles du staff, entraîneurs des clubs IA), le rejeu du journal reste identique à lui-même.
// Noms de compétitions inventés (lot N1, 07/12/2026, accord du directeur) : seuls 15 libellés changent (14 objectifs + 1 actualité),
// aucun état, score, finance, id ni graine. Ancienne empreinte : 8b2028e2232d369d3eb0ea1036d23de16e8cbddcf96877ea97b49a82dcfcc81c.
// Carrière sans repère des noms par nationalité : ancien comportement intact, empreinte inchangée.
// Club 17 renommé (07/12/2026, accord du directeur) : la carrière neuve créée par le test porte le nouveau nom, donc les
// deux empreintes changent. Comparé à main : 6 différences, toutes dues au nom ou au sigle (nom, sigle, 1 actualité,
// 1 transfert, 2 textes de mercato), aucune autre. Empreintes précédentes : d1fbc2b9… (sans repère), 6ea4df82… (avec).
// Fonctions génériques du staff (08/12/2026, accord du directeur) : seuls 12 staffCareer.people[].roleLabel changent dans
// les deux états (comparaison complète avec l’état sans #1708). Empreintes précédentes : 9eed2c6c… (sans repère),
// 02e912e3… (avec).
// Revue des dialogues (10/12/2026) : seuls des textes changent (motifs des invitations de la Réception, questions et réponses de
// presse archivées, un mot du président) ; comparaison clé à clé avec l’état d’avant : 24 textes, aucun effet, score, finance,
// id ni graine. Empreintes précédentes : de4ce027… (sans repère), a9e58d96… (avec).
// Réserves des dialogues (10/12/2026) : 5 textes de presse archivés (vouvoiement, rappel de date), aucune autre différence
// (comparaison clé à clé). Empreintes précédentes : 017ada22… (sans repère), c3968690… (avec).
const AVANT_SANS_REPERE = '4c1cca1d0cc51d4f2f331be1b9a5b76a9ca5f5eb4f110299b401363d96506f2d';
// Carrière créée avant les visages sans doublon (CD_VISAGES_CLUB=0, sans marque) : rejeu identique à l'empreinte d'avant.
const avantSansRepere = rejouer(true, false);
assert.equal(avantSansRepere.plein, AVANT_SANS_REPERE);
// Carrière neuve d'aujourd'hui (marque + appearanceId) : sans ces deux clés, exactement l'état de la carrière d'avant (aucune autre
// différence : même graine, mêmes joueurs, mêmes scores) ; avec, la nouvelle empreinte.
const neufSansRepere = rejouer(true);
assert.equal(neufSansRepere.sans, avantSansRepere.sans);
// Défis du conseil (19/12/2026) : la carrière neuve porte aussi S.defisConseil (seule clé ajoutée : l'empreinte `sans`, qui l'exclut,
// reste celle d'avant). Empreinte précédente : 902bf078….
assert.equal(neufSansRepere.plein, '5cf7e8889aa0648480259c14d83ad4582513a155422d5c2640c042fb0d0b3f70');
// Noms par nationalité (07/12/2026, accord du directeur, #1625) : la carrière de départ créée par le test porte le repère,
// donc d'autres noms inventés (joueurs, staff, dirigeants), les textes qui les citent (actualités, courrier, registre des
// comptes, transferts, bureau des contrats), generation.nation et nameSalt du staff et le repère, plus les noms de la base
// qui détonnaient avec la nationalité affichée (258 noms de joueurs au total) ; aucune longueur de liste, id, note, score,
// finance ni graine. Empreinte avant ce lot : d1fbc2b9… (ci-dessus) ; versions précédentes de #1625 : 9b71d2cb… (sans les
// joueurs de la base), 81a1e08fd337aece91ac33a9054857b6058b361175e0224c2c5e564c7f1eea15 (règle des noms de la base plus stricte).
const AVANT_AVEC_REPERE = '2b49398a06bd5b2030bea5cc29a7e9cc1dfe0e3da41614a05f706db4502976b2';
const avantAvecRepere = rejouer(false, false);
assert.equal(avantAvecRepere.plein, AVANT_AVEC_REPERE);
const neufAvecRepere = rejouer(false);
assert.equal(neufAvecRepere.sans, avantAvecRepere.sans);
// Défis du conseil (19/12/2026) : seule clé ajoutée S.defisConseil, comme ci-dessus. Empreinte précédente : f8a15657….
assert.equal(neufAvecRepere.plein, '702e7360378e112a7828f980cebb68be72424d2348a856e9858585ab80abfe4f');
console.log('Journal du parent : 14 actions reprises, graine et carrière sportive identiques (avec et sans repère des noms).');
