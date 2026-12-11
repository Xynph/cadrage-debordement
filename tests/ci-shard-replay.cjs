'use strict';
// Rejeu des durées réelles de sept runs GitHub verts en 7×3 (13 novembre 2026) : répartition
// courante (sept shards × trois suites, exclusives à deux, budget mémoire) contre dix × deux.
// Estimation contrefactuelle, PAS une mesure : chaque shard tourne sur sa propre machine.
const assert = require('node:assert/strict');
const { allTestFiles, testFilesOnDisk, legacyTestFiles, planShards, planLoads, WEIGHTS_SECONDS, godotTestFiles, GODOT_WEIGHTS_SECONDS,
  GODOT_DEFAULT_WEIGHT, suitesForShard, simulateShard, MEMORY, isExclusive, canStart } = require('../ci/shard-tests.cjs');
const { SHARD_COUNT, SHARD_PARALLEL, GODOT_SHARD_COUNT, SUITES_DOUBLES } = require('../ci/ci-jobs.cjs');
const PROFILE = require('./fixtures/ci/profile-runs-20261128.json');
const LEGACY = require('./fixtures/ci/weights-5-shards-20261111.json');
const weights = require('../ci/suite-weights.json');

const files = allTestFiles();
assert.equal(PROFILE.runs.length, 8, 'Huit runs de référence (27-28/11/2026)');
assert.deepEqual(weights.js.runs, PROFILE.runs, 'Les poids viennent des runs rejoués');
for (const [file, seconds] of Object.entries(WEIGHTS_SECONDS))
  assert.ok(Number.isInteger(seconds) && seconds > 1, 'poids invalide : ' + file);
// Une suite réintégrée (migrée en carrière Monde) prend au moins le poids mesuré dans ces mêmes
// runs (médiane +15 %, à l'arrondi près des durées du fixture) : sans lui elle pèse 1 s, est
// mal placée, et le rejeu (qui, lui, connaît sa durée) ne compare plus des plans cohérents.
// Un poids plus élevé reste permis s'il vient d'une mesure de la version migrée (plus lente).
{
  const { median: exactMedian, MARGIN } = require('../ci/suite-weights.cjs');
  // Le fixture ne garde que les durées d'au moins 5 s (0 sinon) : on ne vérifie que celles-là.
  const stale = files.filter(f => PROFILE.suites[f] && exactMedian(PROFILE.suites[f]) >= 5).map(f => [f, WEIGHTS_SECONDS[f], Math.round(exactMedian(PROFILE.suites[f]) * (1 + MARGIN))])
    .filter(([, w, m]) => !((w || 1) >= m - 1));
  assert.deepEqual(stale, [], 'Poids absents ou sous la mesure des runs de référence [suite, poids, mesuré] ; ' +
    'relancer node ci/suite-weights.cjs js <journaux des runs js.runs> --garder');
}
for (const [file, seconds] of Object.entries(GODOT_WEIGHTS_SECONDS))
  assert.ok(Number.isInteger(seconds) && seconds > 1, 'poids Godot invalide : ' + file);

const current = planShards(files);
const legacy = planShards(files, LEGACY.weights, LEGACY.shards);
const tenByTwo = planShards(files, WEIGHTS_SECONDS, 10);
assert.equal(current.length, SHARD_COUNT);
assert.equal(SHARD_PARALLEL, 3);
assert.equal(legacy.length, 5);
for (const plan of [current, legacy, tenByTwo]) {
  assert.deepEqual(plan.flat().sort(), files, 'Chaque suite exactement une fois');
  assert.ok(plan.every(group => group.length > 0), 'Aucun shard vide');
}
assert.deepEqual(planShards(files.slice().reverse()), current, 'Déterminisme');

