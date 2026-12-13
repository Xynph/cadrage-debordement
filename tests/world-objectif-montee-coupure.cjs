'use strict';
// Ancienne carrière Monde promue (jalon du président resté sur le « Top 6 » du catalogue) : la cible corrigée est
// publiée avec une nouvelle base du journal dès l'ouverture. « Continuer » jusqu'à la clôture de la saison, coupure
// avant la sauvegarde complète suivante, rejeu du journal : même cible, même verdict, même confiance.
if (!process.execArgv.some(a => a.startsWith('--max-old-space-size'))) {
  const r = require('node:child_process').spawnSync(process.execPath, ['--max-old-space-size=2048', ...process.execArgv, __filename, ...process.argv.slice(2)], { stdio: 'inherit' });
  process.exit(r.status ?? 1);
}
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test, before, after } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const J = require('../native/engine/action-journal.cjs');
const fabriquerCalendrier = require('../native/engine/world-career.cjs');

const dossier = dir => path.join(dir, 'PrototypeGodot');
const profil = dir => JSON.parse(JSON.parse(fs.readFileSync(path.join(dossier(dir), 'donnees.json'), 'utf8')).store['bdt-v1']);
const lignes = dir => fs.readFileSync(path.join(dossier(dir), J.FILE), 'utf8').split('\n').filter(Boolean);
const jalon = s => s.nativeBoardCalendar.objectives.find(o => o.type === 'rank');
// Calendrier quotidien du jeu, sans presse obligatoire ni sélections (rendez-vous hors sujet).
const ouvrir = (dataDir, options = {}) => M.ouvrir({ dataDir, testVm: true, leanModel: true, mandatoryPress: false, internationalCareer: false, ...options });
let racine, ancienne, copies = 0;
function copie(source) {
  const dir = path.join(racine, 'copie-' + (++copies));
  fs.cpSync(source, dir, { recursive: true });
  fs.rmSync(path.join(dossier(dir), 'profil.lock'), { force: true });
  return dir;
}

// Scores injectés sur les vraies affiches jusqu'à la semaine `limite` (exclue), phases finales comprises.
function injecter(jeu, limite, choisir) {
  jeu.bridge.vm.run(`(() => {
    const calendrier = (${fabriquerCalendrier})(CDWorldCareer.edition(S), s => CDWorldCareer.active(s),
      CDWorldInitialContracts, CDWorldLnrCalendar, CDWorldSeniorCalibration, CDWorldPlayerCorrections);
    const w = S.worldMode, joues = new Set(S.history.map(r => r.fixtureId)), choisir = ${choisir};
    const aJouer = () => w.fixtures.filter(f => f.week < ${limite} && !joues.has(f.id));
    for (let reste = aJouer(); reste.length; reste = aJouer()) {
      for (const f of reste) {
        const pair = [f.homeId, f.awayId], gagnant = choisir(f, pair);
        const tries = pair.map(id => id === gagnant ? 5 : 0);
        const stats = tries.map(n => ({ ...makeStats(), conversions: n, conversionAttempts: n }));
        S.round = f.week;
        const r = CDWorldCareer.multiplex(S).entry(f, { pair, score: tries.map(n => n * 7), tries, stats, duration: 80, weather: 'Sec' });
        if (!['league', 'pool', 'promotion'].includes(f.phase)) {
          r.winner = gagnant;
          r.decision = { method: 'score', extraTime: false, redCards: [0, 0] };
        }
        S.history.push(r);
        joues.add(f.id);
      }
      calendrier.planStages(S);
    }
    w.week = ${limite};
    if (w.day !== undefined) w.day = 0;
    calendrier.sync(S);
    const ordre = new Map(w.fixtures.map((f, i) => [f.id, i]));
    S.history.sort((a, b) => ordre.get(a.fixtureId) - ordre.get(b.fixtureId));
  })()`);
}

