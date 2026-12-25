'use strict';
// Jouer un amical (lots 4 et 5, 10/12/2026), carrière Monde, club 9 (amicaux les 01/08, 15/08 et 29/08, ouverture le
// 17/08) : « Continuer » s'arrête le jour venu, l'amical est la rencontre du jour, coup d'envoi sans séance
// d'entraînement, direct, validation à part (ni résultat officiel, ni classement, ni statistiques, ni moral), « Jour
// suivant » laisse un amical au staff, arrêt forcé en plein match repris avant le match.
if (!process.execArgv.some(a => a.startsWith('--max-old-space-size'))) {
  const r = require('node:child_process').spawnSync(process.execPath, ['--max-old-space-size=4096', ...process.execArgv, __filename, ...process.argv.slice(2)], { stdio: 'inherit' });
  process.exit(r.status ?? 1);
}
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test, after } = require('node:test');
const A = require('./helpers/amicaux.cjs');
const { settleClubMeetings } = require('./helpers/club-meetings.cjs');
const { skipMatchTalk } = require('./helpers/scene-match-talks.cjs');
const { cloreSaison } = require('./helpers/clore-saison-monde.cjs');

let racine;
after(() => { if (racine) fs.rmSync(racine, { recursive: true, force: true }); });

const amicaux = jeu => A.lire(jeu, 'S.reprise.amicaux??null');
const officiel = jeu => A.lire(jeu, '[S.history.length,S.clubs[S.club].points,S.clubs[S.club].played,S.morale-(S.contextualMatch?.receipts||[]).reduce((n,x)=>n+x.moraleDelta,0),S.trained,(S.pressInvitations?.entries||[]).length,S.clubs[S.club].players.map(p=>p.dev?.appearances??0)]');
// Ce qu'un amical ne doit pas nourrir : bilans et distinctions de la saison, temps de jeu promis au contrat,
// confrontations archivées, « Homme du match » annoncé.
const saison = jeu => A.lire(jeu, '[S.matchNotes?.joueurs??{},S.matchNotes?.detail??{},S.matchNotes?.recompenses??[],S.matchNotes?.semaine?.notes??[],S.clubs[S.club].players.map(p=>p.tempsJeu??null),S.clubSheet?.duels??{},S.playerMatchHistory?.matches??[],S.news.filter(x=>x.startsWith("Homme du match")).length]');
const continuer = (jeu, model) => jeu.brut('advance_until_event', { fromDate: model.meta.calendarToday, stops: { messages: 'aucun', ignorer: A.ignorer } });
function jusquAuMatch(jeu, model, date) {
  for (let i = 0; i < 60 && model.meta.calendarToday < date; i++) {
    model = jeu.regler(model);
    const r = continuer(jeu, model);
    model = r.ok ? r.model : jeu.regler(jeu.call('advance_day', { fromDate: model.meta.calendarToday }));
  }
  assert.equal(model.meta.calendarToday, date, 'arrêt au jour de l’amical');
  return jeu.regler(model);
}
function jouer(jeu, model) {
  if (!model.selection.valid) model = jeu.call('auto_lineup');
  model = skipMatchTalk(jeu.call('begin_match'), jeu.call);
  assert.ok(model.live, 'direct ouvert');
  model = skipMatchTalk(jeu.call('delegate'), jeu.call);
  model = skipMatchTalk(jeu.call('finish_round'), jeu.call);
  assert.ok(!model.live, 'match validé');
  return jeu.regler(model);
}

