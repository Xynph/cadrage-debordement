'use strict';
// Batterie complète (créneau de nuit, workflow_dispatch) sur 16 lots Godot en série ; PR et mode rapide sur 10
// (décision de Léo via le directeur, 21/12/2026). Mêmes suites, même série, mêmes délais : seule la répartition change.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const root = path.join(__dirname, '..');
const { SHARD_COUNT, GODOT_SHARD_COUNT, GODOT_SHARD_COUNT_COMPLET, GODOT_LOTS_EXPR } = require('../ci/ci-jobs.cjs');
const shard = require('../ci/shard-tests.cjs');

assert.equal(GODOT_SHARD_COUNT, 10, 'PR et mode rapide : 10 lots Godot');
assert.equal(GODOT_SHARD_COUNT_COMPLET, 16, 'batterie complète : 16 lots Godot');
// Pic de jobs simultanés d'une batterie complète (classification avant, Validation CI après) : sous ~40 jobs du dépôt.
assert.ok(SHARD_COUNT + GODOT_SHARD_COUNT_COMPLET <= 40, 'lots JS + lots Godot au pic : ' + (SHARD_COUNT + GODOT_SHARD_COUNT_COMPLET));

// Plan à 16 : chaque suite Godot une seule fois, aucun lot vide, pire lot planifié sous 45 min (70,7 min à 10 lots le 21/12).
const all = shard.godotTestFiles(shard.allTestFiles());
const poids = f => shard.GODOT_WEIGHTS_SECONDS[f] ?? shard.GODOT_DEFAULT_WEIGHT;
const plan = Array.from({ length: GODOT_SHARD_COUNT_COMPLET }, (_, i) => shard.suitesForShard(i + 1, 'godot', GODOT_SHARD_COUNT_COMPLET));
assert.equal(plan.flat().length, all.length, 'chaque suite Godot planifiée une fois');
assert.deepEqual([...plan.flat()].sort(), [...all].sort(), 'mêmes suites qu\'à 10 lots');
assert.ok(plan.every(g => g.length > 0), 'aucun lot vide');
// La carrière partagée d'un groupe (tests/helpers/carrieres-godot.cjs) se prépare une fois par lot, avant les suites : elle compte
// dans la charge de chaque lot qui en a besoin (25/12/2026).
const charges = plan.map(g => shard.chargeGodot(g) / 60);
plan.forEach((g, i) => assert.ok(charges[i] * 60 >= g.reduce((s, f) => s + poids(f), 0), 'préparations comptées en plus des suites'));
const pire = Math.max(...charges);
const { GROUPES } = require('./helpers/carrieres-godot.cjs');
assert.deepEqual(Object.keys(shard.PREPARATIONS_GODOT_S).sort(), Object.keys(GROUPES).sort(), 'chaque carrière partagée a sa durée de préparation');
for (const [nom, groupe] of Object.entries(GROUPES)) for (const f of groupe.suites) {
  assert.ok(all.includes(f), 'carrière « ' + nom + ' » : suite absente des lots Godot : ' + f);
  assert.ok(fs.readFileSync(path.join(root, f), 'utf8').includes("'" + nom + "'"), f + ' lit la carrière « ' + nom + ' »');
}
assert.ok(pire <= 45, 'pire lot Godot planifié à 16 lots : ' + pire.toFixed(1) + ' min');
// À 10 lots (PR), le plan reste celui d'avant.
const plan10 = Array.from({ length: GODOT_SHARD_COUNT }, (_, i) => shard.suitesForShard(i + 1, 'godot'));
assert.deepEqual(plan10, Array.from({ length: 10 }, (_, i) => shard.suitesForShard(i + 1, 'godot', 10)));

// Aucun nombre de lots Godot écrit en dur hors de ci/ci-jobs.cjs : ni « Godot i/10 », ni « godot 10 », ni matrice figée.
const fichiers = [
  ...fs.readdirSync(path.join(root, '.github/workflows')).map(f => '.github/workflows/' + f),
  ...fs.readdirSync(path.join(root, 'ci')).filter(f => /\.(cjs|sh)$/.test(f) && f !== 'ci-jobs.cjs').map(f => 'ci/' + f),
];
for (const f of fichiers) {
  const t = fs.readFileSync(path.join(root, f), 'utf8');
  assert.doesNotMatch(t, /Godot [^\s\/]*\/10\b|shard-tests\.cjs "\$SHARD" godot 10\b/, f + ' : nombre de lots Godot (10) écrit en dur');
}
const yml = fs.readFileSync(path.join(root, '.github/workflows/tests.yml'), 'utf8');
assert.equal(yml.split(GODOT_LOTS_EXPR).length - 1, 2, 'tests.yml : nom du job et LOTS lisent la même expression');
console.log('ci-godot-nuit PASS : 16 lots Godot en batterie complète (pire lot planifié ' + pire.toFixed(1) + ' min, préparations comprises), 10 en PR ; ' + all.length + ' suites');
