'use strict';
// PR en couverture allégée et mode rapide : LOTS_ALLEGES lots « Suites » remplis, les autres vides et sautés par tests.yml
// (22/12/2026). Mêmes suites qu'avant, une seule fois ; jamais une suite dans un lot dont les étapes sont sautées ; couverture
// complète (PR moteur, push de main, batterie de nuit) : 23 lots, plan inchangé.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { SHARD_COUNT, LOTS_ALLEGES, RAPIDE_MAX_S } = require('../ci/ci-jobs.cjs');
const shard = require('../ci/shard-tests.cjs');
const { suitesForCoverage } = require('../ci/test-coverage.cjs');

const avant = ['CD_RAPIDE', 'CD_RAPIDE_TESTS'].map(cle => [cle, process.env[cle]]);
const lots = coverage => Array.from({ length: SHARD_COUNT }, (_, i) => shard.suitesForShard(i + 1, coverage, SHARD_COUNT, all));
const all = shard.allTestFiles();
try {
  assert.ok(LOTS_ALLEGES >= 2 && LOTS_ALLEGES < SHARD_COUNT);
  const lourde = all.find(f => shard.WEIGHTS_SECONDS[f] > 300 && !suitesForCoverage('godot-ui', all).includes(f));
  assert.ok(lourde, 'une suite lourde hors godot-ui');
  for (const modifiees of [[], [lourde]]) {
    process.env.CD_RAPIDE = '1';
    process.env.CD_RAPIDE_TESTS = modifiees.join(' ');
    for (const coverage of ['godot-ui', 'web', 'native-art']) {
      const attendu = shard.rapideSuites(suitesForCoverage(coverage, all, { modifiees }), undefined, undefined, new Set(modifiees), RAPIDE_MAX_S);
      const plan = lots(coverage);
      assert.deepEqual(plan.flat().sort(), attendu.slice().sort(), coverage + ' : suites perdues ou doublées');
      assert.ok(plan.slice(LOTS_ALLEGES).every(g => g.length === 0), coverage + ' : suite dans un lot sauté par tests.yml');
    }
    assert.ok(lots('full').every(g => g.length > 0), 'mode rapide complet : lots tous remplis');
  }
  // Hors mode rapide (batterie complète, étiquette batterie-complete) : tous les lots servent.
  delete process.env.CD_RAPIDE;
  delete process.env.CD_RAPIDE_TESTS;
  assert.deepEqual(lots('full').flat().sort(), all, 'batterie complète : chaque suite une fois');
  assert.ok(lots('godot-ui').every(g => g.length > 0));
} finally {
  for (const [cle, valeur] of avant) if (valeur === undefined) delete process.env[cle]; else process.env[cle] = valeur;
}

// tests.yml : même nombre, et condition qui ne saute jamais un lot hors couverture allégée rapide.
const yml = fs.readFileSync(path.join(__dirname, '../.github/workflows/tests.yml'), 'utf8').replace(/\r\n/g, '\n');
const job = yml.slice(yml.indexOf('\n  shards:\n'), yml.indexOf('\n  godot:\n'));
assert.ok(job.includes("LOT_UTILE: ${{ needs.classification.outputs.coverage == 'full' || needs.classification.outputs.rapide != 'true' || matrix.shard <= " + LOTS_ALLEGES + ' }}\n'));
assert.equal(job.split("if: ${{ env.LOT_UTILE == 'true' }}").length - 1, 4, 'extraction, node, plan et suites');
console.log('ci-lots-alleges PASS : ' + LOTS_ALLEGES + ' lots en couverture allégée rapide, ' + SHARD_COUNT + ' sinon');