test('Amical joué : arrêt, rencontre du jour, direct, validation à part, jour suivant, reprise avant match', { timeout: 1800000 }, () => {
  racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-amicaux-direct-'));
  const partie = path.join(racine, 'partie');
  let jeu = A.ouvrir(partie);
  try {
    let model = jeu.call('new_career', { mode: 'world-champ', club: 9, start: 'premiers-clubs', detailedLeagues: [] });
    assert.ok(model.meta.calendarCadence, 'calendrier jour par jour');
    model = settleClubMeetings(model, jeu.call);
    model = jeu.regler(jeu.call('reprise_decide', { decision: 'amicaux', option: 'equilibre' }));
    const [premier, , troisieme] = amicaux(jeu).matchs;

    model = jusquAuMatch(jeu, model, '2026-08-01');
    assert.equal(model.meta.calendarCadence.matchReady, true);
    assert.equal(model.next.competitionId, 'amical');
    assert.deepEqual(model.next.pair, [9, premier.adv]);
    assert.equal(model.next.kickoffLocal, model.amicaux.find(a => a.date === model.next.date).kickoffLocal, 'même heure que celle annoncée les semaines d’avant');
    assert.ok(model.next.meteo, 'météo annoncée pour l’amical');
    assert.equal(amicaux(jeu).matchs[0].r, null, 'pas disputé sans le manager');
    const refus = continuer(jeu, model);
    assert.equal(refus.ok, false);
    assert.match(refus.error, /amical/u);

    const avant = officiel(jeu), bilans = saison(jeu);
    if (!model.selection.valid) model = jeu.call('auto_lineup');
    model = skipMatchTalk(jeu.call('begin_match'), jeu.call);
    assert.equal(model.live ? model.meta.calendarToday : null, '2026-08-01', 'l’avant-saison continue');
    for (let i = 0; i < 3; i++) model = jeu.call('tick', { steps: 10 });
    // Arrêt forcé en plein match : reprise avant le coup d'envoi.
    const coupure = path.join(racine, 'coupure');
    A.couper(partie, coupure);
    const repris = A.ouvrir(coupure);
    try {
      const m = repris.call('snapshot');
      assert.ok(!m.live, 'aucun direct repris');
      assert.equal(m.meta.calendarToday, '2026-08-01');
      assert.equal(m.meta.calendarCadence.matchReady, true, 'le match attend de nouveau');
      assert.equal(m.next.competitionId, 'amical');
    } finally { repris.bridge.close(); }

    model = skipMatchTalk(jeu.call('delegate'), jeu.call);
    model = jeu.regler(skipMatchTalk(jeu.call('finish_round'), jeu.call));
    assert.ok(!model.live);
    const r = amicaux(jeu).matchs[0].r;
    assert.ok(r && r.nous + r.eux > 0, 'résultat enregistré');
    assert.deepEqual(officiel(jeu), avant, 'ni résultat officiel, ni classement, ni moral, ni statistiques, ni presse');
    assert.deepEqual(saison(jeu), bilans, 'ni statistiques de saison, ni temps de jeu promis, ni confrontations');
    assert.equal(A.lire(jeu, 'S.matchNotes?.dernier?.comp??null'), 'amical', 'les notes de l’après-match restent lisibles');
    assert.ok(amicaux(jeu).joueurs.length >= 15);
    assert.ok(A.lire(jeu, 'S.news').some(x => x.startsWith('Match amical 1/3 : ')), 'courrier');
    assert.equal(model.meta.calendarCadence.matchReady, false);

    // « Jour suivant » le jour du deuxième amical : confié au staff.
    model = jusquAuMatch(jeu, model, '2026-08-15');
    assert.equal(model.next.competitionId, 'amical');
    model = jeu.regler(jeu.call('advance_day', { fromDate: '2026-08-15' }));
    assert.ok(amicaux(jeu).matchs[1].r, 'disputé par le staff');

    // Troisième amical, calendrier de la saison ouvert.
    model = jusquAuMatch(jeu, model, '2026-08-29');
    assert.equal(model.next.competitionId, 'amical');
    assert.deepEqual(model.next.pair, [9, troisieme.adv]);
    const veille = officiel(jeu);
    model = jouer(jeu, model);
    assert.ok(amicaux(jeu).matchs[2].r);
    assert.deepEqual(officiel(jeu).slice(0, 3), veille.slice(0, 3));
    model = jeu.regler(jeu.call('advance_day', { fromDate: model.meta.calendarToday }));
    assert.equal(model.next?.competitionId === 'amical', false, 'le championnat reprend sa place');
    // Match officiel joué et validé : il n'est plus annoncé comme prochain match.
    const jour = '2026-09-05';
    model = jusquAuMatch(jeu, model, jour);
    assert.equal(model.next.date ?? jour, jour);
    model = jouer(jeu, model);
    assert.equal(model.next, null, 'le match joué n’est plus le prochain');
  } finally { jeu.bridge.close(); }
  // Sauvegarde relue : validée à l'identique.
  jeu = A.ouvrir(partie);
  try { assert.ok(jeu.call('snapshot').meta.calendarToday >= '2026-08-30'); }
  finally { jeu.bridge.close(); }
});

test('Dès la saison 2 : l’été est vécu à partir de la reprise, l’amical se joue, le calendrier s’ouvre', { timeout: 1800000 }, () => {
  const jeu = A.ouvrir(path.join(racine, 'saison2'));
  try {
    let model = jeu.call('new_career', { mode: 'world-champ', club: 9, start: 'premiers-clubs', detailedLeagues: [] });
    model = jeu.regler(settleClubMeetings(model, jeu.call));
    cloreSaison(code => jeu.bridge.vm.run(code));
    jeu.bridge.vm.run('save()');
    // Bascule par le moteur, sans vivre les journées d'intersaison des sélections (plusieurs minutes de calcul).
    jeu.bridge.vm.run('advanceSeason();save()');
    model = jeu.call('snapshot');
    assert.equal(model.meta.season, 2);
    assert.ok(model.meta.preseason, 'été vécu');
    assert.ok(model.meta.preseason.today < model.meta.preseason.opening);
    model = jeu.regler(model);
    if (A.lire(jeu, 'S.reprise.program') === null) model = jeu.regler(jeu.call('reprise_decide', { decision: 'amicaux', option: 'equilibre' }));
    const b = amicaux(jeu), date = b.matchs[0].date;
    assert.ok(date >= model.meta.calendarToday && b.matchs.every(m => m.r === null), 'rien disputé d’un bond');
    model = jusquAuMatch(jeu, model, date);
    assert.equal(model.next.competitionId, 'amical');
    model = jouer(jeu, model);
    assert.ok(amicaux(jeu).matchs[0].r);
    const opening = model.meta.preseason?.opening;
    for (let i = 0; i < 60 && model.meta.preseason; i++) model = jeu.regler(jeu.call('advance_day', { fromDate: model.meta.calendarToday }));
    assert.equal(model.meta.calendarToday, opening, 'calendrier ouvert');
    assert.ok(A.lire(jeu, 'S.reprise.plan!==null&&S.reprise.season===S.season'), 'plan de la saison figé à l’ouverture');
  } finally { jeu.bridge.close(); }
});
