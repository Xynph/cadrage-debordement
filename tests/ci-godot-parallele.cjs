'use strict';
// Jobs « Godot i/10 » à deux places (décision de Léo, 21/12/2026) : plan simulé avec l'ordonnanceur de
// ci/run-godot-suites.sh (simulateShard, 2 cœurs physiques, exclusives seules), puis le lanceur lui-même sur un dépôt
// factice (fausses suites Node, faux exécutable Godot) à une et deux places : mêmes lignes PASS et CD_CPU_PROFILE, même
// résumé, échec propagé, journaux non entremêlés, exclusives jamais à côté d'une autre suite. Aucun SDK requis.
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');

delete process.env.CD_RAPIDE; // plan complet, comme un créneau horaire
const S = require('../ci/shard-tests.cjs');
const { GODOT_SHARD_COUNT, GODOT_PARALLEL, GODOT_EXCLUSIVES, PHYSICAL_CORES, GODOT_MEMORY_DEFAULT_MB } = require('../ci/ci-jobs.cjs');

const root = path.resolve(__dirname, '..');
const EXECUTABLE = 'CD_GODOT_' + 'EXECUTABLE', EXE = 'CD_GODOT_' + 'EXE';
const min = s => Math.round(s / 6) / 10;

test('plan à deux places : chaque suite une fois, pire lot ≤ 55 min, mémoire sous budget', () => {
  assert.equal(GODOT_PARALLEL, 2);
  const files = S.godotTestFiles();
  for (const f of GODOT_EXCLUSIVES) assert.ok(files.includes(f), 'Suite exclusive absente des suites Godot : ' + f);
  const W = Object.fromEntries(files.map(f => [f, S.GODOT_WEIGHTS_SECONDS[f] ?? S.GODOT_DEFAULT_WEIGHT]));
  const plan = Array.from({ length: GODOT_SHARD_COUNT }, (_, i) => S.suitesForShard(i + 1, 'godot'));
  assert.equal(plan.length, 10, 'nombre de jobs inchangé');
  assert.deepEqual(plan.flat().sort(), files.slice().sort(), 'chaque suite exactement une fois');
  const simule = (group, places, cores = PHYSICAL_CORES) => S.simulateShard(group, f => W[f], places,
    { memory: S.godotMemoryOf, weights: W, exclusive: S.isGodotExclusive, cores, cap: 1 });
  const avant = plan.map(g => simule(g, 1)), apres = plan.map(g => simule(g, GODOT_PARALLEL));
  // Mêmes suites, contention de deux suites sur deux cœurs ramenée à 1,6 cœur utile (SMT, rendu llvmpipe) : sensibilité.
  const prudent = plan.map(g => simule(g, GODOT_PARALLEL, 1.6));
  apres.forEach((r, i) => {
    assert.ok(r.peakMb <= S.MEMORY.budgetMb, 'lot ' + (i + 1) + ' : mémoire réservée ' + r.peakMb + ' Mo');
    assert.ok(r.wall <= avant[i].wall + 1e-6, 'lot ' + (i + 1) + ' plus long à deux places');
  });
  const pire = Math.max(...apres.map(r => r.wall));
  assert.ok(pire <= 55 * 60, 'pire lot simulé à deux places : ' + min(pire) + ' min');
  console.log('lots Godot 1..10, 1 place  (min) : ' + avant.map(r => min(r.wall)).join(' / '));
  console.log('lots Godot 1..10, 2 places (min) : ' + apres.map(r => min(r.wall)).join(' / '));
  console.log('lots Godot 1..10, 2 places à 1,6 cœur utile (min) : ' + prudent.map(r => min(r.wall)).join(' / '));
  console.log('pire lot : ' + min(Math.max(...avant.map(r => r.wall))) + ' -> ' + min(pire) + ' min (' +
    min(Math.max(...prudent.map(r => r.wall))) + ' à 1,6 cœur)');
});

