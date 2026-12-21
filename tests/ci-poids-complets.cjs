'use strict';
// Poids de planification complets (décision de Léo du 21/12/2026) : une suite sans poids comptait 1 s et s'entassait avec
// les autres suites nouvelles dans un même lot (PR #1972 : lot 13 à 36,8 min de suites pour 7 min de médiane).
// Rouge si plus de 5 % des suites JS ou Godot de la CI n'ont aucun poids de planification, si une suite inconnue compte
// 1 s dans la répartition, ou si ces poids débordent sur les limites des suites ou sur le mode rapide.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const shard = require('../ci/shard-tests.cjs');
const { RAPIDE_MAX_S, SHARD_COUNT } = require('../ci/ci-jobs.cjs');
const { parseDir, regenerate, weightOf, MIN_S } = require('../ci/poids-planification.cjs');
const profil = require('../ci/suite-weights.json');
const root = path.join(__dirname, '..');

// Motifs que tests.yml cherche par « grep -F » dans les suites d'un lot (ex. lectrices de la sauvegarde de fin de saison) :
// lus dans le workflow, jamais écrits en clair ici (un test qui les cite serait pris pour une lectrice et ferait générer la
// sauvegarde, ~20 min, dans son lot : constaté sur le run 50825372888).
const WORKFLOW = fs.readFileSync(path.join(root, '.github/workflows/tests.yml'), 'utf8');
const MOTIFS_LOTS = [...WORKFLOW.matchAll(/grep [^\n]*-F '([^']+)' "\$\{planifiees\[@\]\}"/g)].map(m => m[1]);
const files = shard.allTestFiles();
const godot = shard.godotTestFiles(files);

// 1. Couverture des poids : au plus 5 % de suites sans poids, côté JS comme côté Godot.
{
  const sansJs = files.filter(f => !Object.prototype.hasOwnProperty.call(shard.WEIGHTS_SECONDS, f));
  const sansGodot = godot.filter(f => !Object.prototype.hasOwnProperty.call(shard.GODOT_WEIGHTS_SECONDS, f));
  assert.ok(sansJs.length <= 0.05 * files.length, sansJs.length + ' suites JS sans poids sur ' + files.length +
    ' : node ci/poids-planification.cjs <journaux> --mode completer (journaux : bash ci/poids-journaux.sh)\n' + sansJs.slice(0, 20).join('\n'));
  assert.ok(sansGodot.length <= 0.05 * godot.length, sansGodot.length + ' suites Godot sans poids sur ' + godot.length + '\n' + sansGodot.slice(0, 20).join('\n'));
  for (const [f, s] of Object.entries(require('../ci/suite-weights-planification.json').weights))
    assert.ok(Number.isInteger(s) && s >= MIN_S, 'poids de planification invalide : ' + f + ' = ' + s);
}

// 2. Une suite inconnue compte PLANIF_DEFAUT_S, pas 1 s : deux suites nouvelles ne s'entassent pas dans le même lot.
{
  assert.ok(shard.PLANIF_DEFAUT_S >= 30 && shard.PLANIF_DEFAUT_S === RAPIDE_MAX_S, 'poids prudent : ' + shard.PLANIF_DEFAUT_S);
  const connue = files.find(f => shard.WEIGHTS_SECONDS[f] > 2 && shard.WEIGHTS_SECONDS[f] < shard.PLANIF_DEFAUT_S &&
    !shard.isExclusive(f) && !fs.readFileSync(path.join(root, f), 'utf8').includes('sauvegarde-mobilite'));
  assert.ok(connue, 'une suite courte pesée');
  const u1 = 'tests/zz-suite-inconnue-1.cjs', u2 = 'tests/zz-suite-inconnue-2.cjs';
  const plan = shard.planJs([connue, u1, u2], 2);
  const lot = f => plan.findIndex(g => g.includes(f));
  assert.notEqual(lot(u1), lot(u2), 'deux suites inconnues dans le même lot : comptées 1 s ? ' + JSON.stringify(plan));
  assert.equal(shard.planLoads([[u1]], shard.WEIGHTS_SECONDS, shard.PLANIF_DEFAUT_S)[0], shard.PLANIF_DEFAUT_S);
}

// 3. Planification seule : le mode rapide et les limites des suites lisent toujours ci/suite-weights.json.
{
  const attendu = files.filter(f => (profil.js.weights[f] ?? 1) <= RAPIDE_MAX_S);
  assert.deepEqual(shard.rapideSuites(files), attendu, 'le mode rapide a changé de suites');
  for (const script of ['ci/run-shard-suites.sh', 'ci/run-godot-suites.sh']) {
    const text = fs.readFileSync(path.join(root, script), 'utf8');
    assert.ok(text.includes('"$root/ci/suite-weights.json"'), script + ' : limites hors de ci/suite-weights.json');
    assert.ok(!text.includes('suite-weights-planification'), script + ' : les limites ne lisent pas les poids de planification');
  }
}

// 4. Sauvegarde de fin de saison : seules ses lectrices restent groupées dans le dernier lot ; les selection-retour-club-*
// (cache du retour en club seulement) sont réparties.
{
  const plan = Array.from({ length: SHARD_COUNT }, (_, i) => shard.suitesForShard(i + 1, 'full'));
  assert.deepEqual(plan.flat().sort(), files, 'chaque suite exactement une fois');
  const mobilite = fs.readFileSync(path.join(root, 'ci/mobilite-suites.txt'), 'utf8').split(/\r?\n/).filter(Boolean);
  const lectrices = mobilite.filter(f => MOTIFS_LOTS.some(m => fs.readFileSync(path.join(root, f), 'utf8').includes(m)));
  assert.ok(lectrices.length > 0);
  for (const f of lectrices) assert.ok(plan[SHARD_COUNT - 1].includes(f), f + ' hors du dernier lot (seul à générer la sauvegarde)');
  const retour = mobilite.filter(f => !lectrices.includes(f));
  assert.ok(new Set(retour.map(f => plan.findIndex(g => g.includes(f)))).size >= 2, 'selection-retour-club-* encore dans un seul lot');
}

