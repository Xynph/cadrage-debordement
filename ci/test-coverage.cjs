'use strict';
const fs = require('node:fs');
const path = require('node:path');
const { execFileSync } = require('node:child_process');
const { selectTests } = require('./select-tests.cjs');

const SHA = /^[0-9a-f]{40}$/;
const TEST_GDSCRIPT = /^tests\/(?:[A-Za-z0-9._-]+\/)*[A-Za-z0-9._-]+\.gd$/;
const isTestSuite = file => /^tests\/[A-Za-z0-9._-]+\.cjs$/.test(file) && file !== 'tests/harness.cjs';
const ROOT_DOCS = new Set(['AGENTS.md', 'README.md', 'DEVELOPPEMENT.md']);
const WEB_STYLES = new Set([
  'art-direction-v4', 'finance-v2', 'lnr-career', 'lnr05-evidence-center', 'main-menu-v3',
  'matchday-center', 'matchday-lineup', 'matchday-matchplan', 'premium-editorial',
  'premium-squad', 'premium-v4', 'premium-v49', 'squad-health-center', 'style',
  'ui01-integration', 'ui02-player-components', 'ui03-scout-components',
  'ui04-academy-components', 'v17-unified-pc'
].map(name => 'dist/' + name + '.css'));

function pathCoverage(file) {
  if (ROOT_DOCS.has(file) || /^docs\/.+\.(?:md|txt|png|webp|jpe?g)$/.test(file)) return 'documentation';
  if (WEB_STYLES.has(file) ||
      /^dist\/assets\/(?:club-atlas|editorial)\/(?:[a-z0-9-]+\.webp|manifest\.json)$/.test(file) ||
      /^dist\/assets\/(?:menu-(?:stadium|rugby-ball)[a-z0-9-]*|premium-v4-matchday)\.(?:webp|png|svg)$/.test(file) ||
      /^dist\/fonts\/(?:editorial\/)?[a-zA-Z0-9-]+\.(?:ttf|woff2)$/.test(file)) return 'web';
  if (/^native\/godot\/art\/immersive08\/(?:[a-z0-9-]+\.png|(?:generated-)?manifest\.json)$/.test(file) ||
      /^native\/godot\/(?:ui\/immersive08\/)?fonts\/[a-zA-Z0-9-]+\.ttf$/.test(file)) return 'native-art';
  return 'full';
}

// Fichiers Godot : jeu natif, suites Godot (tests/godot-*, leurs aides), lanceurs et plan des shards Godot,
// préparation du projet, plus toute suite de tests/ qui pilote le SDK, quel que soit son nom.
// Un changement qui en touche un rend les jobs Godot obligatoires pour « Validation CI ».
const GODOT_PATHS = [
  /^native\/godot\//, /^tests\/godot-/, /^tests\/helpers\/(?:godot-[^/]*|[^/]*\.gd)$/,
  /^ci\/(?:godot-[a-z-]+\.(?:cjs|json|txt)|run-godot-[a-z]+\.(?:sh|cjs)|shard-tests\.cjs|suite-weights\.json|legacy-modes\.cjs)$/,
  /^scripts\/build-godot-prototype\.py$/, /^\.github\/workflows\/tests\.yml$/
];
const REPO = path.resolve(__dirname, '..');
// Reconnue par son contenu, avec le critère des jobs Godot (godotTestFiles) : aucune liste à la main
// (accord de Léo via le directeur, 02/12/2026). Suite supprimée : plus rien à exécuter.
function suitePiloteGodot(file, root) {
  if (!isTestSuite(file)) return false;
  let source;
  try { source = fs.readFileSync(path.join(root, file), 'utf8'); }
  catch (error) { if (error.code === 'ENOENT') return false; throw error; }
  // Chargé à l'appel : shard-tests.cjs charge lui-même ce module.
  return require('./shard-tests.cjs').godotTestFiles([file], () => source).length > 0;
}
const touchesGodot = (file, root = REPO) => TEST_GDSCRIPT.test(file) ||
  GODOT_PATHS.some(pattern => pattern.test(file)) || suitePiloteGodot(file, root);

// Couverture « godot-ui » (décision de Léo, 21/12/2026) : PR qui ne touche que l'interface Godot. Fichiers admis :
// jeu natif (native/godot/**), suites Godot (tests/godot-*.cjs), scripts GDScript de tests/ (aides comprises), et la
// documentation au sens de pathCoverage (docs/*.md|txt|images, AGENTS.md, README.md, DEVELOPPEMENT.md). Tout autre
// fichier (moteur, dist, tests/helpers/*.cjs, ci/, .github/, scripts/, une suite JS citée ailleurs, un .md hors docs/ que des
// suites relisent, comme .claude/skills/) garde la couverture complète : règle prudente de l'analyse du 21/12/2026.
const isGodotUiFile = file => /^native\/godot\//.test(file) || /^tests\/godot-[A-Za-z0-9._-]+\.cjs$/.test(file) ||
  TEST_GDSCRIPT.test(file);

