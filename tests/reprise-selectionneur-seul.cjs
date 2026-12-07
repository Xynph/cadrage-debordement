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
// Découpage (03/12/2026) : ce fichier garde la reproduction, la graine 4242 (avec l'intersaison) et le mandat double ;
// graines 77 et 901 : reprise-selectionneur-seul-77.cjs et -901.cjs. Corps commun : tests/helpers/.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrirSelectionneur, controler, anneeComplete, M } = require('./helpers/reprise-selectionneur-seul.cjs');

test('sélectionneur seul : jamais de décision « La reprise » au 20/07 ni au stage', () => {
  const { jeu, nation } = ouvrirSelectionneur(4242, 0);
  try {
    let model = jeu.call('snapshot');
    for (const jour of ['2026-07-13', '2026-07-20', '2026-07-27']) {
      // Avance jusqu'à la date, un arrêt après l'autre ; chaque arrêt doit être possible.
      for (let n = 0; n < 20 && model.meta.calendarToday < jour; n++) {
        // Nommé avant le 17/08, le sélectionneur joue les matchs d'été de sa sélection (lot B, 07/12/2026) : le jour du
        // match, il le joue (comme anneeComplete), sinon « Continuer ».
        const match = model.international.currentManagedFixture;
        const matchDuJour = !!match && match.date === model.meta.calendarToday;
        controler(model, nation + ' ' + model.meta.calendarToday, matchDuJour);
        const r = matchDuJour
          ? jeu.brut('national_play_match', { fromDate: match.date, fixtureId: match.id })
          : jeu.brut('advance_until_event', { fromDate: model.meta.calendarToday });
        assert.equal(r.ok, true, nation + ' ' + model.meta.calendarToday + ' : ' + r.error);
        model = r.model;
        assert.notEqual(model.meta.advanceUntilEvent?.stop?.kind, 'decision', nation + ' : arrêt « Décision attendue » pour un sélectionneur seul');
      }
    }
    assert.ok(model.meta.calendarToday >= '2026-07-27', 'le calendrier a dépassé le 27/07 (' + model.meta.calendarToday + ')');
  } finally { jeu.fermer(); }
});

anneeComplete(4242, 0);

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
