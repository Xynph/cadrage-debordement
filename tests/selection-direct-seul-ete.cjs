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
const { terminerCalendrier } = require('./helpers/calendrier-monde-synthetique.cjs');

test('tournée d’été dirigée en direct, saison des clubs close', { timeout: 600000 }, () => {
  const jeu = M.ouvrir({ testVm: true, simulation: true, directSelectionSeul: true });
  try {
    let model = jeu.regler(jeu.call('new_career', { mode: 'world-champ', nationalRole: 'nation', nation: 'ENG' }));
    model = jeu.call('national_set_feuille_mode', { mode: 'vides' });
    const aJouer = () => model.international.editions.flatMap(e => e.fixtures)
      .filter(f => !f.result && [f.homeId, f.awayId].includes('ENG')).sort((a, b) => a.date.localeCompare(b.date))[0];
    // Matchs de juillet d'avant l'ouverture confiés au staff : l'avant-saison ne doit plus rien attendre de la sélection.
    const ouverture = model.meta.calendarToday.slice(0, 4) + '-08-01';
    for (let n = 0; n < 40 && aJouer().date < ouverture; n++) {
      const du = model.international.currentManagedFixture, fromDate = model.meta.calendarToday;
      model = jeu.regler(du && du.date === fromDate ? jeu.call('national_play_match', { fromDate, fixtureId: du.id }) : jeu.call('advance_until_event', { fromDate }));
    }
    const match = aJouer();
    assert.ok(match && match.date >= ouverture, 'prochain match de la sélection après l’ouverture (' + match?.date + ')');
    // Saison des clubs close d'un coup (helper des récaps), puis sélection datée du jour de son match : dans une carrière
    // jouée, le match d'été tombe avant ou après la clôture selon le calendrier (sonde du 22/12/2026 : le 03/07, clôture le 05/07).
    terminerCalendrier(jeu.bridge.vm);
    jeu.bridge.vm.run(`S.national.career.date=${JSON.stringify(match.date)}`);
    model = jeu.call('snapshot');
    const jour = model.meta.calendarToday;
    assert.equal(lire(jeu, 'S.phase'), 'ended', 'saison des clubs close');
    assert.equal(model.international.currentManagedFixture?.id, match.id, 'match d’été du jour (' + jour + ')');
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