// Suites JS isolées (22/12/2026, même décision de Léo : tests choisis selon les fichiers, PR sans moteur) : une suite de tests/
// que RIEN d'autre ne cite (autre suite, aide, script, outil) ne change que son propre résultat. Une PR qui ne modifie que de
// telles suites, avec ou sans interface Godot, prend la couverture godot-ui : ses suites tournent toujours, quel que soit leur
// poids, avec toutes les suites tests/ci-*.cjs (elles lisent la liste des suites). Une suite citée ailleurs (harnais comme
// tests/monde-harness.cjs, suite reprise par une autre) garde la couverture complète, comme les aides de tests/helpers/.
// Hors recherche : mesures de tests/fixtures/ci, suites tests/ci-*.cjs (toujours lancées), documentation, et ci/ (budgets et
// listes, lus par les suites tests/ci-*.cjs).
function suiteIsolee(file, root = REPO) {
  if (!isTestSuite(file)) return false;
  const nom = path.posix.basename(file, '.cjs').replace(/[.]/g, '\\.');
  const cherche = (motif, ...chemins) => {
    try {
      return execFileSync('git', ['grep', '-lE', '-e', motif, '--', ...chemins, ':(exclude)' + file], { cwd: root, encoding: 'utf8',
        stdio: ['ignore', 'pipe', 'pipe'], maxBuffer: 32 * 1024 * 1024 }) !== '';
    } catch (error) {
      if (error.status === 1) return false; // aucune ligne trouvée
      return true; // recherche impossible : règle prudente, couverture complète
    }
  };
  const Q = '[\'"`]';
  return !cherche('(^|[\'"`( ]|\\./|tests/)' + nom + '\\.cjs|(\\./|tests/)' + nom + Q,
    'tests', ':(exclude)tests/fixtures/ci', ':(exclude)tests/ci-*.cjs', ':(exclude)*.md') &&
    !cherche('tests' + Q + '?[/, ]+' + Q + '?' + nom + '(\\.cjs|' + Q + ')', 'scripts', 'tools', 'native/engine', 'offline', 'dist/*.js', ':(exclude)*.md');
}

function classify(event, diffs, { isolee = suiteIsolee } = {}) {
  if (event !== 'pull_request' || !diffs?.length || diffs.some(diff => !diff.length)) return 'full';
  const modes = new Set();
  let godotUi = true, godotFile = false, suiteJs = false;
  for (const { file, status, oldMode, newMode } of diffs.flat()) {
    if (newMode !== '100644' ||
        !((status === 'A' && oldMode === '000000') || (status === 'M' && oldMode === newMode))) return 'full';
    if (/[\u0000-\u001f\u007f\\]/.test(file)) return 'full';
    const mode = pathCoverage(file);
    modes.add(mode);
    if (isGodotUiFile(file)) godotFile = true;
    else if (mode !== 'documentation' && godotUi) {
      if (isolee(file)) suiteJs = true;
      else godotUi = false;
    }
  }
  // Une seule couverture allégée (documentation, web, native-art) : inchangé.
  if (modes.size === 1 && !modes.has('full')) return [...modes][0];
  return godotUi && (godotFile || suiteJs) ? 'godot-ui' : 'full';
}

function runGit(...args) {
  const data = execFileSync('git', args, { stdio: ['ignore', 'pipe', 'pipe'], maxBuffer: 32 * 1024 * 1024 });
  return new TextDecoder('utf-8', { fatal: true }).decode(data);
}

function diffBetween(git, from, to) {
  // Sans détection de renommage, le retrait de la source reste visible.
  const fields = git('diff', '--raw', '-z', '--no-abbrev', '--no-renames',
    '--ignore-submodules=none', '--no-ext-diff', from, to, '--').split('\0');
  if (fields.pop() !== '' || fields.length % 2 !== 0) throw Error('Diff Git incomplet');
  const changes = [];
  for (let i = 0; i < fields.length; i += 2) {
    const entry = /^:([0-7]{6}) ([0-7]{6}) [0-9a-f]{40} [0-9a-f]{40} ([A-Z])$/.exec(fields[i]);
    if (!entry || !fields[i + 1]) throw Error('Entrée de diff Git invalide');
    const [, oldMode, newMode, status] = entry;
    changes.push({ file: fields[i + 1], status, oldMode, newMode });
  }
  return changes;
}

