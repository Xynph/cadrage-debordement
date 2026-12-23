'use strict';
// Sélectionneur sans club (22/12/2026) : aucun dilemme de gestion du club de fond ne lui est soumis ni ne retient le temps
// (« Le protégé du mécène » bloquait l'Angleterre au 17/08). Carrière d'avant (sans `S.national.annonce`) : inchangée.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');

function parcourir(annonceListe) {
  const jeu = M.ouvrir({ testVm: true, simulation: true, dilemmes: true, imprevus: true, annonceListe });
  try {
    let model = jeu.regler(jeu.call('new_career', { mode: 'world-champ', nationalRole: 'nation', nation: 'ENG' }));
    model = jeu.call('national_set_feuille_mode', { mode: 'vides' });
    jeu.bridge.vm.run('CDDilemmes.REGLES.plafonds.probaParJour=1');
    const ouvert = () => jeu.bridge.vm.run('(S.dilemmes?.dossiers||[]).length');
    for (let n = 0; n < 60 && model.meta.calendarToday < '2026-08-24' && !ouvert(); n++) {
      const match = model.international.currentManagedFixture, fromDate = model.meta.calendarToday;
      model = match ? jeu.call('national_play_match', { fromDate, fixtureId: match.id }) : jeu.call('advance_day', { fromDate });
    }
    return { dossiers: ouvert(), jour: model.meta.calendarToday, bloc: model.clubLife?.dilemmes ?? null,
      imprevus: model.clubLife?.imprevus ?? null, version: jeu.bridge.vm.run('S.dilemmesVersion') };
  } finally { jeu.fermer(); }
}

test('sélectionneur sans club : le temps passe sans dilemme ni imprévu de club', { timeout: 900000 }, () => {
  const r = parcourir(true);
  assert.equal(r.version, 1, 'dilemmes actifs dans cette carrière');
  assert.ok(r.jour >= '2026-08-24', 'jamais retenu (' + r.jour + ')');
  assert.deepEqual([r.dossiers, r.bloc, r.imprevus], [0, null, null]);
});

test('carrière d’avant : le dilemme s’ouvre toujours, à l’identique', { timeout: 900000 }, () => {
  assert.equal(parcourir(false).dossiers, 1);
});
