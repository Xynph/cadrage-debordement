'use strict';
// Suite des amicaux jouables (11/12/2026), carrière Monde, départ « Reprise des premiers clubs », feuille « Je fais
// moi-même » :
//  - météo de l'amical décidée et annoncée la veille, la même le jour du match ;
//  - internationaux encore en tournée le jour de l'amical : « En sélection » sur la feuille, refusés ;
//  - Quitter en plein amical (pause, puis fermeture du jeu) : reprise avant le coup d'envoi, rien de compté deux fois ;
//  - carton rouge en amical : aucune suspension officielle ; blessure : enregistrée et annoncée.
// Feuille à 22 de la Division fédérale française en amical : tests/amicaux-banc-22.cjs.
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

const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-amicaux-suite-'));
after(() => fs.rmSync(racine, { recursive: true, force: true }));

const amicaux = jeu => A.lire(jeu, 'S.reprise.amicaux');
const officiel = jeu => A.lire(jeu, '[S.history.length,S.worldMode.fixtures.length,S.clubs[S.club].points,S.clubs[S.club].played,S.round]');
function demarrer(jeu, club) {
  let model = jeu.call('new_career', { mode: 'world-champ', club, start: 'premiers-clubs', detailedLeagues: [], feuille: 'manuel' });
  model = settleClubMeetings(model, jeu.call);
  return jeu.regler(jeu.call('reprise_decide', { decision: 'amicaux', option: 'equilibre' }));
}
function jusqua(jeu, model, date) {
  for (let i = 0; i < 80 && model.meta.calendarToday < date; i++) model = jeu.regler(jeu.call('advance_day', { fromDate: model.meta.calendarToday }));
  assert.equal(model.meta.calendarToday, date);
  return jeu.regler(model);
}
const veilleDe = date => new Date(Date.parse(date) - 86400000).toISOString().slice(0, 10);
const fermer = jeu => { try { jeu.bridge.close(); } catch { /* déjà fermé */ } };