function readDiffs({ event, base, head, before }, git = runGit) {
  try {
    if (event === 'pull_request' && SHA.test(base) && SHA.test(head)) {
      const parents = git('rev-list', '--parents', '-n', '1', 'HEAD').trim().split(' ');
      if (parents.length !== 3 || parents[1] !== base || parents[2] !== head) return null;
      const fork = git('merge-base', '--all', base, head).trim();
      if (!SHA.test(fork)) return null;
      // Un changement de la PR peut déjà être présent dans main. Les deux
      // diffs doivent permettre le même niveau de couverture.
      return [diffBetween(git, base, parents[0]), diffBetween(git, fork, head)];
    }
    if (event === 'push' && SHA.test(before) && !/^0+$/.test(before)) {
      return [diffBetween(git, before, 'HEAD')];
    }
  } catch (error) {
    console.warn('Diff Git indisponible, couverture complète : ' + error.message);
  }
  return null;
}

// Main a avancé entre l'événement de la PR et la fusion de test : la base de l'événement n'est plus le premier parent de
// la fusion extraite, readDiffs rend null (couverture complète) et la liste des suites modifiées resterait vide, si bien
// qu'en mode rapide aucune suite Godot modifiée ou ajoutée par la PR ne serait jouée. Diff de la tête contre la base
// réellement fusionnée, pour cette liste seulement : la couverture reste complète.
function diffsDeLaFusion({ event, head }, git = runGit) {
  try {
    if (event !== 'pull_request' || !SHA.test(head)) return null;
    const parents = git('rev-list', '--parents', '-n', '1', 'HEAD').trim().split(' ');
    if (parents.length !== 3 || parents[2] !== head) return null;
    const fork = git('merge-base', '--all', parents[1], head).trim();
    if (!SHA.test(fork)) return null;
    return [diffBetween(git, parents[1], parents[0]), diffBetween(git, fork, head)];
  } catch (error) {
    console.warn('Diff de la fusion indisponible : ' + error.message);
    return null;
  }
}