// Rejeu avec l'ordonnanceur de ci/run-shard-suites.sh (simulateShard) en comptant la
// contention : 2 cœurs physiques par runner (SMT mesuré sur le run 43326802384 : quatre
// suites à la fois = durée murale × 2,07), chaque suite avance à min(1, 2/n).
// Avant = 10 runners × 2 suites (configuration du 12/11), après = 7 runners × 3 suites
// au plus, 2 dès qu'une exclusive tourne. Les suites absentes des runs de référence
// prennent leur poids. Estimation, pas une mesure.
const before = [], after = [];
for (let run = 0; run < PROFILE.runs.length; run++) {
  const duration = file => PROFILE.suites[file]?.[run] ?? (WEIGHTS_SECONDS[file] || 1) / 1.15;
  before.push(Math.max(...tenByTwo.map(group => simulateShard(group, duration, 2).wall)));
  const shards = current.map(group => simulateShard(group, duration, SHARD_PARALLEL));
  after.push(Math.max(...shards.map(s => s.wall)));
  for (const s of shards) {
    assert.ok(s.peakMb <= MEMORY.budgetMb, 'Budget mémoire dépassé : ' + s.peakMb);
    assert.equal(s.slowestExclusive, 1, 'Une suite exclusive a partagé un cœur physique');
  }
  // Sept places au lieu de dix : au plus 5 min de plus que 10 × 2 sur chaque run rejoué.
  assert.ok(after[run] <= before[run] + 5 * 60, 'Run ' + PROFILE.runs[run] + ' : ' + before[run] + ' -> ' + after[run] + ' s');
  // Plafond : la coupure d'étape du job (45 min). Les suites ont grossi depuis le 19/11 (711 min de travail au total le 28/11
  // contre ≈ 400) : l'ancien plafond de 25 min ne mesurait plus la répartition mais la taille de la batterie (accord de Léo, 28/11).
  assert.ok(after[run] <= 45 * 60, 'Pic rejoué trop long : ' + after[run] + ' s');
}
const OLD = require('./fixtures/ci/weights-js-20261113.json');
const median = values => { const s = values.slice().sort((a, b) => a - b); return s[s.length >> 1]; };
// 42 min depuis le train du 08/12/2026 : la batterie a grossi (2470 s rejouées), la coupure d'étape reste à 45 min.
assert.ok(median(after) <= 42 * 60, 'Pic médian rejoué au-delà de 42 min : ' + median(after) + ' s');
// Avant/après le recalcul des poids : même 7×3, mêmes durées rejouées, répartition faite avec
// les anciens poids (runs 10×2 du 12/11) contre les nouveaux (runs 7×3 du 13/11).
{
  const oldPlan = planShards(files, OLD.weights, SHARD_COUNT);
  const oldPeaks = [];
  for (let run = 0; run < PROFILE.runs.length; run++) {
    const duration = file => PROFILE.suites[file]?.[run] ?? (WEIGHTS_SECONDS[file] || 1) / 1.15;
    oldPeaks.push(Math.max(...oldPlan.map(group => simulateShard(group, duration, SHARD_PARALLEL).wall)));
  }
  assert.ok(median(after) <= median(oldPeaks), 'Nouveaux poids pas meilleurs : ' + median(oldPeaks) + ' -> ' + median(after));
  console.log('poids anciens -> nouveaux (pic rejoué 7×3) : ' + oldPeaks.map(s => Math.round(s / 60)).join('/') +
    ' -> ' + after.map(s => Math.round(s / 60)).join('/') + ' min');
}
// Configuration refusée : 5 runners × 4 suites sans exclusives, rejouée avec la même
// contention, dépasse nettement l'existant (ce qu'a montré le run 43326802384).
{
  const five = planShards(files, WEIGHTS_SECONDS, 5);
  const d = file => PROFILE.suites[file]?.[0] ?? (WEIGHTS_SECONDS[file] || 1) / 1.15;
  const wall = Math.max(...five.map(g => simulateShard(g, d, 4, { exclusive: () => false }).wall));
  // Seuil abaissé de 1,3 à 1,15 : la CI exclut les suites à ancien mode de carrière (moins de charge à répartir).
  assert.ok(wall > before[0] * 1.15, '5×4 aurait dû être plus lent : ' + wall);
}
// Ordonnanceur : budget respecté, suite plus grosse que le budget seule, aucune perte.
{
  const mem = { 'tests/a.cjs': 5000, 'tests/b.cjs': 5000, 'tests/c.cjs': 5000, 'tests/d.cjs': 20000 };
  const r = simulateShard(Object.keys(mem), () => 10, 4, { memory: f => mem[f], budget: 12000, weights: {}, exclusive: () => false, cores: 4 });
  assert.equal(r.wall, 30, 'a+b, puis c, puis d seule');
  assert.equal(r.peakMb, 20000);
  // Exclusives : jamais plus de deux suites ; les légères prennent la troisième place.
  const ex = { 'tests/e1.cjs': true, 'tests/e2.cjs': true, 'tests/l1.cjs': false, 'tests/l2.cjs': false };
  const opts = { memory: () => 1, budget: 100, weights: { 'tests/e1.cjs': 9, 'tests/e2.cjs': 8 }, exclusive: f => ex[f] };
  const e = simulateShard(Object.keys(ex), f => ex[f] ? 10 : 2, 3, opts);
  assert.equal(e.slowestExclusive, 1);
  assert.equal(e.wall, 12, 'e1+e2 ensemble (10 s), puis l1+l2 (2 s)');
  assert.equal(canStart([{ exclusive: false }, { exclusive: false }], { exclusive: false }, 3), true);
  assert.equal(canStart([{ exclusive: true }, { exclusive: false }], { exclusive: false }, 3), false);
  assert.equal(canStart([{ exclusive: false }, { exclusive: false }], { exclusive: true }, 3), false);
  assert.equal(canStart([], { exclusive: true }, 3), true);
}
assert.ok(isExclusive('tests/native-academy-integrated-long.cjs'), 'campagne longue exclusive');
assert.ok(isExclusive('tests/world-worker-season.cjs'), 'saison exclusive');

