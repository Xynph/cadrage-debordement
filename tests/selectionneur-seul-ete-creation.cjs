'use strict';
// Sélectionneur seul (mandat « nation », aucun club) créé d'emblée : la carrière commence le 13/07/2026, comme celle d'un
// club, et SA sélection joue les matchs d'été (décision de Léo, 05/12/2026 : « il les joue »).
//   1. Départ au 13/07 : date du jeu et date des sélections égales ; les rencontres du 04/07 et du 11/07 d'ENG sont tirées
//      (historique), celle du 18/07 attend son tour.
//   2. « Continuer » s'arrête le 18/07 sur le courrier du jour de match ; la feuille se confie au staff, le match se joue :
//      résultat enregistré, apparitions des joueurs.
//   3. Réouverture de la partie au 15/07 : même date, même mandat, même suite.
//   4. Ouverture du calendrier (17/08) : plus d'avant-saison, les deux dates restent égales ; une ouverture forcée avant
//      d'avoir joué le match du 18/07 est refusée.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');

const FIXTURES = model => model.international.editions.flatMap(edition => edition.fixtures || []);
const ENG = fixture => fixture.homeId === 'ENG' || fixture.awayId === 'ENG';
const ouverture = (dataDir, extra = {}) => M.ouvrir({ seed: 4242, testVm: true, dataDir, ...extra });
const date = jeu => jeu.bridge.vm.run('S.national.career.date');
const marqueur = jeu => jeu.bridge.vm.run('S.preseason?S.preseason.calendrierInternational??null:"absent"');

function avancer(jeu, model, jusque) {
  for (let n = 0; n < 40 && model.meta.calendarToday < jusque; n++) {
    const r = jeu.brut('advance_day', { fromDate: model.meta.calendarToday });
    assert.equal(r.ok, true, model.meta.calendarToday + ' : ' + r.error);
    model = r.model;
  }
  return model;
}

test('sélectionneur seul : départ le 13/07, match d’ENG le 18/07 joué, réouverture, ouverture du 17/08', () => {
  const dir = require('node:fs').mkdtempSync(require('node:path').join(require('node:os').tmpdir(), 'rl27-ete-creation-'));
  let jeu = ouverture(dir);
  try {
    let model = jeu.call('new_career', { mode: 'world-champ', nationalRole: 'nation', nation: 'ENG' });
    assert.equal(model.meta.calendarToday, '2026-07-13');
    assert.equal(date(jeu), '2026-07-13', 'les sélections suivent la date du jeu');
    assert.equal(marqueur(jeu), 'avant-saison');
    assert.equal(model.international.role, 'nation');
    const eng = FIXTURES(model).filter(ENG);
    for (const jour of ['2026-07-04', '2026-07-11']) assert.ok(eng.find(f => f.date === jour)?.result, 'ENG ' + jour + ' : tirée à la création');
    const match = eng.find(f => f.date === '2026-07-18');
    assert.ok(match && match.result === null, 'le match d’ENG du 18/07 attend son tour');

    // Réouverture au 15/07.
    model = avancer(jeu, model, '2026-07-15');
    assert.equal(model.meta.calendarToday, '2026-07-15');
    assert.equal(date(jeu), '2026-07-15');
    jeu.call('shutdown');
    jeu.fermer();
    jeu = ouverture(dir);
    model = jeu.call('snapshot');
    assert.equal(model.meta.calendarToday, '2026-07-15', 'réouverture au 15/07');
    assert.equal(date(jeu), '2026-07-15');
    assert.equal(model.international.role, 'nation');

    // Continuer : arrêt le 18/07 sur le jour de match.
    const suite = jeu.brut('advance_until_event', { fromDate: model.meta.calendarToday });
    assert.equal(suite.ok, true, suite.error);
    model = suite.model;
    assert.equal(model.meta.calendarToday, '2026-07-18');
    assert.equal(model.international.currentManagedFixture?.id, match.id);
    assert.equal(model.meta.advanceUntilEvent.stop.kind, 'international', 'arrêt sur le jour de match');
    assert.equal(model.meta.calendarCadence?.canAdvance, false, 'jour de match : pas de jour suivant');
    const refus = jeu.brut('advance_day', { fromDate: '2026-07-18' });
    assert.equal(refus.ok, false, 'on ne saute pas le match du 18/07');
    const avant = jeu.bridge.vm.run('S.national.career.appearances.length');

    // La feuille se confie au staff, puis le match se joue.
    model = jeu.call('national_set_feuille_mode', { mode: 'vides' });
    assert.equal(model.international.feuille.mode, 'vides', 'la feuille se confie au staff dès le 18/07');
    assert.equal(model.international.feuille.complete, true);
    model = jeu.call('national_play_match', { fromDate: '2026-07-18', fixtureId: match.id });
    assert.ok(FIXTURES(model).find(f => f.id === match.id).result, 'résultat du 18/07 enregistré');
    assert.ok(jeu.bridge.vm.run('S.national.career.appearances.length') > avant, 'apparitions des joueurs enregistrées');

    // Jusqu'à l'ouverture du calendrier.
    for (let n = 0; n < 40 && model.meta.calendarToday < '2026-08-17'; n++) {
      const r = jeu.brut('advance_until_event', { fromDate: model.meta.calendarToday });
      assert.equal(r.ok, true, model.meta.calendarToday + ' : ' + r.error);
      model = r.model;
    }
    assert.equal(model.meta.calendarToday, '2026-08-17');
    assert.equal(jeu.bridge.vm.run('S.preseason===undefined'), true, 'avant-saison close');
    assert.equal(date(jeu), '2026-08-17');
  } finally { jeu.fermer(); require('node:fs').rmSync(dir, { recursive: true, force: true }); }
});

test('sélectionneur seul : l’ouverture forcée du calendrier ne saute pas le match du 18/07', () => {
  const jeu = M.ouvrir({ seed: 4242, testVm: true });
  try {
    let model = jeu.call('new_career', { mode: 'world-champ', nationalRole: 'nation', nation: 'ENG' });
    const r = jeu.brut('preseason_advance', { fromDate: model.meta.calendarToday, until: 'saison' });
    assert.equal(r.ok, true, r.error);
    assert.equal(r.model.meta.calendarToday, '2026-07-18', 'l’avance de la saison s’arrête au jour de match');
    assert.equal(jeu.bridge.vm.run('S.national.career.date'), '2026-07-18');
    assert.equal(jeu.bridge.vm.run('S.national.career.date'), jeu.call('snapshot').meta.calendarToday, 'dates toujours égales');
  } finally { jeu.fermer(); }
});
