'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const Monde = require('./helpers/carriere-monde.cjs');
const installerHorloge = require('./helpers/horloge-continuer.cjs');

for (const msParJour of [1, 1.3]) {
  test(`Continuer : budget de 1 ms, journée de ${msParJour} ms`, () => {
    const jeu = Monde.ouvrir({ deferredCommits: true });
    try {
      const model = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'premiers-clubs' }));
      const fromDate = model.meta.calendarToday;
      assert.equal(fromDate, '2026-07-13');
      assert.equal(model.meta.calendarCadence?.preseason, true);
      assert.equal(model.clubLife.clubMeetings.scene, null, 'rendez-vous de création déjà réglés');
      assert.ok(model.meta.continuePlan?.date > '2026-07-14', 'pas d’arrêt prévu le 14 juillet');

      const retablir = installerHorloge(msParJour);
      let tranche;
      try {
        tranche = jeu.brut('advance_until_event', { fromDate, budgetMs: 1, partial: true, maxDays: 2 });
      } finally { retablir(); }

      assert.equal(tranche.ok, true, tranche.error);
      assert.equal(tranche.model === null, true, 'réponse partielle attendue, arrêt reçu : ' + tranche.model?.meta.advanceUntilEvent?.stop.kind);
      assert.equal(tranche.progress?.today, '2026-07-14', 'la tranche rend la main dès le premier jour');
      assert.equal(tranche.progress?.days, 1);
    } finally { jeu.fermer(); }
  });
}