// 4 bis. Aucun test de CI ne contient un motif que le workflow cherche dans les suites d'un lot.
{
  assert.ok(MOTIFS_LOTS.length >= 1, 'motif de la sauvegarde de fin de saison introuvable dans tests.yml');
  const fautifs = files.filter(f => /^tests\/ci-[^/]+\.cjs$/.test(f))
    .filter(f => MOTIFS_LOTS.some(m => fs.readFileSync(path.join(root, f), 'utf8').includes(m)));
  assert.deepEqual(fautifs, [], 'test de CI pris pour une lectrice par le workflow (grep -F) : écrire le motif de façon non littérale');
}

// 5. Relevé : mesures des seules suites passées (ligne PASS), médiane +15 %, au moins 2 s ; modes completer et relever.
{
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'ci-poids-'));
  try {
    const ligne = (s, w) => '2026-12-21T00:00:00Z CD_CPU_PROFILE suite=' + s + ' user_s=1 system_s=0 wall_s=' + w + ' cpu_pct=100% max_rss_kb=1';
    fs.writeFileSync(path.join(dir, 'js-1-10.log'), [ligne('tests/a.cjs', 100), 'PASS tests/a.cjs (100 s)',
      ligne('tests/rouge.cjs', 900), '##[error]Échec', ligne('tests/b.cjs', 0.5), 'PASS tests/b.cjs (1 s)'].join('\n'));
    fs.writeFileSync(path.join(dir, 'js-2-11.log'), [ligne('tests/a.cjs', 120), 'PASS tests/a.cjs (120 s)'].join('\n'));
    fs.writeFileSync(path.join(dir, 'godot-1-12.log'), [ligne('tests/godot-x.cjs', 40), 'PASS tests/godot-x.cjs (40 s)',
      ligne('tests/godot-garde.cjs', 40), 'PASS tests/godot-garde.cjs (40 s)',
      ligne('tests/godot-x.cjs', 900).replace(' user_s=', ' places=2 user_s='), 'PASS tests/godot-x.cjs (900 s)'].join('\n'));
    fs.writeFileSync(path.join(dir, 'godot-2-13.log'), [ligne('tests/godot-y.cjs', 500).replace(' user_s=', ' places=2 user_s='), 'PASS tests/godot-y.cjs (500 s)'].join('\n'));
    fs.writeFileSync(path.join(dir, 'autre.log'), ligne('tests/a.cjs', 9999) + '\nPASS tests/a.cjs (9999 s)');
    const parsed = parseDir(dir);
    assert.deepEqual(parsed.samples.js, { 'tests/a.cjs': { 1: 100, 2: 120 }, 'tests/b.cjs': { 1: 0.5 } }, 'suite rouge ou fichier hors format mesurés');
    assert.deepEqual(parsed.runs, { js: ['1', '2'], godot: ['1'] });
    assert.deepEqual(parsed.samples.godot, { 'tests/godot-garde.cjs': { 1: 40 }, 'tests/godot-x.cjs': { 1: 40 } }, 'mesure à deux places (places=2) relue');
    assert.equal(weightOf([100, 120]), 126); // 110 × 1,15 = 126,49…
    assert.equal(weightOf([0.5]), MIN_S);
    const data = { weights: { 'tests/a.cjs': 50, 'tests/disparue.cjs': 7 }, runs: [0], godot: { weights: {}, runs: [] } };
    const opts = { exists: f => f !== 'tests/disparue.cjs', garde: new Set(['tests/godot-garde.cjs']), date: 'test' };
    const completer = regenerate(data, parsed, { ...opts, mode: 'completer', connus: () => new Set(['tests/b.cjs']) });
    assert.deepEqual(completer.weights, { 'tests/a.cjs': 50 }, 'completer : poids existant gardé, suite déjà pesée ailleurs non écrite');
    assert.deepEqual(completer.godot.weights, { 'tests/godot-x.cjs': 46 }, 'garde Godot jamais réécrite');
    const relever = regenerate(data, parsed, { ...opts, mode: 'relever' });
    assert.deepEqual(relever.weights, { 'tests/a.cjs': 126, 'tests/b.cjs': MIN_S });
    assert.deepEqual(relever.runs, [1, 2]);
    assert.throws(() => regenerate(data, parsed, { ...opts, mode: 'autre' }));
  } finally { fs.rmSync(dir, { recursive: true, force: true }); }
}

// 6. Recalcul hebdomadaire : workflow présent, qui ne pousse jamais sur main et vérifie le rejeu avant d'ouvrir une PR.
{
  const yml = fs.readFileSync(path.join(root, '.github/workflows/poids-hebdo.yml'), 'utf8');
  assert.match(yml, /schedule:\n\s+- cron: '[^']+'/);
  assert.ok(yml.includes('node tests/ci-shard-replay.cjs') && yml.includes('node tests/ci-poids-complets.cjs'));
  assert.ok(yml.includes('bash ci/poids-journaux.sh') && yml.includes('node ci/poids-planification.cjs'));
  assert.ok(!/git push[^\n]*\bmain\b/.test(yml), 'jamais de push sur main');
}

console.log('ci-poids-complets PASS : ' + files.length + ' suites JS et ' + godot.length + ' suites Godot pesées, défaut de répartition ' +
  shard.PLANIF_DEFAUT_S + ' s');
