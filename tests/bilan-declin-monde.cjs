'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

test('Le demi de mêlée conserve sa note de fin de saison et reprend au niveau prévu', () => {
  const jeu = ouvrir({ hebdomadaire: true, rapide: true, testVm: true });
  try {
    creer(jeu);
    // Courbe d'âge d'avant la piste D (22/12/2026) : ce test porte sur le Bilan et la reprise, pas sur la courbe.
    jeu.bridge.vm.run('globalThis.nativeAncienCourbeAge = true;');
    const id = jeu.bridge.vm.run(`(() => {
      const demi = S.clubs.flatMap(c => c.players).find(p => p.worldRatingsVersion === 1 && p.gameplayPosition === 'Demi de mêlée');
      Object.assign(demi, { age: 36, rating: 80, skillBase: 80 });
      demi.attributesV2 = Object.fromEntries(Object.keys(demi.attributesV2).map(k => [k, 80]));
      demi.skills = lnrProjectV12(demi);
      Object.assign(demi.dev, { potential: 80, seasonStart: 80, xp: 0, minutes: 0, appearances: 0, etale: { s: S.season, t: 0 } });
      return demi.id;
    })()`);
    const bilans = JSON.parse(jeu.bridge.vm.run(`JSON.stringify((() => {
      pendingSave = parseSaveDocument(JSON.stringify(createSaveDocument()));
      if (!confirmSaveImport()) throw Error('Reprise Monde impossible');
      const demi = S.clubs.flatMap(c => c.players).find(p => p.id === ${JSON.stringify(id)});
      const sansReservoir = JSON.parse(JSON.stringify(demi));
      delete sansReservoir.dev.etale;
      const sansCroissance = JSON.parse(JSON.stringify(sansReservoir));
      sansReservoir.dev.inSeasonGrowthSeason = S.season;
      return [demi, sansReservoir, sansCroissance].map(p => {
        ageDevelopmentPlayer(p);
        const { age, start, end } = p.dev.history.at(-1);
        return { age, start, end, reprise: p.dev.seasonStart, niveau: p.rating };
      });
    })())`));
    const attendu = { age: 36, start: 80, end: 80, reprise: 79, niveau: 79 };
    assert.deepEqual(bilans, [attendu, attendu, attendu]);
  } finally {
    jeu.fermer();
  }
});