test('exclusives seules : règle de démarrage et simulation', () => {
  assert.equal(S.canStart([{ exclusive: false }], { exclusive: true }, 2, 1), false);
  assert.equal(S.canStart([{ exclusive: true }], { exclusive: false }, 2, 1), false);
  assert.equal(S.canStart([], { exclusive: true }, 2, 1), true);
  assert.equal(S.canStart([{ exclusive: false }], { exclusive: false }, 2, 1), true);
  const ex = { 'tests/e1.cjs': true, 'tests/e2.cjs': true, 'tests/l1.cjs': false, 'tests/l2.cjs': false };
  const r = S.simulateShard(Object.keys(ex), () => 10, 2,
    { memory: () => 1, budget: 100, weights: { 'tests/e1.cjs': 9, 'tests/e2.cjs': 8, 'tests/l1.cjs': 7, 'tests/l2.cjs': 6 },
      exclusive: f => ex[f], cores: 2, cap: 1 });
  assert.equal(r.wall, 30, 'e1 seule, e2 seule, l1 + l2 ensemble');
  assert.equal(S.godotMemoryOf('tests/godot-engine.cjs'), S.MEMORY.suites['tests/godot-engine.cjs']);
  assert.equal(S.godotMemoryOf('tests/godot-inconnue.cjs'), GODOT_MEMORY_DEFAULT_MB);
  assert.ok(2 * GODOT_MEMORY_DEFAULT_MB <= S.MEMORY.budgetMb, 'deux suites Godot tiennent dans le budget');
});

test('workflows : deux places dans les jobs Godot i/10, la garde reste en série', () => {
  const tests = fs.readFileSync(path.join(root, '.github/workflows/tests.yml'), 'utf8').replace(/\r\n/g, '\n');
  const job = tests.split('\n  godot:\n')[1].split(/\n  (?=[A-Za-z0-9_-]+:\n)/)[0];
  assert.ok(job.includes("\n          CD_GODOT_PARALLEL: '" + GODOT_PARALLEL + "'\n"), 'CD_GODOT_PARALLEL du job godot');
  for (const f of ['godot-garde.yml', 'godot-debug.yml', 'a-la-demande.yml'])
    assert.doesNotMatch(fs.readFileSync(path.join(root, '.github/workflows', f), 'utf8'), /CD_GODOT_PARALLEL/, f + ' reste en série');
  const script = fs.readFileSync(path.join(root, 'ci/run-godot-suites.sh'), 'utf8');
  assert.match(script, /^parallel="\$\{CD_GODOT_PARALLEL:-1\}"$/m, 'une seule place par défaut');
});

// Lanceur réel : bash, flock et timeout requis (runner Linux ; Git Bash avec un flock).
const outil = name => spawnSync('bash', ['-c', 'command -v ' + name], { encoding: 'utf8' }).status === 0;
const lanceur = outil('flock') && outil('timeout') && outil('awk');
const posix = file => file.replace(/\\/g, '/');

