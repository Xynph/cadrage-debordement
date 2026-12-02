'use strict';
// Intersaison (phase 'ended') avec carrière internationale : « Continuer » avance d'événement en événement jusqu'à
// l'ouverture (défaut du 02/12/2026 : un jour par clic avec « La saison est terminée. », 42 appuis), et un
// sélectionneur sans club ne reçoit plus le récap de son ancien club. Contrôle rapide, sans carrière jouée :
// signaux et récap évalués dans un contexte factice. Le parcours complet est dans reprise-selectionneur-seul.cjs.
const assert = require('node:assert/strict');
const vm = require('node:vm');
const { test } = require('node:test');
const C = require('../native/engine/continuer.cjs');
const recapFactory = require('../native/engine/season-recap.cjs');

// Saison close le 05/07 (date du monde figée), calendrier de la sélection à `jour`, ouverture le 16/08.
function signal(jour, { phase = 'ended', national = true } = {}) {
  const S = { phase, club: 0, clubs: [{ players: [], name: 'Club' }], worldMode: { day: 0, fixtures: [] }, round: 0, season: 1,
    ...(national ? { national: { career: { date: jour }, role: { club: false, nation: 'JPN' } } } : {}) };
  const ctx = vm.createContext({ S,
    nativeDailyStatus: () => ({ day: 0, matchReady: false, canAdvance: S.phase !== 'ended' }),
    nativeSystems: { domain: () => ({ requiresConference: () => false, stops: () => [], shortage: () => null }) },
    CDWorldCareer: { active: () => true, calendarToday: () => '2027-07-05', nextOpening: () => '2027-08-16',
      leagueId: () => 'ligue', rows: () => [] } });
  return JSON.parse(JSON.stringify(vm.runInContext(C.SIGNAL_SOURCE, ctx)));
}

test('intersaison : la date est celle de la sélection et le jour suivant est autorisé avant l’ouverture', () => {
  const s = signal('2027-07-10');
  assert.equal(s.today, '2027-07-10');
  assert.equal(s.ended, false);
  assert.equal(s.canAdvance, true);
  const o = C.validate({ fromDate: '2027-07-10' });
  assert.equal(C.detect(s, signal('2027-07-11'), o), null, 'un jour d’intersaison sans événement n’arrête pas');
});

test('intersaison : à l’ouverture, « Continuer » s’arrête', () => {
  const s = signal('2027-08-16');
  assert.equal(s.today, '2027-08-16');
  assert.equal(s.ended, true);
  assert.equal(s.canAdvance, false);
  assert.equal(C.detect(signal('2027-08-15'), s, C.validate({ fromDate: '2027-08-15' })).kind, 'blocage');
});

test('sans carrière internationale, ou en saison : signaux inchangés', () => {
  const sans = signal('2027-07-10', { national: false });
  assert.deepEqual([sans.today, sans.ended, sans.canAdvance], ['2027-07-05', true, false]);
  const saison = signal('2027-07-10', { phase: 'league' });
  assert.deepEqual([saison.today, saison.ended, saison.canAdvance], ['2027-07-05', false, true]);
});

test('sélectionneur sans club : aucun récap de saison', () => {
  const ctx = vm.createContext({ S: { phase: 'ended', live: null, club: 0, clubs: [{ players: [] }], season: 1, history: [],
    national: { role: { club: false, nation: 'JPN' } } } });
  const recap = vm.runInContext('(' + recapFactory.toString() + ')()', ctx);
  assert.equal(recap.project({}, () => ({})), null);
});
