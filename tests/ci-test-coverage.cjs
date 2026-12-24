'use strict';
const { test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { execFileSync } = require('node:child_process');
const { allTestFiles, testFilesOnDisk, godotTestFiles, suitesForShard, planShards } = require('../ci/shard-tests.cjs');
const { GODOT_SHARD_COUNT } = require('../ci/ci-jobs.cjs');
const { classify, touchesGodot, readDiffs, diffsDeLaFusion, modifiedSuites, suitesForCoverage, suitesLisantGodot, temoinGodotUi, suiteIsolee } = require('../ci/test-coverage.cjs');

const modification = file => ({ file, status: 'M', oldMode: '100644', newMode: '100644' });
const coverage = (files, event = 'pull_request') => classify(event, [files.map(modification)]);

test('seules les présentations statiques reconnues et la documentation sont allégées', () => {
  assert.equal(coverage(['docs/reception.md', 'README.md']), 'documentation');
  assert.equal(coverage(['dist/style.css', 'dist/assets/menu-stadium.webp']), 'web');
  assert.equal(coverage(['dist/assets/club-atlas/castres-city.webp', 'dist/assets/club-atlas/manifest.json']), 'web');
  assert.equal(coverage(['native/godot/art/immersive08/stadium.png', 'native/godot/art/immersive08/manifest.json']), 'native-art');
  for (const file of [
    'dist/inconnu.css', 'dist/assets/inconnu.png', 'dist/game.js', 'dist/saves.js',
    'dist/index.html', 'data/competition.json',
    'docs/regen-bank-v2/player-trait-plan.json', 'docs/script.cjs',
    'tools/animation-pipeline/compare_skin.py', '.github/workflows/tests.yml', 'ci/test-coverage.cjs'
  ]) assert.equal(coverage([file]), 'full', file);
  // Interface Godot seule : couverture godot-ui depuis la décision de Léo du 21/12/2026 (complète avant).
  for (const file of ['native/godot/ui/immersive08/match_canvas.gd', 'native/godot/art/regen-bank-v2/catalogue.json'])
    assert.equal(coverage([file]), 'godot-ui', file);
  assert.equal(coverage(['dist/style.css', 'docs/reception.md']), 'full');
  assert.equal(coverage(['dist/style.css', 'native/godot/art/immersive08/stadium.png']), 'full');
  assert.equal(coverage(['dist/style.css', 'dist/saves.js']), 'full');
  assert.equal(coverage(['dist/style.css'], 'push'), 'full');
  assert.equal(coverage(['dist/style.css'], 'workflow_dispatch'), 'full');
  assert.equal(coverage([]), 'full');
  assert.equal(classify('pull_request', null), 'full');
});

test('un lot de management et sauvegardes comme la PR #424 reste complet', () => {
  assert.equal(coverage([
    'docs/deepen-market.md', 'dist/game.js', 'dist/saves.js', 'native/engine/worker.cjs',
    'native/godot/ui/immersive08/match_canvas.gd', 'dist/style.css'
  ]), 'full');
});

// Décision de Léo du 21/12/2026 : tests choisis selon les fichiers modifiés pour les PR qui ne touchent pas le moteur.
test('table diff -> couverture : godot-ui seulement pour une PR d’interface Godot, sinon complet', () => {
  const godotUi = [
    [['native/godot/ui/ecran_bureau.gd'], 'godot-ui'],
    [['tests/godot-bureau.gd'], 'godot-ui'],
    [['tests/helpers/contextual_flow.gd'], 'godot-ui'],
    [['native/godot/ui/ecran_bureau.tscn', 'tests/godot-bureau.cjs'], 'godot-ui'],
    [['native/godot/ui/ecran_bureau.gd', 'docs/bureau.md', 'README.md'], 'godot-ui'],
    [['tests/godot-bureau.cjs', 'docs/bureau.md'], 'godot-ui'],
    [['native/godot/art/immersive08/stadium.png', 'native/godot/ui/ecran_bureau.gd'], 'godot-ui'],
    // Inchangés : documentation seule, art natif seul.
    [['docs/bureau.md'], 'documentation'],
    [['native/godot/art/immersive08/stadium.png'], 'native-art'],
    // Moteur, dist, aides JS, CI, workflows, scripts, suite JS non Godot, .md hors docs/ : complet (règle prudente).
    [['native/godot/ui/ecran_bureau.gd', 'native/engine/worker.cjs'], 'full'],
    [['native/godot/ui/ecran_bureau.gd', 'dist/game.js'], 'full'],
    [['native/godot/ui/ecran_bureau.gd', 'tests/helpers/carriere-monde.cjs'], 'full'],
    [['native/godot/ui/ecran_bureau.gd', 'tests/helpers/godot-import-log.cjs'], 'full'],
    [['native/godot/ui/ecran_bureau.gd', 'ci/shard-tests.cjs'], 'full'],
    [['native/godot/ui/ecran_bureau.gd', '.github/workflows/tests.yml'], 'full'],
    [['native/godot/ui/ecran_bureau.gd', 'scripts/build-godot-prototype.py'], 'full'],
    // Suite JS citée par une autre (harnais, suite reprise ailleurs) : complet. Suite isolée : voir le test suivant.
    [['native/godot/ui/ecran_bureau.gd', 'tests/monde-harness.cjs'], 'full'],
    [['tests/monde-harness.cjs'], 'full'],
    [['tests/harness.cjs'], 'full'],
    [['tests/helpers/carriere-monde.cjs'], 'full'],
    [['native/godot/ui/ecran_bureau.gd', '.claude/skills/godot-ui-control/SKILL.md'], 'full'],
    [['native/godot/ui/ecran_bureau.gd', 'docs/script.cjs'], 'full'],
    [['native/godot/ui/ecran_bureau.gd', 'data/competition.json'], 'full'],
    [['native/godot/ui/ecran_bureau.gd', 'dist/style.css'], 'full'],
    [['tests/godot-bureau.cjs', 'tests/helpers/godot-x.cjs'], 'full']
  ];
  for (const [files, attendu] of godotUi) assert.equal(coverage(files), attendu, files.join(' + '));
  // Jamais hors pull_request : push, schedule et workflow_dispatch gardent tout.
  for (const event of ['push', 'schedule', 'workflow_dispatch'])
    assert.equal(coverage(['native/godot/ui/ecran_bureau.gd'], event), 'full', event);
  // Les deux diffs (base -> fusion, fourche -> tête) doivent être godot-ui ; un diff vide ou absent : complet.
  assert.equal(classify('pull_request', [[modification('native/godot/a.gd')], [modification('native/godot/a.gd')]]), 'godot-ui');
  assert.equal(classify('pull_request', [[modification('native/godot/a.gd')], [modification('native/engine/worker.cjs')]]), 'full');
  assert.equal(classify('pull_request', [[modification('native/godot/a.gd')], []]), 'full');
  // Renommage, retrait, mode exécutable ou lien : complet.
  const gd = modification('native/godot/ui/ecran_bureau.gd');
  for (const change of [{ ...gd, status: 'R100' }, { ...gd, status: 'D', newMode: '000000' }, { ...gd, newMode: '100755' },
    { ...gd, oldMode: '100755' }, { ...gd, newMode: '120000' }])
    assert.equal(classify('pull_request', [[change, modification('docs/bureau.md')]]), 'full', JSON.stringify(change));
  assert.equal(classify('pull_request', [[{ ...gd, status: 'A', oldMode: '000000' }]]), 'godot-ui');
});

// 22/12/2026 : une PR qui ne change que des suites que rien d'autre ne cite ne relance pas tout le mode rapide.
test('suites JS isolées : couverture godot-ui, suites modifiées et outillage de CI toujours lancés', t => {
  const isolee = file => file === 'tests/seule.cjs';
  const c = (files, event = 'pull_request') => classify(event, [files.map(modification)], { isolee });
  assert.equal(c(['tests/seule.cjs']), 'godot-ui');
  assert.equal(c(['tests/seule.cjs', 'native/godot/ui/x.gd', 'docs/x.md']), 'godot-ui');
  assert.equal(c(['tests/citee.cjs']), 'full');
  for (const autre of ['native/engine/worker.cjs', 'dist/game.js', 'ci/shard-tests.cjs', 'tests/helpers/x.cjs', 'scripts/x.cjs', 'dist/style.css'])
    for (const files of [['tests/seule.cjs', autre], [autre, 'tests/seule.cjs']]) assert.equal(c(files), 'full', files.join(' + '));
  for (const event of ['push', 'schedule', 'workflow_dispatch']) assert.equal(c(['tests/seule.cjs'], event), 'full', event);
  // Une suite modifiée, même lourde, tourne ; tout l'outillage de CI aussi.
  const all = allTestFiles();
  const lourde = 'tests/budget-rechargement-7.cjs';
  const selected = suitesForCoverage('godot-ui', all, { modifiees: [lourde] });
  assert.deepEqual([lourde, ...all.filter(f => f.startsWith('tests/ci-'))].filter(f => !selected.includes(f)), []);
  assert.deepEqual(suitesForCoverage('godot-ui', all).filter(f => !selected.includes(f)), []);

  // Recherche réelle, dans un petit dépôt : require, chemin en clair, chemin construit, script ; rien d'autre.
  const cwd = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-ci-isolee-'));
  t.after(() => fs.rmSync(cwd, { recursive: true, force: true }));
  const write = (file, content) => {
    fs.mkdirSync(path.dirname(path.join(cwd, file)), { recursive: true });
    fs.writeFileSync(path.join(cwd, file), content);
  };
  for (const nom of ['seule', 'requise', 'requise-2', 'nommee', 'construite', 'script', 'mesuree']) write('tests/' + nom + '.cjs', "// tests/" + nom + ".cjs\n");
  write('tests/autre.cjs', "require('./requise'); spawn(node, ['tests/nommee.cjs']); path.join(__dirname, 'construite.cjs'); require('../native/engine/seule.cjs');\n");
  write('tests/helpers/aide.cjs', "require('../requise-2.cjs');\n");
  write('scripts/outil.cjs', "require(path.join(racine, 'tests', 'script.cjs'));\n");
  write('tests/fixtures/ci/poids.json', '{"tests/mesuree.cjs": 12}\n');
  execFileSync('git', ['init', '-q'], { cwd });
  execFileSync('git', ['-c', 'core.autocrlf=false', 'add', '--all'], { cwd, stdio: 'ignore' });
  for (const [nom, attendu] of [['seule', true], ['mesuree', true], ['requise', false], ['requise-2', false], ['nommee', false], ['construite', false], ['script', false]])
    assert.equal(suiteIsolee('tests/' + nom + '.cjs', cwd), attendu, nom);
  assert.equal(suiteIsolee('tests/helpers/aide.cjs', cwd), false);
  assert.equal(suiteIsolee('tests/seule.cjs', os.tmpdir()), false, 'hors dépôt Git : règle prudente');
});

test('godot-ui : sous-ensemble des suites complètes, suites lisant Godot, lot témoin et suites modifiées', () => {
  const all = allTestFiles();
  const selected = suitesForCoverage('godot-ui', all);
  assert.deepEqual(selected.filter(suite => !all.includes(suite)), [], 'hors des suites complètes');
  assert.equal(new Set(selected).size, selected.length);
  assert.ok(selected.length < all.length / 2, 'sélection trop large : ' + selected.length);
  const temoin = temoinGodotUi();
  assert.ok(temoin.length >= 10, 'lot témoin trop court');
  assert.ok(temoin.includes('tests/base-names-leak.cjs'), 'règle des vrais noms dans le lot témoin');
  for (const suite of [...temoin, 'tests/ci-test-coverage.cjs', 'tests/saves.cjs', 'tests/world-reprise.cjs'])
    assert.ok(selected.includes(suite), suite);
  // Lot témoin court (mode rapide) : chaque suite ≤ 60 s, ≈ 10 min au total.
  const poids = JSON.parse(fs.readFileSync(path.join(__dirname, '../ci/suite-weights.json'), 'utf8')).js.weights;
  const total = temoin.reduce((somme, suite) => somme + (poids[suite] ?? 1), 0);
  for (const suite of temoin) assert.ok((poids[suite] ?? 1) <= 60, suite + ' sortirait du mode rapide');
  assert.ok(total >= 420 && total <= 900, 'lot témoin de ' + total + ' s');
  // Toute suite qui pilote le SDK est retenue (même critère que les jobs Godot).
  assert.deepEqual(godotTestFiles(all).filter(suite => !selected.includes(suite)), []);
  // Moteur pur : non retenu.
  assert.ok(!selected.includes('tests/budget-rechargement-7.cjs'));
  // Critère statique : la suite, ou une aide de tests/helpers/ qu’elle charge directement, lit native/godot ou un .gd.
  const sources = {
    'tests/a.cjs': "const f = 'native/godot/ui/x.gd';",
    'tests/b.cjs': "require('./helpers/lit-godot');",
    'tests/c.cjs': "require('./helpers/moteur.cjs');",
    'tests/d.cjs': 'const x = 1;',
    'tests/helpers/lit-godot.cjs': "module.exports = 'tests/godot-x.gd';",
    'tests/helpers/moteur.cjs': 'module.exports = 1;'
  };
  const read = file => { if (!(file in sources)) throw Object.assign(Error('absent'), { code: 'ENOENT' }); return sources[file]; };
  assert.deepEqual(suitesLisantGodot(['tests/a.cjs', 'tests/b.cjs', 'tests/c.cjs', 'tests/d.cjs'], read), ['tests/a.cjs', 'tests/b.cjs']);
  // Chemins construits, balayages de native/ ou de la racine, lecteurs de docs/ (vérificateur du 21/12/2026).
  const construits = {
    'tests/e.cjs': "const ART = path.join(__dirname, '..', 'native', 'godot', 'art');",
    'tests/f.cjs': 'const ui = path.resolve(ROOT, "native", "godot", "ui");',
    'tests/g.cjs': "walk(path.join(root, 'native'));",
    'tests/h.cjs': "const s = [...files('native', /x/)];",
    'tests/i.cjs': "(function walk(dir) {})(root); walk(root);",
    'tests/j.cjs': "execFileSync('git', ['ls-files', '-z']);",
    'tests/k.cjs': "const t = fs.readFileSync(path.join(root, 'docs', 'x.md'));",
    'tests/l.cjs': "const t = read('AGENTS.md');",
    'tests/m.cjs': "const d = path.join(__dirname, '..', 'native', 'engine'); fs.readdirSync(d);",
    'tests/n.cjs': "nativeSystems.domain('x'); const docsLocal = 1;"
  };
  assert.deepEqual(suitesLisantGodot(Object.keys(construits), file => construits[file]),
    ['tests/e.cjs', 'tests/f.cjs', 'tests/g.cjs', 'tests/h.cjs', 'tests/i.cjs', 'tests/j.cjs', 'tests/k.cjs', 'tests/l.cjs']);
  // require relatifs suivis de façon transitive dans tests/ ; outils qui lisent les suites Godot (vérificateur, 21/12/2026).
  const relies = {
    'tests/o.cjs': "require('./godot-ecran.cjs');",
    'tests/godot-ecran.cjs': 'module.exports = 1;',
    'tests/p.cjs': "require('./helpers/a');",
    'tests/helpers/a.cjs': "require('./b.cjs');",
    'tests/helpers/b.cjs': "module.exports = 'native/godot/ui/x.tscn';",
    'tests/q.cjs': "require('./r.cjs');",
    'tests/r.cjs': "require('./q.cjs');",
    'tests/s.cjs': "const { godotTestFiles } = require('../ci/shard-tests.cjs');",
    'tests/t.cjs': "require('../native/engine/worker.cjs');"
  };
  const lireRelies = file => { if (!(file in relies)) throw Object.assign(Error('absent'), { code: 'ENOENT' }); return relies[file]; };
  assert.deepEqual(suitesLisantGodot(['tests/o.cjs', 'tests/p.cjs', 'tests/q.cjs', 'tests/s.cjs', 'tests/t.cjs'], lireRelies),
    ['tests/o.cjs', 'tests/p.cjs', 'tests/s.cjs']);
  for (const suite of ['tests/career-final-fixes.cjs', 'tests/career-final-fixes-clock.cjs', 'tests/career-final-fixes-clock-2.cjs',
    'tests/ci-shard-replay.cjs', 'tests/ci-godot-garde.cjs', 'tests/ci-godot-sdk.cjs', 'tests/ci-sharding.cjs'])
    assert.ok(selected.includes(suite), suite);
  for (const suite of ['tests/base-names-leak.cjs', 'tests/competitions-couleurs-logos.cjs', 'tests/identite-manager.cjs',
    'tests/agent-skills-kit.cjs', 'tests/governance-exclusive.test.cjs', 'tests/jeu-base-sans-nom-reel.cjs'])
    assert.ok(selected.includes(suite), suite);
  // Suite modifiée par la PR : toujours retenue, même sans lien statique avec Godot.
  assert.ok(suitesForCoverage('godot-ui', all, { modifiees: ['tests/budget-rechargement-7.cjs'] }).includes('tests/budget-rechargement-7.cjs'));
  // Suite témoin absente : erreur, jamais une liste tronquée.
  assert.throws(() => suitesForCoverage('godot-ui', all.filter(suite => suite !== 'tests/saves.cjs')), /absente/i);
  // Les lots en couverture ciblée peuvent rester vides, mais toutes les suites sont réparties.
  const plan = planShards(selected);
  assert.deepEqual(plan.flat().sort(), selected.slice().sort());
});

// Garde-fou indépendant du critère de ci/test-coverage.cjs (motifs plus larges, écrits à part) : toute suite JS qui
// semble lire native/godot (chaîne directe ou chemin construit) ou balayer native/ ou la racine doit être retenue en
// godot-ui. Une nouvelle suite qui échappe au critère rend ce test rouge ; exception seulement après lecture.
test('balayage : aucune suite qui lit native/godot ou balaie native/ n’échappe à godot-ui', () => {
  const exceptionsVerifiees = new Map([
    // Cite international-native.cjs (moteur) et ne liste que le dossier de données de la carrière de test.
    ['tests/semaine-doublon.cjs', 'native/engine et dossier temporaire seulement'],
    // Lit les workflows et les scripts de ci/ (couverture complète s'ils changent), jamais les suites Godot ni native/godot :
    // les noms godot-garde et shard-tests n'y sont que du texte attendu dans le YAML.
    ['tests/ci-report.cjs', 'workflows et ci/ seulement']
  ]);
  const all = allTestFiles();
  const retenues = new Set(suitesForCoverage('godot-ui', all));
  const lister = /readdirSync|readdir\(|opendirSync|ls-files|globSync|fs\.glob\b/;
  const manquees = [];
  for (const suite of all) {
    if (retenues.has(suite) || exceptionsVerifiees.has(suite)) continue;
    const source = fs.readFileSync(path.join(__dirname, '..', suite), 'utf8');
    const sansMoteur = source.replace(/native\/engine|native['"`]\s*,\s*['"`]engine/g, '');
    const litGodot = /native[\s'"`/,+.]*godot/i.test(source) || /\.gd['"`\s)]/.test(source);
    const balaieNative = lister.test(source) && /native(?![A-Za-z-])/.test(sansMoteur);
    const balaieRacine = lister.test(source) &&
      /__dirname\s*,\s*['"`]\.\.\/?['"`]\s*\)|resolve\(\s*__dirname\s*,\s*['"`]\.\.['"`]\s*\)/.test(source);
    // Outils de CI qui lisent les suites Godot (liste de tests/, sélection, plan des lots, garde, pilotage du SDK).
    const litSuitesGodot = /tests\/godot-|['"`]godot-['"`]|ci\/shard-tests|godot-garde/.test(source) ||
      (/readdirSync/.test(source) && /['"`](?:\.\.\/)?tests['"`\/]/.test(source));
    // require relatif (dans tests/) vers une suite Godot ou vers un fichier qui cite native/godot ou un .gd.
    const chargeGodot = [...source.matchAll(/require\(\s*['"`](\.\.?\/[^'"`]+)['"`]\s*\)/g)].some(([, cible]) => {
      const fichier = path.join(path.dirname(path.join(__dirname, '..', suite)), cible.replace(/(?<!\.c?js)$/, '.cjs'));
      // Seuls les fichiers de tests/ comptent : le moteur (native/engine, dist) ne cite native/godot qu'en commentaire
      // (vérifié le 21/12/2026) et une PR qui le touche est en couverture complète.
      if (!fichier.startsWith(__dirname + path.sep)) return false;
      if (/[\\/]godot-[^\\/]*\.cjs$/.test(fichier)) return true;
      try { return /native[\s'"`/,+.]*godot|\.gd['"`\s)]/i.test(fs.readFileSync(fichier, 'utf8')); } catch { return false; }
    });
    if (litGodot || balaieNative || balaieRacine || litSuitesGodot || chargeGodot) manquees.push(suite);
  }
  assert.deepEqual(manquees, [], 'suites qui lisent Godot sans être retenues en godot-ui');
  for (const suite of exceptionsVerifiees.keys()) assert.ok(all.includes(suite), 'exception périmée : ' + suite);
});

test('ajouts réguliers admis, retraits, renommages et changements de mode exhaustifs', () => {
  const image = modification('native/godot/art/immersive08/new-hero.png');
  const assess = change => classify('pull_request', [[change]]);
  assert.equal(assess({ ...image, status: 'A', oldMode: '000000' }), 'native-art');
  assert.equal(assess({ ...image, status: 'D', newMode: '000000' }), 'full');
  assert.equal(assess({ ...image, status: 'R100' }), 'full');
  assert.equal(assess({ ...image, status: 'C100' }), 'full');
  assert.equal(assess({ ...image, newMode: '100755' }), 'full');
  assert.equal(assess({ ...image, newMode: '120000' }), 'full');
});

test('diff Git complet des parents réels, y compris un chemin déjà corrigé dans main', t => {
  const cwd = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-ci-diff-'));
  t.after(() => fs.rmSync(cwd, { recursive: true, force: true }));
  const git = (...args) => execFileSync('git', ['-c', 'user.name=CI', '-c', 'user.email=ci@example.test',
    '-c', 'commit.gpgsign=false', ...args], { cwd, encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'] });
  const write = (file, content) => {
    fs.mkdirSync(path.dirname(path.join(cwd, file)), { recursive: true });
    fs.writeFileSync(path.join(cwd, file), content);
  };
  const commit = title => {
    git('add', '--all');
    git('commit', '-m', title);
    return git('rev-parse', 'HEAD').trim();
  };
  git('init', '-b', 'main');
  write('dist/style.css', 'body { color: red }\n');
  write('dist/saves.js', 'const version = 1;\n');
  write('docs/réception du jeu.md', '# Réception\n');
  const fork = commit('base commune');
  git('switch', '-c', 'pr');
  write('docs/réception du jeu.md', '# Réception mise à jour\n');
  let head = commit('documentation');
  git('switch', 'main');
  git('merge', '--no-ff', '--no-edit', 'pr');
  let diffs = readDiffs({ event: 'pull_request', base: fork, head }, git);
  assert.equal(classify('pull_request', diffs), 'documentation');
  assert.equal(diffs[0][0].file, 'docs/réception du jeu.md');
  assert.equal(readDiffs({ event: 'pull_request', base: head, head: fork }, git), null);

  git('switch', '-c', 'style', fork);
  write('dist/style.css', 'body { color: blue }\n');
  head = commit('style');
  git('switch', '-c', 'test-style', fork);
  git('merge', '--no-ff', '--no-edit', 'style');
  diffs = readDiffs({ event: 'pull_request', base: fork, head }, git);
  assert.equal(classify('pull_request', diffs), 'web');

  git('switch', 'style');
  write('dist/saves.js', 'const version = 2;\n');
  head = commit('save');
  git('switch', '-c', 'target', fork);
  write('dist/saves.js', 'const version = 2;\n');
  const base = commit('save aussi dans main');
  git('merge', '--no-ff', '--no-edit', 'style');
  diffs = readDiffs({ event: 'pull_request', base, head }, git);
  assert.deepEqual(diffs[0].map(change => change.file), ['dist/style.css']);
  assert.equal(classify('pull_request', diffs), 'full');
  assert.equal(classify('push', readDiffs({ event: 'push', before: base }, git)), 'full');

  const cli = path.join(__dirname, '../ci/test-coverage.cjs');
  const output = path.join(cwd, '.git', 'coverage-output.txt');
  const classifyCheckout = (event, env) => {
    fs.writeFileSync(output, '');
    execFileSync(process.execPath, [cli], {
      cwd, env: { ...process.env, EVENT_NAME: event, GITHUB_OUTPUT: output, ...env }
    });
    return fs.readFileSync(output, 'utf8');
  };
  assert.equal(classifyCheckout('pull_request', { PR_BASE: base, PR_HEAD: head }), 'coverage=full\ngodot=false\ntests_modifies=\n');
  assert.equal(classifyCheckout('push', { BEFORE: base }), 'coverage=full\ngodot=false\ntests_modifies=\n');
  assert.equal(classifyCheckout('workflow_dispatch', {}), 'coverage=full\ngodot=false\ntests_modifies=\n');

  // Main a avancé depuis l'événement : la base annoncée n'est plus le parent de la fusion de test. La couverture reste
  // complète, mais une suite ajoutée par la PR reste dans les suites modifiées (sinon le mode rapide ne la joue pas).
  git('switch', '-c', 'pr-suite', fork);
  write('tests/godot-nouvelle.cjs', "require('./helpers/x');\n");
  head = commit('suite ajoutée');
  git('switch', '-c', 'main-avance', fork);
  write('dist/style.css', 'body { color: green }\n');
  commit('main avance');
  git('merge', '--no-ff', '--no-edit', 'pr-suite');
  assert.equal(readDiffs({ event: 'pull_request', base: fork, head }, git), null);
  assert.deepEqual(modifiedSuites(diffsDeLaFusion({ event: 'pull_request', head }, git), cwd), ['tests/godot-nouvelle.cjs']);
  assert.equal(diffsDeLaFusion({ event: 'push', head }, git), null);
  assert.equal(classifyCheckout('pull_request', { PR_BASE: fork, PR_HEAD: head }), 'coverage=full\ngodot=true\ntests_modifies=tests/godot-nouvelle.cjs\n');

  git('switch', '-c', 'renamed', fork);
  git('mv', 'docs/réception du jeu.md', 'docs/rapport.md');
  head = commit('renommage documentaire');
  git('switch', '-c', 'target-rename', fork);
  git('merge', '--no-ff', '--no-edit', 'renamed');
  diffs = readDiffs({ event: 'pull_request', base: fork, head }, git);
  assert.equal(classify('pull_request', diffs), 'full');
  assert.deepEqual(diffs[0].map(change => change.status).sort(), ['A', 'D']);
});

test('chaque profil utile est réparti sans perte et le complet découvre toutes les suites', () => {
  const all = allTestFiles();
  assert.deepEqual(suitesForCoverage('full', all), all);
  assert.ok(all.includes('tests/v60-press-relations.cjs'));
  assert.ok(all.includes('tests/v61-board-calendar.cjs'));
  for (const [profile, mandatory] of [
    ['web', ['offline', 'main-menu-v3', 'godot-assets', 'ui01-integration']],
    ['native-art', ['godot-assets', 'premium-editorial']]
  ]) {
    const selected = suitesForCoverage(profile, all);
    assert.ok(selected.length < all.length / 4, profile);
    const plan = planShards(selected);
    assert.deepEqual(plan.flat().sort(), selected.slice().sort(), profile);
    // Moins de suites que de shards : seuls les derniers shards peuvent rester vides.
    assert.ok(plan.filter(shard => shard.length > 0).length === Math.min(plan.length, selected.length), profile);
    for (const test of mandatory) assert.ok(selected.includes('tests/' + test + '.cjs'), test);
    assert.ok(!selected.includes('tests/native-academy-integrated-long.cjs'), profile);
  }
  assert.throws(() => suitesForCoverage('unknown', all), /couverture/i);
  assert.throws(() => suitesForCoverage('web', all.filter(file => file !== 'tests/offline.cjs')), /absente/i);
});

test('les fichiers Godot rendent les jobs Godot obligatoires, les autres non', () => {
  for (const file of [
    'native/godot/main.gd', 'native/godot/ui/immersive08/coach_canvas.gd', 'native/godot/art/immersive08/stadium.png',
    'tests/godot-immersive08.gd', 'tests/godot-guide.cjs', 'tests/helpers/contextual_flow.gd', 'tests/helpers/godot-import-log.cjs',
    'ci/run-godot-suites.sh', 'ci/godot-garde.txt', 'ci/godot-env.cjs', 'ci/shard-tests.cjs', 'ci/suite-weights.json', 'ci/legacy-modes.cjs',
    'scripts/build-godot-prototype.py', '.github/workflows/tests.yml'
  ]) assert.equal(touchesGodot(file), true, file);
  for (const file of [
    'dist/game.js', 'dist/style.css', 'docs/reception.md', 'README.md', 'tests/offline.cjs', 'tests/helpers/carriere-monde.cjs',
    'native/engine/worker.cjs', 'ci/quick-check.cjs', '.github/workflows/godot-sdk.yml'
  ]) assert.equal(touchesGodot(file), false, file);
});

// Trou du 02/12/2026 (accord de Léo via le directeur) : des suites qui pilotent le SDK sans s'appeler
// tests/godot-* ne déclenchaient pas les jobs Godot ; leur partie jeu, sautée dans les lots « Suites », comptait PASS.
test('une PR qui ne change qu’une suite pilotant le SDK, quel que soit son nom, rend les jobs Godot obligatoires', t => {
  const suite = 'tests/small-window-contracts.cjs';
  const cwd = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-ci-godot-'));
  t.after(() => fs.rmSync(cwd, { recursive: true, force: true }));
  const git = (...args) => execFileSync('git', ['-c', 'user.name=CI', '-c', 'user.email=ci@example.test',
    '-c', 'commit.gpgsign=false', '-c', 'core.autocrlf=false', ...args], { cwd, encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'] });
  git('init', '-b', 'main');
  fs.mkdirSync(path.join(cwd, 'tests'));
  fs.copyFileSync(path.join(__dirname, '..', suite), path.join(cwd, suite));
  git('add', '--all');
  git('commit', '-m', 'base');
  const base = git('rev-parse', 'HEAD').trim();
  git('switch', '-c', 'pr');
  fs.appendFileSync(path.join(cwd, suite), '\n// retouche\n');
  git('commit', '-am', 'suite seule');
  const head = git('rev-parse', 'HEAD').trim();
  git('switch', 'main');
  git('merge', '--no-ff', '--no-edit', 'pr');
  const output = path.join(cwd, '.git', 'coverage-output.txt');
  fs.writeFileSync(output, '');
  execFileSync(process.execPath, [path.join(__dirname, '../ci/test-coverage.cjs')], {
    cwd, env: { ...process.env, EVENT_NAME: 'pull_request', PR_BASE: base, PR_HEAD: head, GITHUB_OUTPUT: output }
  });
  // Dans ce petit dépôt, rien ne cite la suite : godot-ui (22/12/2026), jobs Godot toujours obligatoires.
  assert.equal(fs.readFileSync(output, 'utf8'), 'coverage=godot-ui\ngodot=true\ntests_modifies=' + suite + '\n');
});

test('garde : chaque suite qui pilote le SDK, seule dans un diff, déclenche les jobs Godot qui l’exécutent', t => {
  // Parcours de toutes les suites de tests/, par le contenu (même critère que les jobs Godot), sans liste à la main.
  const sdk = godotTestFiles(testFilesOnDisk());
  assert.ok(sdk.includes('tests/small-window-contracts.cjs') && sdk.length > 100, 'parcours vide ou tronqué');
  assert.deepEqual(sdk.filter(file => !touchesGodot(file)), [], 'suites pilotant le SDK sans jobs Godot');
  // Les jobs déclenchés l’exécutent, même en mode rapide et quel que soit son poids ; les lots « Suites » la gardent.
  const avant = ['CD_RAPIDE', 'CD_RAPIDE_TESTS'].map(cle => [cle, process.env[cle]]);
  t.after(() => {
    for (const [cle, valeur] of avant) if (valeur === undefined) delete process.env[cle]; else process.env[cle] = valeur;
  });
  const actives = godotTestFiles();
  process.env.CD_RAPIDE = '1';
  process.env.CD_RAPIDE_TESTS = actives.join(' ');
  const jobs = Array.from({ length: GODOT_SHARD_COUNT }, (_, i) => suitesForShard(i + 1, 'godot')).flat();
  assert.deepEqual(jobs.sort(), actives.slice().sort());
  const lots = suitesForCoverage('full', allTestFiles());
  assert.deepEqual(actives.filter(file => !lots.includes(file)), []);
  // Une suite nouvelle est reconnue par son contenu ; sans pilotage du SDK ou supprimée, elle ne l’est pas.
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-ci-sdk-'));
  t.after(() => fs.rmSync(racine, { recursive: true, force: true }));
  fs.mkdirSync(path.join(racine, 'tests'));
  // Chaîne coupée : écrite d’un bloc, cette suite-ci passerait elle-même pour une suite Godot.
  const lecture = 'const exe = process' + '.env.CD_GODOT_';
  fs.writeFileSync(path.join(racine, 'tests/nouvelle-exe.cjs'), lecture + 'EXE;\n');
  fs.writeFileSync(path.join(racine, 'tests/nouvelle-executable.cjs'), lecture + 'EXECUTABLE;\n');
  fs.writeFileSync(path.join(racine, 'tests/nouvelle-js.cjs'), 'const exe = null;\n');
  assert.equal(touchesGodot('tests/nouvelle-exe.cjs', racine), true);
  assert.equal(touchesGodot('tests/nouvelle-executable.cjs', racine), true);
  assert.equal(touchesGodot('tests/nouvelle-js.cjs', racine), false);
  assert.equal(touchesGodot('tests/supprimee.cjs', racine), false);
});