test('lanceur à une et deux places : mêmes verdicts, échec propagé, journaux groupés, exclusive seule', { skip: !lanceur && 'bash, flock et timeout requis' }, () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-godot-parallele-'));
  try {
    fs.cpSync(path.join(root, 'ci'), path.join(dir, 'ci'), { recursive: true });
    fs.mkdirSync(path.join(dir, 'tests'));
    let godot = path.join(dir, 'godot');
    if (process.platform === 'win32') godot = process.env.ComSpec; // répond à « --headless --version » avec le code 0
    else fs.writeFileSync(godot, '#!/bin/sh\necho "4.7.2.stable.official.faux"\n', { mode: 0o755 });
    const trace = path.join(dir, 'trace.txt');
    // Chaque suite note son début et sa fin, ses dossiers de travail, puis écrit trois lignes à son nom.
    const suite = (name, ms, fin = '') => fs.writeFileSync(path.join(dir, 'tests', name + '.cjs'),
      "const fs=require('node:fs'),n=" + JSON.stringify(name) + ";const t=f=>fs.appendFileSync(process.env.CD_ESSAI_TRACE,n+' '+f+' '+Date.now()+'\\n');\n" +
      "t('debut');console.log('ligne 1 '+n);console.log('XDG '+n+' '+(process.env.XDG_DATA_HOME||'-')+' LP '+(process.env.LP_NUM_THREADS||'-'));\n" +
      'setTimeout(()=>{console.log(\'ligne 2 \'+n);console.log(\'ligne 3 \'+n);t(\'fin\');' + fin + '},' + ms + ');\n');
    suite('godot-engine', 900); // exclusive (ci/ci-jobs.cjs GODOT_EXCLUSIVES)
    suite('godot-lente', 1500);
    suite('godot-rapide', 200);
    suite('godot-moyenne', 700);
    suite('godot-rouge', 300, 'process.exit(3);');
    suite('godot-saute', 100, "console.log('ok 1 - rendu # SKIP SDK Godot requis');");
    const ordre = ['tests/godot-lente.cjs', 'tests/godot-engine.cjs', 'tests/godot-moyenne.cjs', 'tests/godot-rouge.cjs',
      'tests/godot-rapide.cjs', 'tests/godot-saute.cjs'];
    const list = path.join(dir, 'liste.txt');
    fs.writeFileSync(list, ordre.join('\n') + '\n');
    const lancer = places => {
      fs.writeFileSync(trace, '');
      const summary = path.join(dir, 'resume-' + places + '.md');
      const env = { ...process.env, [EXE]: '', [EXECUTABLE]: posix(godot), NODE_OPTIONS: '', GITHUB_STEP_SUMMARY: posix(summary),
        CD_ESSAI_TRACE: posix(trace), XDG_DATA_HOME: '/xdg-parent', CD_GODOT_PARALLEL: String(places) };
      delete env.LP_NUM_THREADS;
      const r = spawnSync('bash', [posix(path.join(dir, 'ci/run-godot-suites.sh')), posix(list), 'Essai'], { encoding: 'utf8', timeout: 120000, env });
      const evenements = fs.readFileSync(trace, 'utf8').trim().split('\n').map(l => { const [n, e, t] = l.split(' '); return { n, e, t: Number(t) }; });
      return { ...r, summary: fs.readFileSync(summary, 'utf8'), evenements };
    };
    const normal = r => ({
      status: r.status,
      pass: r.stdout.match(/^PASS \S+/gm).sort(),
      profil: r.stdout.match(/^CD_CPU_PROFILE suite=\S+ .*wall_s=/gm).map(l => l.match(/suite=\S+/)[0]).sort(),
      erreurs: r.stdout.match(/^::error file=\S+::Godot : [^,]+/gm).sort(),
      lignes: r.summary.split('\n').filter(l => l.startsWith('| tests/')).map(l => l.replace(/\| \d+ s \|/, '| N s |')),
      entete: r.summary.match(/### Essai : 6 suites, 2 échec\(s\), 0 échec\(s\) informatif\(s\)/)?.[0],
      sauts: r.summary.match(/Sauts déclarés .*: \d+/)[0]
    });
    const un = lancer(1), deux = lancer(2);
    assert.equal(un.status, 1, un.stdout + un.stderr);
    assert.deepEqual(normal(deux), normal(un), 'mêmes verdicts, lignes PASS et CD_CPU_PROFILE, même résumé');
    // Réserve R2 (21/12/2026) : mesures à deux places marquées, mesures en série inchangées.
    assert.ok(deux.stdout.match(/^CD_CPU_PROFILE .*$/gm).every(l => / places=2 /.test(l)), 'mesure à deux places non marquée');
    assert.ok(un.stdout.match(/^CD_CPU_PROFILE .*$/gm).every(l => !/places=/.test(l)), 'mesure en série modifiée');
    assert.equal(normal(un).pass.length, 4);
    assert.ok(normal(un).entete, 'en-tête du résumé : ' + un.summary);
    assert.match(un.summary, /godot-rouge\.cjs \| ECHEC \(3\)/);
    assert.match(un.summary, /godot-saute\.cjs \| ECHEC \(saut faute de moteur\)/);
    assert.match(deux.summary, /\(2 en parallèle, exclusives seules, mémoire réservée ≤ \d+ Mo\)/);
    assert.doesNotMatch(un.summary, /en parallèle/, 'une place : même en-tête qu’avant');
    for (const r of [un, deux]) {
      // Journal d'une suite d'un bloc : entre ::group::X et ::endgroup::, seulement les lignes de X.
      const blocs = r.stdout.split('::group::').slice(1);
      assert.equal(blocs.length, 6);
      for (const bloc of blocs) {
        const nom = bloc.match(/^tests\/(\S+)\.cjs/)[1];
        const corps = bloc.split('::endgroup::')[0];
        for (const autre of ordre.map(f => path.basename(f, '.cjs')).filter(n => n !== nom))
          assert.doesNotMatch(corps, new RegExp('ligne \\d ' + autre + '\\b'), autre + ' dans le bloc de ' + nom);
        assert.match(corps, new RegExp('ligne 1 ' + nom + '\\nXDG [^\\n]*\\nligne 2 ' + nom + '\\nligne 3 ' + nom + '\\n'));
      }
      // Résumé dans l'ordre de la liste.
      assert.deepEqual(r.summary.split('\n').filter(l => l.startsWith('| tests/')).map(l => l.split(' ')[1]), ordre);
    }
    // Une place : série stricte (aucun chevauchement), environnement inchangé.
    const intervalles = r => Object.values(r.evenements.reduce((m, e) => { (m[e.n] ||= { n: e.n })[e.e] = e.t; return m; }, {}));
    const chevauche = (a, b) => a.debut < b.fin && b.debut < a.fin;
    const i1 = intervalles(un);
    for (const a of i1) for (const b of i1) if (a !== b) assert.ok(!chevauche(a, b), 'une place : ' + a.n + ' et ' + b.n + ' ensemble');
    assert.match(un.stdout, /XDG godot-rapide [^\n]*\/xdg-parent LP -/); // Git Bash préfixe le chemin
    // Deux places : vrai parallélisme, l'exclusive seule, user:// propre à chaque suite, llvmpipe à deux fils.
    const i2 = intervalles(deux);
    assert.ok(i2.some(a => i2.some(b => a !== b && chevauche(a, b))), 'deux places : aucune suite simultanée');
    const engine = i2.find(a => a.n === 'godot-engine');
    for (const b of i2) if (b !== engine) assert.ok(!chevauche(engine, b), 'exclusive à côté de ' + b.n);
    const xdg = [...deux.stdout.matchAll(/^XDG (\S+) (\S+) LP (\S+)$/gm)];
    assert.equal(xdg.length, 6);
    for (const [, n, x, lp] of xdg) {
      assert.match(x, /\/suite\.[^/]+\/xdg-data$/, n);
      assert.equal(lp, '2', n);
    }
    assert.equal(new Set(xdg.map(m => m[2])).size, 6, 'un dossier user:// par suite');
    // Réglage invalide refusé.
    fs.writeFileSync(list, 'tests/godot-rapide.cjs\n');
    const env = { ...process.env, [EXECUTABLE]: posix(godot), NODE_OPTIONS: '', CD_GODOT_PARALLEL: '9' };
    assert.equal(spawnSync('bash', [posix(path.join(dir, 'ci/run-godot-suites.sh')), posix(list), 'Essai'], { encoding: 'utf8', env }).status, 2);
  } finally {
    fs.rmSync(dir, { recursive: true, force: true });
  }
});

