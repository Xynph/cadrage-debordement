'use strict';
// Rejeu du journal d'actions et règles du banc (marque `banc` des lignes, native/engine/worker.cjs).
// Base commune : le barrage japonais de l'IA préparé comme dans reprise-journal-barrage-japon.cjs (même carrière,
// même classement), la veille du match aller. Les deux journées de barrage sont simulées par le moteur complet.
const assert = require('node:assert/strict');
const { createHash } = require('node:crypto');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { ouvrir, creer } = require('./carriere-monde.cjs');
const { createJournal } = require('../../native/engine/action-journal.cjs');
const worldCareer = require('../../native/engine/world-career.cjs');

const clock = 1794315600000;
const seedAvant = 2479331012, seedAller = 1008242215;
const programme = (weekStart, round) => ({
  weekStart,
  counts: { strength: 0, speed: 0, team: 0, skills: 0, kicking: 0, tactics: 0, video: 0, recovery: 0 },
  effects: { fatigue: 0, condition: 0, avants: 0, arrieres: 0, cohesion: 0, blessure: 0, moral: 0 },
  seances: [], season: 1, round,
});
// Journée du match aller, notée par le moteur e1a6d6e49 (jeu de base, avant le banc v1) : ligne sans marque `banc`.
const ligneAllerBase = Object.freeze({ c: 'advance_day', p: { fromDate: '2027-05-23' }, k: clock, s: seedAvant, e: seedAller,
  w: programme('2027-05-17', 39) });

const profileDir = dir => path.join(dir, 'PrototypeGodot');
const hash = data => createHash('sha256').update(data).digest('hex');
const ouvrirProfil = dataDir => ouvrir({
  dataDir, journal: true, savePolicy: 'mois', testVm: true, leanModel: true,
  dailyCalendar: true, mandatoryPress: false, internationalCareer: false, seed: 4242, now: clock,
});
// Tout l'état de jeu, mémoire consultable exceptée (comme reprise-journal-barrage-japon.cjs).
const empreinte = jeu => hash(jeu.bridge.vm.run(`JSON.stringify(S, (key, value) =>
  key === 'interclubWorld' ? undefined : value)`));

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

// Dossier de travail du test (sous le dossier temporaire du système), supprimé par `fin`.
function atelier(nom) {
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-' + nom + '-'));
  const base = path.join(racine, 'base');
  const jeu = ouvrirProfil(base);
  // Carrière de départ du moteur parent, comme ses lignes (sans marque « pyramideStable », 28/12/2026) : les renforts créés
  // par le jeu gardent leurs notes d'avant ; la graine attendue reste celle d'avant ce lot.
  jeu.bridge.vm.run('globalThis.nativeAncienPyramideStable=true');
  // Même règle pour les 17-19 ans du monde de départ (marque « eliteStable », 30/12/2026) : potentiels d'avant à la création.
  jeu.bridge.vm.run('globalThis.nativeAncienEliteStable=true');
  try { preparer(jeu); } finally { jeu.fermer(); }
  const texte = fs.readFileSync(path.join(profileDir(base), 'donnees.json'));
  let n = 0;
  // Copie du profil préparé, journal lié à sa sauvegarde et contenant `lignes`.
  const copie = lignes => {
    const dir = path.join(racine, 'p' + (++n));
    fs.cpSync(base, dir, { recursive: true });
    createJournal(profileDir(dir)).reset(hash(texte), lignes);
    return dir;
  };
  // Rejeu au chargement : avis de reprise, curseur aléatoire et empreinte de la carrière obtenue.
  const rejouer = (lignes, suite = null) => {
    const jeu = ouvrirProfil(copie(lignes));
    try {
      const notice = jeu.call('snapshot').meta.autosave.notice;
      return { notice, seed: jeu.bridge.vm.seed(), empreinte: empreinte(jeu), ...(suite ? { suite: suite(jeu) } : {}) };
    } finally { jeu.fermer(); }
  };
  // Partie jouée avec le moteur actuel après le rejeu de `lignes` : journées jusqu'au retour compris, rendez-vous réglés.
  // Renvoie les lignes notées par cette session (marquées), l'état atteint et l'avis de reprise des `lignes`.
  const jouer = (lignes, jusqua = '2027-05-30') => {
    const dir = copie(lignes);
    const jeu = ouvrirProfil(dir);
    let resultat, notees;
    try {
      let model = jeu.call('snapshot');
      const notice = model.meta.autosave.notice;
      for (let garde = 0; garde < 20; garde++) {
        model = jeu.regler(model);
        if (model.meta.calendarToday > jusqua) break;
        assert.equal(model.meta.calendarCadence?.canAdvance, true, 'journée autorisée (' + model.meta.calendarToday + ')');
        model = jeu.call('advance_day', { fromDate: model.meta.calendarToday });
      }
      assert.ok(model.meta.calendarToday > jusqua, 'journées jouées jusqu’au ' + jusqua);
      resultat = { notice, seed: jeu.bridge.vm.seed(), empreinte: empreinte(jeu) };
      // Journal lu avant la fermeture (qui peut écrire une sauvegarde complète et le vider).
      notees = fs.readFileSync(createJournal(profileDir(dir)).file, 'utf8').split('\n').filter(Boolean)
        .map(l => JSON.parse(l)).filter(l => typeof l.c === 'string' && l.banc !== undefined);
    } finally { jeu.fermer(); }
    return { ...resultat, lignes: notees };
  };
  const fin = () => fs.rmSync(racine, { recursive: true, force: true });
  return { rejouer, jouer, fin };
}