test('Amical : météo de la veille, touristes en sélection, quitter en plein match, rouge et blessure', { timeout: 900000 }, () => {
  const partie = path.join(racine, 'castres');
  let jeu = A.ouvrir(partie), model, date, avantCoupEnvoi;
  try {
    model = demarrer(jeu, 9);
    date = amicaux(jeu).matchs[0].date;
    // Météo décidée et annoncée la veille.
    model = jusqua(jeu, model, veilleDe(date));
    const annonce = A.lire(jeu, 'S.worldMode.meteo??null');
    assert.equal(annonce?.fixtureId, 'amical-' + date, 'météo de l’amical fixée la veille');
    const vue = model.amicaux.find(a => a.date === date);
    assert.ok(vue?.meteo?.libelle, 'météo de l’amical annoncée la veille');
    model = jusqua(jeu, model, date);
    assert.equal(model.next.competitionId, 'amical');
    assert.deepEqual(A.lire(jeu, 'S.worldMode.meteo'), annonce, 'même météo le jour du match');
    assert.deepEqual({ ...model.next.meteo, date: null }, { ...vue.meteo, date: null }, 'même annonce la veille et le jour');

    // Internationaux de la tournée d'été : « En sélection » et refusés sur la feuille.
    const touristes = A.lire(jeu, `CDReprise.absentsAmical(S,${JSON.stringify(date)})`).flatMap(a => a.playerIds).filter(id => model.squad.some(p => p.id === id));
    assert.ok(touristes.length > 0, 'des internationaux encore en tournée');
    for (const id of touristes) assert.equal(model.squad.find(p => p.id === id).playerFacts?.onInternationalDuty, true, 'en sélection : ' + id);
    assert.equal(jeu.brut('set_lineup', { slot: 22, playerId: touristes[0] }).ok, false, 'touriste refusé sur la feuille');
    assert.ok(model.squad.filter(p => !touristes.includes(p.id)).every(p => p.playerFacts?.onInternationalDuty !== true), 'les autres restent disponibles');

    // Coup d'envoi, quelques minutes, pause, puis « Quitter » (fermeture du jeu).
    avantCoupEnvoi = officiel(jeu);
    model = jeu.call('auto_lineup');
    model = skipMatchTalk(jeu.call('begin_match'), jeu.call);
    assert.ok(model.live, 'direct ouvert');
    for (let i = 0; i < 3; i++) model = jeu.call('tick', { steps: 10 });
    model = jeu.call('pause');
    assert.equal(jeu.brut('shutdown').ok, true);
  } finally { fermer(jeu); }

  // Relance : reprise avant le coup d'envoi, calendrier intact, amical à jouer.
  jeu = A.ouvrir(partie);
  try {
    model = jeu.call('snapshot');
    assert.ok(!model.live, 'aucun direct repris');
    assert.equal(model.meta.calendarToday, date);
    assert.notEqual(model.meta.matchResumeNotice?.kind, 'en-match', 'jamais repris en plein match');
    assert.equal(model.meta.calendarCadence.matchReady, true);
    assert.equal(model.next.competitionId, 'amical');
    assert.equal(amicaux(jeu).matchs[0].r, null, 'amical pas compté');
    const avant = officiel(jeu);
    assert.deepEqual(avant, avantCoupEnvoi, 'calendrier et classement intacts après la fermeture');

    // Rejoué jusqu'au bout : carton rouge et blessures (tirage forcé à la validation).
    model = jeu.regler(model);
    if (!model.selection.valid) model = jeu.call('auto_lineup');
    model = skipMatchTalk(jeu.call('begin_match'), jeu.call);
    model = skipMatchTalk(jeu.call('delegate'), jeu.call);
    assert.ok(model.live?.finished, 'match terminé');
    const side = A.lire(jeu, 'S.live.userSide');
    const expulse = A.lire(jeu, `S.live.sheets[${side}].used.find(id=>(S.live.sheets[${side}].minutes[id]||0)>0)`);
    const discipline = A.lire(jeu, 'S.suspensionsCartons??null');
    jeu.bridge.vm.run(`S.live.sheets[${side}].sentOff=[...(S.live.sheets[${side}].sentOff||[]),${JSON.stringify(expulse)}];globalThis.__hasard=Math.random;Math.random=()=>0.001;`);
    try { model = skipMatchTalk(jeu.call('finish_round'), jeu.call); }
    finally { jeu.bridge.vm.run('Math.random=globalThis.__hasard;'); }
    model = jeu.regler(model);
    assert.ok(!model.live, 'amical validé');
    const r = amicaux(jeu).matchs[0].r;
    assert.ok(r && r.blesses.length > 0, 'blessures de l’amical enregistrées');
    const blesse = A.lire(jeu, `S.clubs[S.club].players.find(p=>p.id===${JSON.stringify(r.blesses[0].id)})`);
    assert.ok(blesse.injury > 0 && blesse.injuryOrigin?.date === date, 'blessure avec son origine');
    assert.ok(A.lire(jeu, 'S.news').some(x => x.startsWith('Match amical 1/3 : ') && /Blessé/u.test(x)), 'courrier avec les blessés');
    assert.equal(A.lire(jeu, `S.clubs[S.club].players.find(p=>p.id===${JSON.stringify(expulse)}).suspension||0`), 0, 'aucune suspension après un rouge en amical');
    assert.deepEqual(A.lire(jeu, 'S.suspensionsCartons??null'), discipline, 'aucun antécédent disciplinaire');
    assert.equal(A.lire(jeu, 'S.news').filter(x => /suspension/u.test(x)).length, 0, 'aucun courrier de suspension');
    assert.deepEqual(officiel(jeu), avant, 'ni historique, ni classement, ni calendrier officiel');
    assert.equal(A.lire(jeu, 'S.news').filter(x => x.startsWith('Match amical 1/3 : ')).length, 1, 'un seul courrier pour l’amical');
    assert.equal(jeu.brut('shutdown').ok, true);
  } finally { fermer(jeu); }

  // Relance après validation : rien de rejoué ni de compté deux fois.
  jeu = A.ouvrir(partie);
  try {
    model = jeu.call('snapshot');
    assert.ok(!model.live);
    assert.equal(model.meta.calendarCadence.matchReady, false, 'l’amical joué n’attend plus');
    const b = amicaux(jeu);
    assert.ok(b.matchs[0].r && b.matchs.slice(1).every(m => m.r === null));
    assert.equal(A.lire(jeu, 'S.news').filter(x => x.startsWith('Match amical 1/3 : ')).length, 1);
  } finally { fermer(jeu); }
});

