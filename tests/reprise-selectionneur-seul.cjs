'use strict';
// Sélectionneur seul (mandat « nation », aucun club) : « Continuer » ne doit jamais nommer ni imposer « La reprise »
// (décisions de préparation du club : amicaux, stage), et la carrière ne reste jamais bloquée (cas du 01/12/2026 :
// bloquée au 20/07 sur « La reprise → », écran fermé au sélectionneur seul).
//   1. Reproduction : carrière Monde débutée au club à la reprise (13/07), poste de sélectionneur pris aussitôt ;
//      le moteur ne doit signaler aucune décision due (meta.decisionsDue, clubLife.reprise.due), ni de prochain arrêt
//      « reprise » ou « décision », ni d'élément « À noter » de préparation de club.
//   2. Une année complète sur plusieurs nations et plusieurs graines : chaque jour d'avance est autorisé ; les matchs
//      de sélection du jour sont joués (national_play_match), jamais un arrêt qui ne mène nulle part.
//   3. Intersaison (graine 4242, prolongée jusqu'à l'ouverture) : « Continuer » va d'événement en événement sans arrêt
//      « La saison est terminée. » avant l'ouverture, aucun match de sélection sauté, pas de récap de l'ancien club,
//      puis la nouvelle saison s'ouvre.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');

const FIN = '2027-07-20';

function ouvrirSelectionneur(seed, rang) {
  const jeu = M.ouvrir({ seed });
  let model = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'premiers-clubs' }));
  const libres = model.international.jobs.filter(j => j.status !== 'en_place');
  assert.ok(libres.length > rang, 'au moins ' + (rang + 1) + ' poste(s) de sélectionneur libre(s)');
  const nation = libres[rang].nation;
  model = jeu.call('national_take_job', { role: 'nation', nation, confirmed: true });
  assert.equal(model.international.role, 'nation');
  return { jeu, model, nation };
}

function controler(model, ou, matchDuJour = false) {
  const meta = model.meta;
  assert.deepEqual(meta.decisionsDue || [], [], ou + ' : décision de club due (« La reprise » fermée au sélectionneur seul)');
  assert.deepEqual(model.clubLife?.reprise?.due || [], [], ou + ' : reprise.due non vide');
  assert.ok(!['reprise', 'decision'].includes(meta.continuePlan?.kind), ou + ' : prochain arrêt « ' + meta.continuePlan?.kind + ' » pour un sélectionneur seul');
  // Jour de match de sélection : l'avance attend le match (« Joue ton match international avant de changer de jour »).
  if (!matchDuJour) assert.equal(meta.calendarCadence?.canAdvance, true, ou + ' : avance impossible (' + meta.calendarCadence?.reason + ')');
}

test('sélectionneur seul : jamais de décision « La reprise » au 20/07 ni au stage', () => {
  const { jeu, nation } = ouvrirSelectionneur(4242, 0);
  try {
    let model = jeu.call('snapshot');
    for (const jour of ['2026-07-13', '2026-07-20', '2026-07-27']) {
      // Avance jusqu'à la date, un arrêt après l'autre ; chaque arrêt doit être possible.
      for (let n = 0; n < 20 && model.meta.calendarToday < jour; n++) {
        controler(model, nation + ' ' + model.meta.calendarToday);
        const r = jeu.brut('advance_until_event', { fromDate: model.meta.calendarToday });
        assert.equal(r.ok, true, nation + ' ' + model.meta.calendarToday + ' : ' + r.error);
        model = r.model;
        assert.notEqual(model.meta.advanceUntilEvent?.stop?.kind, 'decision', nation + ' : arrêt « Décision attendue » pour un sélectionneur seul');
      }
    }
    assert.ok(model.meta.calendarToday >= '2026-07-27', 'le calendrier a dépassé le 27/07 (' + model.meta.calendarToday + ')');
  } finally { jeu.fermer(); }
});

function annee(seed, rang, intersaison = false) {
  const { jeu, model: depart, nation } = ouvrirSelectionneur(seed, rang);
  try {
    let model = depart;
    const appuis = [], joues = []; // appuis et matchs depuis la fin de saison (contrôlés par controlerIntersaison)
    for (let n = 0; n < 400 && model.meta.calendarToday < FIN; n++) {
      const ou = nation + '/' + seed + ' ' + model.meta.calendarToday;
      const match = model.international.currentManagedFixture;
      controler(model, ou, !!match && match.date === model.meta.calendarToday);
      const r = match && match.date === model.meta.calendarToday
        ? jeu.brut('national_play_match', { fromDate: match.date, fixtureId: match.id })
        : jeu.brut('advance_until_event', { fromDate: model.meta.calendarToday });
      assert.equal(r.ok, true, ou + ' : ' + r.error);
      noter(appuis, joues, model, r.model, match);
      model = r.model;
    }
    assert.ok(model.meta.calendarToday >= FIN, nation + '/' + seed + ' : année non terminée (' + model.meta.calendarToday + ')');
    if (intersaison) controlerIntersaison(jeu, model, nation, appuis, joues);
  } finally { jeu.fermer(); }
}

