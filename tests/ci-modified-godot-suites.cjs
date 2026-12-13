'use strict';
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { modifiedSuites, touchesGodot } = require('../ci/test-coverage.cjs');
const { allTestFiles, suitesForShard } = require('../ci/shard-tests.cjs');
const { GODOT_SHARD_COUNT } = require('../ci/ci-jobs.cjs');

const changement = (file, status = 'M') => ({ file: 'tests/' + file, status });
const recettes = [
  ['godot-continuer.gd', 'godot-continuer.cjs'],
  ['godot-bulle-bouton-rouge.gd', 'godot-continuer.cjs'],
  ['godot-match-temps-forts.gd', 'godot-match-temps-forts.cjs'],
  ['godot-match-temps-forts.gd', 'godot-match-grands-moments.cjs'],
  ['godot-delegue-composition.gd', 'godot-delegue-composition.cjs'],
  ['godot-regen-bank-v2.gd', 'godot-regen-bank-v2.cjs'],
  ['godot-regen-portraits.gd', 'godot-regen-portraits.cjs'],
  ['godot-confrontations-directes.gd', 'godot-confrontations-directes.cjs'],
  ['small-window-contracts.gd', 'small-window-contracts.cjs']
];

test('chaque script Godot retouché désigne ses lanceurs, même sans CJS modifié', () => {
  const manquantes = recettes.filter(([script, lanceur]) =>
    !modifiedSuites([[changement(script)]]).includes('tests/' + lanceur));
  assert.deepEqual(manquantes, []);
  assert.equal(touchesGodot('tests/small-window-contracts.gd'), true);
});

test('la CI rapide répartit les lanceurs des GDScripts et préserve la sélection CJS', t => {
  const diffs = [[...recettes.map(([script]) => changement(script)), changement('offline.cjs')],
    [changement('offline.cjs'), changement('harness.cjs'), changement('godot-agenda-calendrier.gd', 'D')]];
  const selection = modifiedSuites(diffs);
  assert.equal(selection.filter(f => f === 'tests/offline.cjs').length, 1);
  assert.ok(!selection.includes('tests/harness.cjs'));
  assert.ok(!selection.includes('tests/godot-agenda-calendrier.cjs'));
  const avant = ['CD_RAPIDE', 'CD_RAPIDE_TESTS'].map(cle => [cle, process.env[cle]]);
  t.after(() => {
    for (const [cle, valeur] of avant) if (valeur === undefined) delete process.env[cle]; else process.env[cle] = valeur;
  });
  process.env.CD_RAPIDE = '1';
  process.env.CD_RAPIDE_TESTS = selection.join(' ');
  const suites = allTestFiles();
  const plan = Array.from({ length: GODOT_SHARD_COUNT }, (_, i) => suitesForShard(i + 1, 'godot', GODOT_SHARD_COUNT, suites)).flat();
  const manquantes = [...new Set(recettes.map(([, lanceur]) => 'tests/' + lanceur))].filter(f => !plan.includes(f));
  assert.deepEqual(manquantes, []);
});
