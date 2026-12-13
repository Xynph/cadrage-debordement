'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

test('Club 11, saison 139 sans Crabos : la coupe laisse le prodige dans les dossiers proposés', t => {
  const jeu = ouvrir({ hebdomadaire: true, rapide: true, testVm: true });
  t.after(() => jeu.fermer());
  creer(jeu, 11);

  const resultat = JSON.parse(jeu.bridge.vm.run(`JSON.stringify((() => {
    const state = {
      ...S, season: 139, aiRoster: { ...S.aiRoster, academies: [] },
      development: { ...S.development, academy: S.development.academy.filter(p => p.age >= 18) },
    };
    CDNativeAcademyGroups.afterSeason(state, state.club);
    const dossiers = CDNativeAcademyGroups.intakeProject(state).players;
    const families = new Set(dossiers.map(p => FAMILIES[POS.indexOf(p.pos)]));
    return { nombre: dossiers.length, famillesManquantes: [...new Set(FAMILIES)].filter(f => !families.has(f)),
      prodiges: dossiers.filter(p => p.prodigy).map(p => [p.id, p.age]) };
  })())`));

  assert.equal(resultat.nombre, 20);
  assert.deepEqual(resultat.famillesManquantes, []);
  assert.deepEqual(resultat.prodiges, [['youth-11-139-70019', 15]], 'le prodige reste proposé au manager');
});
