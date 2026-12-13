'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

test('La génération plafonnée conserve le prodige tiré parmi tous les candidats', t => {
  const jeu = ouvrir({ hebdomadaire: true, rapide: true, testVm: true });
  t.after(() => jeu.fermer());
  creer(jeu, 71);

  const { candidates, missing } = JSON.parse(jeu.bridge.vm.run(`JSON.stringify((() => {
    const state = {
      ...S, season: 3, aiRoster: { ...S.aiRoster, academies: [] },
      development: { ...S.development, academy: S.development.academy.filter(player => player.age >= 18) },
    };
    CDNativeAcademyGroups.afterSeason(state, state.club);
    const candidates = CDNativeAcademyGroups.intakeProject(state).players;
    const covered = new Set(candidates.map(player => FAMILIES[POS.indexOf(player.pos)]));
    return { candidates, missing: [...new Set(FAMILIES)].filter(family => !covered.has(family)) };
  })())`));

  assert.equal(candidates.length, 20);
  assert.deepEqual(missing, [], 'la coupe conserve une piste par famille sans Crabos');
  // Ce club et cette saison ont 21 candidats avant la coupe, avec le tirage du prodige au 16e dossier.
  assert.deepEqual(candidates.filter(player => player.prodigy).map(player => [player.id, player.age]), [
    ['youth-71-3-70015', 15],
  ]);
});