// Suites JS qui peuvent lire les fichiers d'une PR godot-ui (critère statique prudent) : leur source, ou celle d'une aide
// de tests/helpers/ qu'elle charge directement par require, satisfait l'un des motifs ci-dessous.
const Q = '[\'"`]';
const LIT_GODOT_MOTIFS = Object.freeze([
  // native/godot écrit en clair, un fichier .gd, le pilotage du SDK.
  /native\/godot/, /\.gd\b/, /\bprocess\.env\.CD_GODOT_EXE(?:CUTABLE)?\b/,
  // Chemin construit : path.join(ROOT, 'native', 'godot', …), '../native', 'godot', 'native/' + 'godot'.
  new RegExp(Q + '(?:\\.\\.\\/)*native\\/?' + Q + '\\s*,\\s*' + Q + 'godot'),
  new RegExp('native\\/' + Q + '\\s*\\+\\s*' + Q + 'godot'),
  // native/ entier (balayage : path.join(root, 'native'), files('native', …)), sauf native/engine seul.
  new RegExp(Q + '(?:\\.\\.\\/)*native\\/?' + Q + '(?!\\s*,\\s*' + Q + 'engine' + Q + ')'),
  // Racine du dépôt balayée : walk(root), readdirSync(ROOT, …), git ls-files, ou liste de dossier avec la racine
  // path.resolve(__dirname, '..') dans la même suite.
  /\b(?:readdirSync|readdir|opendirSync|walk|fouiller|parcourir)\(\s*(?:root|ROOT|REPO|REPO_ROOT|repoRoot|racine|RACINE)\s*[,)]/,
  /\bls-files\b/,
  /^(?=[\s\S]*\b(?:readdirSync|opendirSync)\b)[\s\S]*__dirname\s*,\s*['"`]\.\.\/?['"`]\s*\)/,
  // Documentation : une PR godot-ui peut toucher docs/ et les .md de la racine ; leurs lecteurs tournent toujours
  // (11 suites, 0,5 min, mesuré le 21/12/2026), plus simple et aussi sûr qu'une sélection selon le diff.
  new RegExp(Q + '\\/?(?:\\.\\.\\/)*docs(?:\\/|' + Q + ')'), /\b(?:AGENTS|README|DEVELOPPEMENT|CLAUDE)\.md\b/,
  // Contenu des suites Godot (tests/godot-*.cjs) lu par les outils de CI : pilotage du SDK, garde, plan des lots. Une PR
  // godot-ui qui change une suite Godot relance ces suites (vérificateur du 21/12/2026).
  /\b(?:godotTestFiles|gardeSuites|suitesForShard|testFilesOnDisk|allTestFiles|modifiedSuites)\b|tests\/godot-|godot-garde\.txt|shard-tests(?:\.cjs)?['"`]/
]);
// Fichier de tests/ qu'une PR godot-ui peut modifier : il rend liées les suites qui le chargent.
const FICHIER_GODOT_UI = /^tests\/godot-[A-Za-z0-9._-]+\.cjs$/;
const LIT_GODOT = { test: source => LIT_GODOT_MOTIFS.some(motif => motif.test(source)) };
const readRepo = file => fs.readFileSync(path.join(REPO, file), 'utf8');
// Les require relatifs restés dans tests/ (aides, autres suites comme ./godot-career-final-fixes.cjs) sont suivis de façon
// transitive : une suite est liée si elle-même ou un fichier qu'elle charge, directement ou non, satisfait un motif ou est
// une suite Godot (tests/godot-*.cjs).
function suitesLisantGodot(all, read = readRepo) {
  const lie = new Map();
  const sourceDe = file => {
    try { return read(file); } catch (error) { if (error.code === 'ENOENT') return null; throw error; }
  };
  const estLie = (file, pile = new Set()) => {
    if (lie.has(file)) return lie.get(file);
    if (pile.has(file)) return false; // cycle : décidé par le premier fichier de la pile
    pile.add(file);
    const source = sourceDe(file);
    let resultat = false;
    if (source !== null) {
      resultat = FICHIER_GODOT_UI.test(file) || LIT_GODOT.test(source);
      for (const [, cible] of resultat ? [] : source.matchAll(/require\(\s*['"`](\.\.?\/[^'"`]+)['"`]\s*\)/g)) {
        let dep = path.posix.normalize(path.posix.join(path.posix.dirname(file), cible));
        if (!dep.startsWith('tests/')) continue;
        if (!/\.(?:c?js|json)$/.test(dep)) dep += '.cjs';
        if (estLie(dep, pile)) { resultat = true; break; }
      }
    }
    pile.delete(file);
    // Résultat négatif obtenu pendant un cycle : non mémorisé (il pourrait dépendre d'un fichier encore en pile).
    if (resultat || pile.size === 0) lie.set(file, resultat);
    return resultat;
  };
  return all.filter(suite => estLie(suite));
}
// Lot témoin des PR godot-ui (ci/temoin-godot-ui.txt) : suites courtes, toujours les mêmes, sur la sauvegarde, la reprise
// et le lancement du worker du moteur.
const TEMOIN_FILE = path.join(__dirname, 'temoin-godot-ui.txt');
const temoinGodotUi = (text = fs.readFileSync(TEMOIN_FILE, 'utf8')) => text.split(/\r?\n/)
  .map(line => line.replace(/#.*/, '').trim()).filter(Boolean);

function suitesForCoverage(coverage, all, { read = readRepo, modifiees = [] } = {}) {
  if (coverage === 'full') return all;
  if (coverage === 'godot-ui') {
    const temoin = temoinGodotUi();
    if (temoin.length === 0) throw Error('ci/temoin-godot-ui.txt : lot témoin vide');
    // Les suites modifiées par la PR (tests/godot-*.cjs, lanceurs des .gd modifiés) tournent toujours.
    // Suite JS modifiée (non Godot) : toutes les suites de l'outillage de CI, qui lisent la liste et le contenu des suites.
    const outillage = modifiees.some(suite => !FICHIER_GODOT_UI.test(suite)) ? all.filter(suite => /^tests\/ci-[^/]+\.cjs$/.test(suite)) : [];
    const suites = [...suitesLisantGodot(all, read), 'tests/ci-test-coverage.cjs', ...temoin, ...outillage,
      ...modifiees.filter(suite => all.includes(suite))];
    for (const suite of suites) {
      if (!all.includes(suite)) throw Error('Suite ciblée absente : ' + suite);
    }
    return [...new Set(suites)].sort();
  }
  const artwork = ['godot-assets', 'godot-immersive08', 'offline', 'premium-editorial'];
  let suites = ['ci-test-coverage', ...artwork].map(name => 'tests/' + name + '.cjs');
  if (coverage === 'web') {
    suites = [...suites, ...selectTests(['dist/style.css'], all), ...[
      'art-direction-v4', 'finance-v2-playable', 'lnr-career', 'lnr05-evidence',
      'main-menu', 'main-menu-v3', 'matchday-center', 'matchday-lineup', 'matchday-matchplan',
      'premium-editorial-matchday', 'premium-manager-office', 'premium-squad', 'squad-health-center',
      'ui01-integration', 'ui01-interface', 'ui02-live-integration', 'ui02-player-components',
      'ui03-scout-components', 'ui04-academy-components', 'v17-unified-pc.test'
    ].map(name => 'tests/' + name + '.cjs')];
  } else if (coverage !== 'native-art') {
    throw Error('Couverture inconnue pour les shards : ' + coverage);
  }
  for (const suite of suites) {
    if (!all.includes(suite)) throw Error('Suite ciblée absente : ' + suite);
  }
  return [...new Set(suites)].sort();
}

function modifiedSuites(diffs, root = REPO) {
  const files = diffs?.flat().filter(c => c.status !== 'D').map(c => c.file) ?? [];
  const suites = new Set(files.filter(isTestSuite));
  const scripts = new Set(files.filter(file => TEST_GDSCRIPT.test(file)));
  if (scripts.size) {
    // Un lanceur peut jouer plusieurs scripts, et un script servir à plusieurs lanceurs.
    const sources = new Map(fs.readdirSync(path.join(root, 'tests'), { withFileTypes: true })
      .filter(entry => entry.isFile()).map(entry => 'tests/' + entry.name).filter(isTestSuite)
      .map(file => [file, fs.readFileSync(path.join(root, file), 'utf8')]));
    const launchers = require('./shard-tests.cjs').godotTestFiles([...sources.keys()], file => sources.get(file));
    for (const launcher of launchers) {
      for (const [, , reference] of sources.get(launcher).matchAll(/(['"`])([A-Za-z0-9._/-]+\.gd)\1/g)) {
        const script = path.posix.normalize(reference.startsWith('tests/') ? reference : 'tests/' + reference);
        if (scripts.has(script)) { suites.add(launcher); break; }
      }
    }
  }
  return [...suites].sort();
}

if (require.main === module) {
  const { EVENT_NAME, PR_BASE, PR_HEAD, BEFORE, GITHUB_OUTPUT } = process.env;
  const diffs = readDiffs({ event: EVENT_NAME, base: PR_BASE, head: PR_HEAD, before: BEFORE });
  const files = diffs ? diffs.flat().map(change => change.file) : runGit('ls-files', '-z').split('\0');
  for (const file of new Set(files)) {
    if (!/\.(?:js|cjs|mjs)$/.test(file) || !fs.lstatSync(file, { throwIfNoEntry: false })?.isFile()) continue;
    console.log('Syntaxe : ' + JSON.stringify(file));
    execFileSync(process.execPath, ['--check', '--', file], { stdio: 'inherit' });
  }
  const coverage = classify(EVENT_NAME, diffs, { isolee: file => suiteIsolee(file, process.cwd()) });
  // Contenu lu dans le dépôt classé (dossier courant), pas dans celui du script.
  const godot = files.some(file => touchesGodot(file, process.cwd()));
  // Suites modifiées ou ajoutées par le changement : toujours exécutées en mode rapide, quel que soit leur poids.
  const modifiees = modifiedSuites(diffs ?? diffsDeLaFusion({ event: EVENT_NAME, head: PR_HEAD }), process.cwd());
  // Étape 6 du découpage : suites longues du module touché (ci/modules-tests.json), sous plafond de poids. Elles voyagent
  // par la même sortie (CD_RAPIDE_TESTS) : le mode rapide les garde comme une suite modifiée. Journal de la CI : ajoutées et coupées.
  const modules = require('./modules-tests.cjs');
  const { allTestFiles, godotTestFiles } = require('./shard-tests.cjs');
  const touches = event => event === 'pull_request' && diffs ? diffs.flat().filter(c => c.status !== 'D').map(c => c.file) : [];
  const parModules = modules.suitesDesModules(touches(EVENT_NAME), { all: allTestFiles(), godot: godotTestFiles(), dejaLa: modifiees });
  for (const ligne of modules.rapportModules(parModules)) console.log(ligne);
  const rapides = modules.avecModules(modifiees, parModules);
  fs.appendFileSync(GITHUB_OUTPUT, 'coverage=' + coverage + '\ngodot=' + godot + '\ntests_modifies=' + rapides.join(' ') + '\n');
  console.log('Couverture : ' + coverage + ' · fichiers Godot touchés : ' + godot);
}

module.exports = { classify, touchesGodot, readDiffs, diffsDeLaFusion, diffBetween, suitesForCoverage, modifiedSuites, suitesLisantGodot, temoinGodotUi, isGodotUiFile, suiteIsolee };