before(() => {
  racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-objectif-coupure-'));
  ancienne = path.join(racine, 'ancienne');
  const jeu = ouvrir(ancienne);
  try {
    let model = M.creer(jeu, 14);
    jeu.call('preseason_advance', { fromDate: model.meta.calendarToday, until: 'saison' });
    // Saison 1 en Pro D2 : le club gagne tout et monte.
    injecter(jeu, 46, '(f, pair) => pair.includes(S.club) ? S.club : Math.min(...pair)');
    assert.equal(jeu.bridge.vm.run(`S.worldManagement.champion = S.worldMode.leagues.elite.champion;
      S.ending = 'La saison est terminée.'; S.worldMode.movement.promoted.includes(S.club)`), true);
    model = jeu.regler(jeu.call('next_season', { confirmed: true }));
    assert.equal(model.meta.leagueId, 'elite');
    jeu.brut('preseason_advance', { fromDate: model.meta.calendarToday, until: 'saison' });
    // Saison 2 en Élite jusqu'à la veille de la dernière semaine : 7e, derrière les six plus petits numéros.
    injecter(jeu, 45, `(f, pair) => {
      const tete = S.worldMode.leagues.elite.members.slice().sort((a, b) => a - b).slice(0, 6);
      if (!pair.includes(S.club)) return Math.min(...pair);
      const autre = pair.find(id => id !== S.club);
      return f.competitionId === 'elite' && f.phase === 'league' && !tete.includes(autre) ? S.club : autre;
    }`);
    // Dernier jour de la saison (graine 4242 : clôture le lendemain du 30/06/2028), rendez-vous réglés : en reprise,
    // un seul « Continuer » mène à la clôture sans autre commande.
    let jour = jeu.regler(jeu.call('snapshot'));
    while (jour.meta.calendarToday < '2028-06-30') jour = jeu.regler(jeu.call('advance_day', { fromDate: jour.meta.calendarToday }));
    assert.equal(jour.meta.calendarToday, '2028-06-30');
    assert.equal(jeu.bridge.vm.run('S.phase'), 'league');
    // Jalon automatique d'avant la correction : « Top 6 » du catalogue, sans division.
    jeu.bridge.vm.run(`{
      const b = S.nativeBoardCalendar;
      b.objectives = b.objectives.filter(o => o.type !== 'rank');
      S.nativeBoardCalendar = CDBoardCalendar.objective(b, { id: 'pres:2:14:rank', type: 'rank', target: 6,
        deadline: CDWorldCareer.sizing(S).maxRound, weight: 2 });
      validateCareer(S);
    }`);
    jeu.call('save');
  } finally { jeu.bridge.close(); }
});
after(() => { if (racine) fs.rmSync(racine, { recursive: true, force: true }); });

test('Monde : ancienne partie promue, Continuer jusqu’à la clôture puis coupure : même cible, verdict et confiance', { timeout: 1500000 }, () => {
  assert.equal(jalon(profil(ancienne)).target, 6);
  const A = copie(ancienne);
  let jeu = ouvrir(A, { journal: true, deferredCommits: true, savePolicy: 'mois' }), avant, crash, disque;
  const etat = j => JSON.parse(j.bridge.vm.run(`JSON.stringify({ jalon: S.nativeBoardCalendar.objectives.find(o => o.type === 'rank'),
    confianceConseil: S.nativeBoardCalendar.trust, confiance: S.trust, phase: S.phase,
    rang: CDWorldCareer.rows(S, 'elite').findIndex(r => r.clubId === S.club) + 1 })`));
  try {
    // Avant toute commande : le profil sur le disque porte déjà la cible corrigée et le journal repart de lui.
    disque = { jalon: jalon(profil(A)), ouvert: etat(jeu).jalon, journal: lignes(A).length };
    let model = jeu.call('snapshot');
    for (let i = 0; i < 40 && etat(jeu).phase !== 'ended'; i++) {
      // Aucun rendez-vous à régler avant la clôture : seules les journées de « Continuer » sont notées.
      model = jeu.call('advance_until_event', { fromDate: model.meta.calendarToday, maxDays: 30, stops: { messages: 'aucun' } });
    }
    avant = etat(jeu);
    assert.equal(avant.phase, 'ended');
    assert.notEqual(avant.jalon.status, 'pending');
    assert.ok(lignes(A).length > 1, 'la clôture est notée au journal, sans sauvegarde complète depuis');
    crash = copie(A);
  } finally { jeu.bridge.close(); }
  jeu = ouvrir(crash, { journal: true, deferredCommits: true, savePolicy: 'mois' });
  try {
    const notice = jeu.call('snapshot').meta.autosave.notice;
    assert.equal(notice?.alert, false, notice?.text);
    const apres = etat(jeu);
    console.log('avant coupure', JSON.stringify(avant), '\naprès rejeu', JSON.stringify(apres));
    assert.deepEqual(apres, avant);
    assert.equal(avant.jalon.target, 12, 'promu champion de Pro D2 : 13e du dernier classement, maintien visé (Top 12)');
    assert.equal(avant.rang, 7);
    assert.equal(avant.jalon.status, 'met');
    assert.equal(disque.jalon.division, 'elite', 'cible corrigée inscrite dans le profil dès l’ouverture');
    assert.deepEqual(disque.jalon, disque.ouvert);
    assert.equal(disque.journal, 1, 'journal vide, lié au profil corrigé');
  } finally { jeu.bridge.close(); }
});