const sansMarque = lignes => lignes.map(({ banc, ...l }) => l);
const marque = (lignes, banc) => lignes.map(l => ({ ...l, banc }));

// Bascule des règles lue à la création d'une rencontre (initializeMatchRules), pendant le rejeu d'une ligne sans
// marque (`ancien`) ou après : feuille du club joué, un changement tactique, puis le sortant redemandé à sa place.
// Renvoie [version du banc de la rencontre, retour accepté].
function retourTactique(jeu, ancien) {
  return JSON.parse(jeu.bridge.vm.run(`(() => {
    ${ancien ? 'globalThis.nativeBancVersion = 0;' : ''}
    try {
      const joueurs = S.clubs[S.club].players.filter(p => !p.injury), on = [];
      for (let slot = 0; slot < 15; slot++) on.push(joueurs.find(p => !on.includes(p.id) && slotEligible(p, slot)).id);
      const bench = joueurs.filter(p => !on.includes(p.id)).slice(0, 8).map(p => p.id);
      const feuille = () => ({ on: [...on], initial: [...on], bench: [...bench], used: [...on], sentOff: [], cards: [],
        subs: 0, minutes: {}, yellowCounts: {} });
      const l = { engine: 2, pair: [S.club, S.club], userSide: 0, minute: 30, finished: false, subs: [], events: [],
        sheets: [feuille(), feuille()] }, side = 0, sh = l.sheets[side];
      initializeMatchRules(l);
      const slot = [...on.keys()].find(i => i >= 3 && bench.some(id => slotEligible(matchPlayer(l, side, id), i)));
      const entrant = bench.find(id => slotEligible(matchPlayer(l, side, id), slot)), sortant = on[slot];
      if (!legalChange(l, side, slot, entrant)) throw Error('changement tactique refusé');
      sh.bench = sh.bench.filter(id => id !== entrant).concat(sortant);
      sh.on[slot] = entrant; sh.used.push(entrant); sh.subs++;
      l.subs.push({ minute: 30, side, out: sortant, in: entrant, reason: 'tactical', returning: false });
      l.minute = 50;
      return JSON.stringify([l.bancVersion ?? 0, legalChange(l, side, slot, sortant)]);
    } finally { ${ancien ? 'delete globalThis.nativeBancVersion;' : ''} }
  })()`));
}

module.exports = { seedAvant, seedAller, ligneAllerBase, atelier, sansMarque, marque, retourTactique };
