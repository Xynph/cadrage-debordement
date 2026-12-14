'use strict';
// Veille et jour d'un amical (11/12/2026), carrière Monde, club 9, départ « Reprise des premiers clubs », feuille
// « Je fais moi-même » :
//  - météo de l'amical décidée et annoncée la veille, la même le jour du match (tirage sans aléa, même rencontre) ;
//  - « Quitter » en plein amical comme l'écran (pause, puis fermeture du jeu) : reprise avant le coup d'envoi, à
//    l'identique (même état de carrière, même météo), calendrier intact, amical pas compté.
// Touristes « En sélection », amical joué (rouge, blessure, compté une fois) : tests/amicaux-suite-jour.cjs ;
// saison 2 : tests/amicaux-saison2-touristes.cjs ; feuille à 22 : tests/amicaux-banc-22.cjs.
if (!process.execArgv.some(a => a.startsWith('--max-old-space-size'))) {
  const r = require('node:child_process').spawnSync(process.execPath, ['--max-old-space-size=4096', ...process.execArgv, __filename, ...process.argv.slice(2)], { stdio: 'inherit' });
  process.exit(r.status ?? 1);
}
// Vraie règle de la feuille (composition « comme FM ») : jamais la feuille historique du harnais.
process.env.CD_HARNAIS_FEUILLE_HISTORIQUE = '0';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test, after } = require('node:test');
const A = require('./helpers/amicaux.cjs');
const { settleClubMeetings } = require('./helpers/club-meetings.cjs');
const { skipMatchTalk } = require('./helpers/scene-match-talks.cjs');

const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-amicaux-veille-'));
after(() => fs.rmSync(racine, { recursive: true, force: true }));

const amicaux = jeu => A.lire(jeu, 'S.reprise.amicaux');
const officiel = jeu => A.lire(jeu, '[S.history.length,S.worldMode.fixtures.length,S.clubs[S.club].points,S.clubs[S.club].played,S.round]');
const fermer = jeu => { try { jeu.bridge.close(); } catch { /* déjà fermé */ } };
function jusqua(jeu, model, date) {
  for (let i = 0; i < 80 && model.meta.calendarToday < date; i++) model = jeu.regler(jeu.call('advance_day', { fromDate: model.meta.calendarToday }));
  assert.equal(model.meta.calendarToday, date);
  return jeu.regler(model);
}
const veilleDe = date => new Date(Date.parse(date) - 86400000).toISOString().slice(0, 10);

test('Amical : météo annoncée la veille, quitter en plein match puis reprise à l’identique avant le coup d’envoi', { timeout: 900000 }, () => {
  const partie = path.join(racine, 'castres');
  let jeu = A.ouvrir(partie), model, date, annonce, avant, empreinte;
  try {
    model = jeu.call('new_career', { mode: 'world-champ', club: 9, start: 'premiers-clubs', detailedLeagues: [], feuille: 'manuel' });
    model = settleClubMeetings(model, jeu.call);
    model = jeu.regler(jeu.call('reprise_decide', { decision: 'amicaux', option: 'equilibre' }));
    date = amicaux(jeu).matchs[0].date;
    // Météo décidée et annoncée la veille.
    model = jusqua(jeu, model, veilleDe(date));
    annonce = A.lire(jeu, 'S.worldMode.meteo??null');
    assert.equal(annonce?.fixtureId, 'amical-' + date, 'météo de l’amical fixée la veille');
    const vue = model.amicaux.find(a => a.date === date);
    assert.ok(vue?.meteo?.libelle, 'météo de l’amical annoncée la veille');
    model = jusqua(jeu, model, date);
    assert.equal(model.next.competitionId, 'amical');
    assert.deepEqual(A.lire(jeu, 'S.worldMode.meteo'), annonce, 'même météo le jour du match');
    assert.deepEqual({ ...model.next.meteo, date: null }, { ...vue.meteo, date: null }, 'même annonce la veille et le jour');

    // Coup d'envoi, quelques minutes, pause, puis « Quitter » (fermeture du jeu).
    model = jeu.call('auto_lineup');
    avant = officiel(jeu);
    empreinte = A.empreinte(jeu).sha;
    model = skipMatchTalk(jeu.call('begin_match'), jeu.call);
    assert.ok(model.live, 'direct ouvert');
    for (let i = 0; i < 3; i++) model = jeu.call('tick', { steps: 10 });
    model = jeu.call('pause');
    assert.equal(jeu.brut('shutdown').ok, true);
  } finally { fermer(jeu); }

  // Relance : avant le coup d'envoi, à l'identique.
  jeu = A.ouvrir(partie);
  try {
    model = jeu.call('snapshot');
    assert.ok(!model.live, 'aucun direct repris');
    assert.equal(model.meta.calendarToday, date);
    assert.notEqual(model.meta.matchResumeNotice?.kind, 'en-match', 'jamais repris en plein match');
    assert.equal(model.meta.calendarCadence.matchReady, true);
    assert.equal(model.next.competitionId, 'amical');
    assert.equal(amicaux(jeu).matchs[0].r, null, 'amical pas compté');
    assert.equal(A.lire(jeu, 'S.news').filter(x => x.startsWith('Match amical 1/3 : ')).length, 0, 'aucun courrier d’amical');
    assert.deepEqual(officiel(jeu), avant, 'calendrier et classement intacts après la fermeture');
    assert.deepEqual(A.lire(jeu, 'S.worldMode.meteo'), annonce, 'même météo après la relance');
    assert.equal(A.empreinte(jeu).sha, empreinte, 'carrière identique à celle d’avant le coup d’envoi');
  } finally { fermer(jeu); }
});