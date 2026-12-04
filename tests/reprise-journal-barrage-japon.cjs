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

function empreinte(jeu) {
  // L'historique des rencontres et tout l'état de jeu, mémoire consultable
  // exceptée, doivent rester identiques au parent.
  return hash(jeu.bridge.vm.run(`JSON.stringify(S, (key, value) =>
    key === 'interclubWorld' ? undefined : value)`));
}

const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-rejeu-barrage-japon-'));
try {
  const producteur = ouvrirProfil(racine);
  const journal = createJournal(profileDir(racine));
  const fichier = path.join(profileDir(racine), 'donnees.json');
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
    // Empreinte recalculée après le rebase sur main (23bf99028) : la carrière de départ créée par main a changé
    // (rôles du staff, entraîneurs des clubs IA), le rejeu du journal reste identique à lui-même.
    // Empreinte recalculée avec les salaires (CONTRACT_RULES_VERSION 3) : le compte de budget mémorise
    // désormais le crédit académie de sa masse (clubBudget.clubs[30..39].creditAcademie = 0, posé dès la
    // création) ; c'est le seul écart avec main, avant comme après le rejeu, qui reste identique à lui-même.
    assert.equal(empreinte(reprise), '7af9d5925ae0211f213b8f2f096ccf97b94d0a56a318fce6d3e8360a4ecf3984');
    console.log('Journal du parent : 14 actions reprises, graine et carrière sportive identiques.');
  } finally { reprise.fermer(); }
} finally {
  fs.rmSync(racine, { recursive: true, force: true });
}