// Réserve R2 (21/12/2026) : les mesures prises à plusieurs places (durées gonflées par la voisine) n'entrent jamais dans les
// poids de ci/suite-weights.json, donc jamais dans les limites « 2 × poids » ; le lanceur les marque « places=N ».
{
  const os = require('node:os');
  const { parseLogs, MULTI_PLACES } = require('../ci/suite-weights.cjs');
  const script = fs.readFileSync(path.join(__dirname, '..', 'ci/run-godot-suites.sh'), 'utf8');
  assert.ok(script.includes('suite=$test$places_champ ') && script.includes('places_champ=" places=$parallel"'), 'marque places=N absente du lanceur');
  const d = fs.mkdtempSync(path.join(os.tmpdir(), 'ci-places-'));
  try {
    fs.writeFileSync(path.join(d, 'job-1-2.log'), [
      'CD_CPU_PROFILE suite=tests/godot-a.cjs user_s=1 system_s=0 wall_s=100 cpu_pct=100% max_rss_kb=10',
      'CD_CPU_PROFILE suite=tests/godot-b.cjs places=2 user_s=1 system_s=0 wall_s=900 cpu_pct=100% max_rss_kb=10',
      'CD_CPU_PROFILE suite=tests/godot-c.cjs places=1 wall_s=50'].join('\n'));
    assert.deepEqual(parseLogs(d).samples, { 'tests/godot-a.cjs': { 1: 100 }, 'tests/godot-c.cjs': { 1: 50 } }, 'mesure à deux places relue');
    assert.ok(MULTI_PLACES.test('places=2') && MULTI_PLACES.test('places=12') && !MULTI_PLACES.test('places=1'));
  } finally { fs.rmSync(d, { recursive: true, force: true }); }
}
// Réserve R3 (21/12/2026) : suites qui réimportent via des liens vers native/godot, toujours seules.
// Suite à chrono en ms (godot-portraits-prechauffage, rouge à deux places le 21/12/2026) : seule, seuil inchangé. Toute suite
// Godot qui contrôle un chrono (« FAIL (chrono) ») doit être exclusive.
for (const f of fs.readdirSync(path.join(__dirname)).filter(n => /^godot-.*\.gd$/.test(n)))
  if (fs.readFileSync(path.join(__dirname, f), 'utf8').includes('FAIL (chrono)'))
    assert.ok(GODOT_EXCLUSIVES.includes('tests/' + f.replace(/\.gd$/, '.cjs')), f + ' contrôle un chrono : sa suite doit être exclusive');
for (const f of ['tests/godot-immersive-reception.cjs', 'tests/godot-ligne-retour-decision.cjs'])
  assert.ok(GODOT_EXCLUSIVES.includes(f), f + ' doit être exclusive');