// Un appui sur « Continuer » (ou un match) fait en intersaison.
function noter(appuis, joues, avant, apres, match) {
  if (apres.meta.phase !== 'ended') return;
  if (match && match.date === avant.meta.calendarToday) { joues.push(match.date); return; }
  const a = apres.meta.advanceUntilEvent;
  appuis.push({ de: avant.meta.calendarToday, a: apres.meta.calendarToday, jours: a.days, kind: a.stop?.kind, detail: a.stop?.detail });
}

function controlerIntersaison(jeu, depart, nation, appuis, joues) {
  let model = depart;
  assert.equal(model.meta.phase, 'ended', nation + ' : saison close attendue après le ' + FIN);
  const attendus = [];
  for (let n = 0; n < 90 && !model.meta.canAdvanceSeason; n++) {
    const today = model.meta.calendarToday, match = model.international.currentManagedFixture;
    const jour = !!match && match.date === today;
    if (jour) attendus.push(today);
    const r = jour ? jeu.brut('national_play_match', { fromDate: today, fixtureId: match.id })
      : jeu.brut('advance_until_event', { fromDate: today });
    assert.equal(r.ok, true, nation + ' ' + today + ' : ' + r.error);
    noter(appuis, joues, model, r.model, match);
    model = r.model;
  }
  assert.equal(model.meta.canAdvanceSeason, true, nation + ' : ouverture non atteinte (' + model.meta.calendarToday + ')');
  const ouverture = model.meta.calendarToday;
  const detail = nation + ' : ' + JSON.stringify(appuis);
  // L'appui qui clôt la saison (arrivée en phase 'ended') est compris : au plus 15 appuis, contre 43 avant.
  assert.ok(appuis.length <= 15, 'trop d’appuis en intersaison (' + appuis.length + ') ' + detail);
  for (const [i, p] of appuis.entries()) {
    assert.ok(p.jours > 0 ? p.a > p.de : p.a === p.de, 'la date n’avance pas strictement ' + JSON.stringify(p));
    if (i) assert.ok(p.de >= appuis[i - 1].a, 'la date recule ' + detail);
    if (p.a < ouverture)assert.notEqual(p.kind, 'blocage', 'arrêt « Avance impossible » avant l’ouverture ' + JSON.stringify(p));
  }
  assert.ok(attendus.length && attendus.every(date => joues.includes(date)), nation + ' : match de sélection sauté ' + JSON.stringify({ attendus, joues }));
  assert.equal(model.seasonRecap ?? null, null, nation + ' : récap de l’ancien club montré à un sélectionneur sans club (' + model.seasonRecap?.club?.name + ')');
  const suite = jeu.brut('next_season', { confirmed: true });
  assert.equal(suite.ok, true, nation + ' : ' + suite.error);
  assert.equal(suite.model.meta.canAdvanceSeason, false);
  assert.equal(suite.model.international.role, 'nation');
}

// Trois nations différentes (premier, deuxième et troisième poste libre) sur trois graines, une année complète.
for (const [seed, rang] of [[4242, 0], [77, 1], [901, 2]]) {
  test('sélectionneur seul : une année complète sans blocage (graine ' + seed + ', poste libre n° ' + (rang + 1) + ')', () => annee(seed, rang, seed === 4242));
}

test('club et sélection (mandat double) : le club garde ses décisions de reprise', () => {
  const jeu = M.ouvrir({ seed: 4242 });
  try {
    let model = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'premiers-clubs' }));
    const nation = model.international.jobs.find(j => j.status !== 'en_place').nation;
    model = jeu.call('national_take_job', { role: 'dual', nation, confirmed: true });
    assert.equal(model.international.role, 'dual');
    for (let n = 0; n < 20 && model.meta.calendarToday < '2026-07-20'; n++) {
      const r = jeu.brut('advance_until_event', { fromDate: model.meta.calendarToday });
      assert.equal(r.ok, true, r.error);
      model = r.model;
    }
    assert.equal(model.meta.calendarToday, '2026-07-20');
    assert.deepEqual(model.meta.decisionsDue, ['amicaux'], 'le programme des amicaux est attendu au 20/07');
    assert.ok(model.clubLife.reprise.due.includes('amicaux'));
  } finally { jeu.fermer(); }
});
