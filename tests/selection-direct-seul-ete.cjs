'use strict';
// Sélectionneur sans club (22/12/2026, marque `directSelectionSeul`) : la tournée d'été se dirige aussi en direct, alors que la
// saison des clubs est close (S.phase « ended », seul le calendrier de la sélection avance). Matchs d'avant confiés au staff.
if (!process.execArgv.some(a => a.startsWith('--max-old-space-size'))) {
  const r = require('node:child_process').spawnSync(process.execPath, ['--max-old-space-size=4096', ...process.execArgv, __filename, ...process.argv.slice(2)], { stdio: 'inherit' });
  process.exit(r.status ?? 1);
}
const assert = require('node:assert/strict');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const { lire } = require('./helpers/feuille-selection-commun.cjs');

test('tournée d’été dirigée en direct, saison des clubs close', { timeout: 2400000 }, () => {
  const jeu = M.ouvrir({ testVm: true, simulation: true, directSelectionSeul: true });
  try {
    let model = jeu.regler(jeu.call('new_career', { mode: 'world-champ', nationalRole: 'nation', nation: 'ENG' }));
    model = jeu.call('national_set_feuille_mode', { mode: 'vides' });
    const close = () => lire(jeu, 'S.phase') === 'ended';
    for (let n = 0; n < 400 && !(close() && model.international.currentManagedFixture); n++) {
      const match = model.international.currentManagedFixture, fromDate = model.meta.calendarToday;
      model = jeu.regler(match ? jeu.call('national_play_match', { fromDate, fixtureId: match.id }) : jeu.call('advance_until_event', { fromDate }));
    }
    const match = model.international.currentManagedFixture, jour = model.meta.calendarToday;
    assert.ok(close() && match, 'match d’été atteint (' + jour + ')');
    assert.equal(model.next?.international?.fixtureId, match.id, 'rencontre du jour');
    assert.equal(model.meta.calendarCadence.matchReady, true);
    model = jeu.call('begin_match');
    model = jeu.call('tick', { steps: 10 });
    assert.ok(model.live.minute > 0, 'direct ouvert');
    assert.equal(jeu.brut('next_season').ok, false, 'pas de nouvelle saison pendant le direct');
    model = jeu.call('delegate');
    assert.ok(model.live.finished);
    model = jeu.regler(jeu.call('finish_round'));
    assert.ok(!model.live && model.next === null);
    assert.ok(Object.values(lire(jeu, 'S.national.career.results')).some(annee => annee?.[match.id]), 'résultat écrit');
    model = jeu.call('advance_until_event', { fromDate: jour });
    assert.ok(model.meta.calendarToday > jour, 'le calendrier repart');
  } finally { jeu.fermer(); }
});