// Planification projetée (poids + 15 %) : équilibre serré, la suite la plus longue tient seule.
const loads = planLoads(current);
assert.ok(Math.max(...loads) - Math.min(...loads) <= 5, 'Déséquilibre : ' + loads.join('/'));
assert.ok(Math.max(...Object.values(WEIGHTS_SECONDS)) <= Math.max(...loads));

// Plan réel des lots (11/12/2026) : un rechargement du budget joue deux carrières en parallèle pendant 35 à 75 min et
// occupe les deux cœurs. Compté pour une suite, il laissait son lot rempli comme les autres : à trois processus sur deux
// cœurs, recherche-ciblee passait de 152 s à plus de 250 s et sa limite de 426 s sautait sur un runner lent
// (main 2c490ece1 et 06af1fe14).
{
  assert.ok(SUITES_DOUBLES.length > 0);
  for (const f of SUITES_DOUBLES) assert.ok(files.includes(f), 'Suite double absente de tests/ : ' + f);
  const plan = Array.from({ length: SHARD_COUNT }, (_, i) => suitesForShard(i + 1, 'full'));
  assert.deepEqual(plan.flat().sort(), files, 'Plan réel : chaque suite exactement une fois');
  const doubles = group => group.filter(f => SUITES_DOUBLES.includes(f));
  // Charge en cœurs : une suite double compte une seconde fois. Son lot ne dépasse pas les autres.
  const charges = planLoads(plan).map((load, i) => load + planLoads([doubles(plan[i])])[0]);
  const autres = Math.max(...charges.filter((_, i) => !doubles(plan[i]).length));
  plan.forEach((group, i) => {
    if (!doubles(group).length) return;
    assert.ok(charges[i] <= autres + 5, 'Lot ' + (i + 1) + ' surchargé par ' + doubles(group) + ' : ' + charges[i] + ' pour ' + autres);
    for (const f of ['tests/match-cris-joueur.cjs', 'tests/recherche-ciblee.cjs'])
      assert.ok(!group.includes(f), f + ' à côté de ' + doubles(group));
  });
}

// Jobs Godot : suites qui lisent CD_GODOT_EXE ou CD_GODOT_EXECUTABLE, réparties sans perte.
const godot = godotTestFiles(files);
assert.ok(godot.length >= 40, 'Suites Godot découvertes : ' + godot.length);
for (const name of ['godot-match-rendu', 'godot-match-animations', 'godot-match-pass', 'small-window-contracts'])
  assert.ok(godot.includes('tests/' + name + '.cjs'), name);
// Mode Monde uniquement : les suites Godot à ancien mode de carrière (CD_MODES_HERITES) sont exclues des jobs Godot.
const godotExcluded = godotTestFiles(testFilesOnDisk()).filter(f => !godot.includes(f));
assert.ok(godotExcluded.length > 0 && godotExcluded.every(f => legacyTestFiles().includes(f)));
// godot-engine est passé au Monde (#828, 16/11/2026) : il tourne désormais dans les jobs Godot.
for (const name of ['deepen-match'])
  assert.ok(godotExcluded.includes('tests/' + name + '.cjs'), name + ' est exclue (ancien mode)');
for (const name of ['godot-immersive08', 'deepen-analytics-real-ui', 'godot-interface-layout'])
  assert.ok(godot.includes('tests/' + name + '.cjs'), name + ' tourne en mode Monde');
for (const name of ['godot-assets', 'godot-common-rosters', 'saves'])
  assert.ok(!godot.includes('tests/' + name + '.cjs'), name + ' est du JavaScript pur');
const godotPlan = Array.from({ length: GODOT_SHARD_COUNT }, (_, i) => suitesForShard(i + 1, 'godot'));
assert.deepEqual(godotPlan.flat().sort(), godot);
assert.deepEqual(godotPlan, planShards(godot, GODOT_WEIGHTS_SECONDS, GODOT_SHARD_COUNT, GODOT_DEFAULT_WEIGHT));

console.log('ci-shard-replay PASS : pic rejoué 10×2 ' + before.map(s => Math.round(s / 60)).join('/') +
  ' min -> ' + SHARD_COUNT + '×3 ' + after.map(s => Math.round(s / 60)).join('/') + ' min (estimation, pas une mesure) ; ' +
  files.length + ' suites, ' + godot.length + ' suites Godot en ' + GODOT_SHARD_COUNT + ' jobs');
