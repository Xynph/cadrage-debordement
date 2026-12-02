'use strict';
// Sélectionneur seul (mandat « nation », aucun club) : « Continuer » ne doit jamais nommer ni imposer « La reprise »
// (décisions de préparation du club : amicaux, stage), et la carrière ne reste jamais bloquée (cas du 01/12/2026 :
// bloquée au 20/07 sur « La reprise → », écran fermé au sélectionneur seul).
//   1. Reproduction : carrière Monde débutée au club à la reprise (13/07), poste de sélectionneur pris aussitôt ;
//      le moteur ne doit signaler aucune décision due (meta.decisionsDue, clubLife.reprise.due), ni de prochain arrêt
//      « reprise » ou « décision », ni d'élément « À noter » de préparation de club.
//   2. Une année complète sur plusieurs nations et plusieurs graines : chaque jour d'avance est autorisé ; les matchs
//      de sélection du jour sont joués (national_play_match), jamais un arrêt qui ne mène nulle part.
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

function annee(seed, rang) {
  const { jeu, model: depart, nation } = ouvrirSelectionneur(seed, rang);
  try {
    let model = depart;
    for (let n = 0; n < 400 && model.meta.calendarToday < FIN; n++) {
      const ou = nation + '/' + seed + ' ' + model.meta.calendarToday;
      const match = model.international.currentManagedFixture;
      controler(model, ou, !!match && match.date === model.meta.calendarToday);
      const r = match && match.date === model.meta.calendarToday
        ? jeu.brut('national_play_match', { fromDate: match.date, fixtureId: match.id })
        : jeu.brut('advance_until_event', { fromDate: model.meta.calendarToday });
      assert.equal(r.ok, true, ou + ' : ' + r.error);
      model = r.model;
    }
    assert.ok(model.meta.calendarToday >= FIN, nation + '/' + seed + ' : année non terminée (' + model.meta.calendarToday + ')');
  } finally { jeu.fermer(); }
}

// Trois nations différentes (premier, deuxième et troisième poste libre) sur trois graines, une année complète.
for (const [seed, rang] of [[4242, 0], [77, 1], [901, 2]]) {
  test('sélectionneur seul : une année complète sans blocage (graine ' + seed + ', poste libre n° ' + (rang + 1) + ')', () => annee(seed, rang));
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
