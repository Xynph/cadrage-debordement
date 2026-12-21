'use strict';
// Garde Godot sur les fusions de main (accord de Léo via le directeur, 01/12/2026) : liste ci/godot-garde.txt,
// répartition sur trois jobs, mode rapide des PR, alerte « GODOT ROUGE » (ci/main-rouge.sh en mode push).
// Accord de Léo via le directeur, 02/12/2026 : la garde a son propre workflow (godot-garde.yml), sans attendre le JS ;
// ses étapes d'installation doivent rester identiques à celles du job godot de tests.yml, et l'alerte suit ce workflow.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const shard = require('../ci/shard-tests.cjs');
const { GODOT_GARDE_COUNT, GODOT_SHARD_COUNT } = require('../ci/ci-jobs.cjs');
const { touchesGodot } = require('../ci/test-coverage.cjs');

const root = path.resolve(__dirname, '..');
const listFile = path.join(root, 'ci', 'godot-garde.txt');
// Fins de ligne normalisées : sous Windows (autocrlf) la liste est en CRLF et les insertions en « \n » ne prenaient pas
// (faux rouge local ; la CI Linux est en LF).
const text = fs.readFileSync(listFile, 'utf8').replace(/\r\n/g, '\n');
const lexical = (a, b) => a < b ? -1 : a > b ? 1 : 0;

// 1. Liste réelle : 11 suites minimales, 18 avec l'élargie, toutes valides (existent, pilotent le SDK, hors héritage).
assert.equal(GODOT_GARDE_COUNT, 3);
const sections = shard.parseGarde(text);
assert.equal(sections.minimale.length, 11, 'liste minimale : 11 suites');
assert.equal(sections.elargie.length, 7, 'liste élargie : 7 suites en plus');
const minimale = shard.gardeSuites('minimale');
const elargie = shard.gardeSuites('elargie');
assert.equal(minimale.length, 11);
assert.equal(elargie.length, 18);
assert.equal(new Set(elargie).size, 18, 'aucun doublon');
for (const f of minimale) assert.ok(elargie.includes(f), 'minimale incluse dans élargie : ' + f);
const sdk = new Set(shard.godotTestFiles());
const legacy = new Set(shard.legacyTestFiles());
for (const f of elargie) {
  assert.ok(fs.existsSync(path.join(root, f)), 'existe : ' + f);
  assert.ok(sdk.has(f), 'pilote le SDK : ' + f);
  assert.ok(!legacy.has(f), 'hors CD_MODES_HERITES : ' + f);
  assert.doesNotMatch(fs.readFileSync(path.join(root, f), 'utf8'), /CD_MODES_HERITES/, f);
  assert.ok(Object.hasOwn(shard.GODOT_WEIGHTS_SECONDS, f), 'poids mesuré (ci/suite-weights.json, godot) : ' + f);
}
// Charge par job dans le budget de la conception (≈ 600 s de poids par job au plus).
const loads = shard.planLoads(Array.from({ length: GODOT_GARDE_COUNT }, (_, i) => shard.suitesForShard(i + 1, 'godot-garde')), shard.GODOT_WEIGHTS_SECONDS, shard.GODOT_DEFAULT_WEIGHT);
for (const load of loads) assert.ok(load <= 600, 'job de garde trop chargé : ' + loads.join('/'));
assert.ok(touchesGodot('ci/godot-garde.txt'), 'modifier la liste rend les jobs Godot obligatoires pour la PR');

// 2. Erreurs claires : jamais une liste vide, tronquée ou silencieuse.
const faux = (extra, section = 'elargie') => text.replace('[' + section + ']\n', '[' + section + ']\n' + extra + '\n');
assert.throws(() => shard.gardeSuites('elargie', undefined, faux('tests/godot-suite-inexistante.cjs')), /absente de tests\/.*godot-suite-inexistante/);
assert.throws(() => shard.gardeSuites('minimale', undefined, faux('tests/godot-suite-inexistante.cjs', 'minimale')), /absente de tests\//);
assert.throws(() => shard.gardeSuites('elargie', undefined, faux('tests/godot-match-journal.cjs')), /CD_MODES_HERITES.*godot-match-journal/);
assert.ok(legacy.has('tests/godot-match-journal.cjs'), 'suite héritée de référence');
const nonSdk = shard.testFilesOnDisk().find(f => /^tests\/godot-/.test(f) && !legacy.has(f) && !sdk.has(f));
assert.ok(nonSdk, 'suite godot-* sans SDK de référence');
assert.throws(() => shard.gardeSuites('elargie', undefined, faux(nonSdk)), /ne pilote pas le SDK/);
assert.throws(() => shard.gardeSuites('elargie', undefined, faux(elargie[0])), /dupliquée/);
assert.throws(() => shard.gardeSuites('elargie', undefined, '# rien\n'), /\[minimale\] vide/);
assert.throws(() => shard.gardeSuites('elargie', undefined, '[minimale]\n[elargie]\n'), /\[minimale\] vide/);
assert.throws(() => shard.gardeSuites('elargie', undefined, 'tests/godot-bureau-da.cjs\n[minimale]\n'), /avant toute section/);
assert.throws(() => shard.gardeSuites('elargie', undefined, faux('../x.cjs')), /chemin de suite invalide/);
assert.throws(() => shard.gardeSuites('autre'), /Niveau de garde inconnu/);
// Suite renommée dans tests/ : l'erreur remonte par la ligne de commande du job (jamais vert).
const files = shard.allTestFiles().filter(f => f !== 'tests/godot-bureau-da.cjs');
assert.throws(() => shard.suitesForShard(1, 'godot-garde', 3, files), /absente de tests\/.*godot-bureau-da/);

// 3. Couverture godot-garde : trois jobs, toute la liste élargie, sans perte ni doublon, aucun job vide.
const plan = [1, 2, 3].map(i => shard.suitesForShard(i, 'godot-garde'));
for (const g of plan) assert.ok(g.length > 0, 'job de garde vide');
assert.deepEqual(plan.flat().sort(lexical), elargie);
assert.equal(new Set(plan.flat()).size, 18);
assert.throws(() => shard.suitesForShard(4, 'godot-garde'), /hors de 1\.\.3/);
const cli = (env, ...args) => spawnSync(process.execPath, [path.join(root, 'ci', 'shard-tests.cjs'), ...args], { encoding: 'utf8', env: { ...process.env, ...env } });
const listed = [];
for (let i = 1; i <= 3; i++) {
  const run = cli({ CD_RAPIDE: '0' }, String(i), 'godot-garde', '3');
  assert.equal(run.status, 0, run.stderr);
  listed.push(...run.stdout.trim().split('\n'));
}
assert.deepEqual(listed.sort(lexical), elargie, 'ligne de commande : liste élargie complète');
// Le mode rapide n'ampute jamais la garde d'un push (CD_RAPIDE posé par erreur).
const rapideListed = [];
for (let i = 1; i <= 3; i++) rapideListed.push(...cli({ CD_RAPIDE: '1' }, String(i), 'godot-garde', '3').stdout.trim().split('\n'));
assert.deepEqual(rapideListed.sort(lexical), elargie);
assert.equal(cli({}, '4', 'godot-garde', '3').status, 1);
// Les autres couvertures Godot ne changent pas : sept jobs, toutes les suites SDK hors mode rapide.
const tout = Array.from({ length: GODOT_SHARD_COUNT }, (_, i) => shard.suitesForShard(i + 1, 'godot')).flat();
assert.deepEqual(tout.sort(lexical), shard.godotTestFiles());

// 4. PR prête touchant Godot (mode rapide) : la liste minimale s'ajoute, répartie sur les sept jobs existants.
const before = { rapide: process.env.CD_RAPIDE, tests: process.env.CD_RAPIDE_TESTS };
try {
  process.env.CD_RAPIDE = '1';
  process.env.CD_RAPIDE_TESTS = '';
  const rapide = Array.from({ length: GODOT_SHARD_COUNT }, (_, i) => shard.suitesForShard(i + 1, 'godot')).flat();
  for (const f of minimale) assert.ok(rapide.includes(f), 'mode rapide ⊇ liste minimale : ' + f);
  assert.equal(new Set(rapide).size, rapide.length, 'aucun doublon en mode rapide');
  const courtes = shard.godotTestFiles().filter(f => (shard.GODOT_WEIGHTS_SECONDS[f] ?? shard.GODOT_DEFAULT_WEIGHT) <= 20);
  for (const f of courtes) assert.ok(rapide.includes(f), 'suite courte conservée : ' + f);
  // Les suites de l'élargie seule (non minimales et longues) restent hors du mode rapide.
  const horsRapide = elargie.filter(f => !minimale.includes(f) && !courtes.includes(f));
  assert.ok(horsRapide.length > 0);
  for (const f of horsRapide) assert.ok(!rapide.includes(f), 'élargie seule absente du mode rapide : ' + f);
  // Une suite modifiée par la PR reste ajoutée.
  process.env.CD_RAPIDE_TESTS = 'tests/godot-finitions.cjs';
  assert.ok(Array.from({ length: GODOT_SHARD_COUNT }, (_, i) => shard.suitesForShard(i + 1, 'godot')).flat().includes('tests/godot-finitions.cjs'));
  // Liste de garde invalide : le job de PR échoue aussi (jamais de liste tronquée).
  assert.throws(() => shard.suitesForShard(1, 'godot', 7, files), /absente de tests\//);
} finally {
  for (const [key, value] of [['CD_RAPIDE', before.rapide], ['CD_RAPIDE_TESTS', before.tests]]) {
    if (value === undefined) delete process.env[key]; else process.env[key] = value;
  }
}

// 5. Alerte « GODOT ROUGE » (ci/main-rouge.sh, EVENT=push) avec un faux « gh » : relance unique, puis alerte, jamais de retour arrière.
const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-garde-'));
try {
  const log = path.join(dir, 'gh.log');
  fs.writeFileSync(path.join(dir, 'gh'), [
    '#!/usr/bin/env bash',
    'echo "$*" >> "$FAKE_LOG"',
    'case "$*" in',
    '  api*actions/runs/*/jobs*) printf "%s" "$FAKE_FAILED" ;;',
    '  api*issues/591/comments?since*) printf "%s" "${FAKE_COMMENTS:-}" ;;',
    '  api*/commits/*) echo "feat(jeu): une fusion (#1500)" ;;',
    'esac',
    'exit 0', ''].join('\n'), { mode: 0o755 });
  const run = (failed, attempt, event = 'push', comments = '') => {
    fs.writeFileSync(log, '');
    const result = spawnSync(process.env.CD_BASH_EXECUTABLE || 'bash', [path.join(root, 'ci', 'main-rouge.sh')], {
      encoding: 'utf8',
      env: { ...process.env, PATH: dir + path.delimiter + process.env.PATH, FAKE_LOG: log.replaceAll('\\', '/'), FAKE_FAILED: failed, FAKE_COMMENTS: comments,
        GITHUB_REPOSITORY: 'owner/repo', RUN_ID: '42', ATTEMPT: String(attempt), SHA: 'a'.repeat(40), EVENT: event }
    });
    assert.ifError(result.error);
    assert.equal(result.status, 0, result.stderr);
    return fs.readFileSync(log, 'utf8');
  };
  // 1re tentative, jobs Godot rouges : une relance des jobs en échec, aucun commentaire.
  let calls = run('Godot 2/3\n', 1);
  assert.match(calls, /run rerun 42 --repo owner\/repo --failed/);
  assert.doesNotMatch(calls, /issues\/591\/comments/);
  // Après la relance, toujours rouge : « GODOT ROUGE » sur #591, aucun retour arrière (ni PR, ni fusion, ni git).
  calls = run('Godot 2/3\nGodot 3/3\n', 2);
  assert.doesNotMatch(calls, /run rerun/);
  assert.match(calls, /api repos\/owner\/repo\/issues\/591\/comments -f body=GODOT ROUGE : Godot 2\/3, Godot 3\/3, run https:\/\/github\.com\/owner\/repo\/actions\/runs\/42/);
  assert.doesNotMatch(calls, /pulls|pr merge|revert/);
  // Pas de doublon : un « GODOT ROUGE » déjà posté depuis moins de 3 h sur #591 évite un nouveau commentaire (rafale de fusions).
  calls = run('Godot 2/3\n', 2, 'push', 'GODOT ROUGE : Godot 1/3, run https://example.test/1\n');
  assert.match(calls, /issues\/591\/comments\?since=/);
  assert.doesNotMatch(calls, /issues\/591\/comments -f body|run rerun/);
  // Un commentaire sans rapport (autre sujet) ne bloque pas l'alerte.
  assert.match(run('Godot 2/3\n', 2, 'push', 'PRÊT : une autre PR\n'), /issues\/591\/comments -f body=GODOT ROUGE/);
  // Un job Godot annulé ou coupé (délai) compte comme un échec pour l'alerte (le filtre jq de gh le sélectionne).
  assert.match(fs.readFileSync(path.join(root, 'ci', 'main-rouge.sh'), 'utf8'), /\.conclusion=="failure" or \.conclusion=="cancelled" or \.conclusion=="timed_out"/);
  // Un job qui n'est pas de la garde (JS, verdict CI) avec Godot : aucune relance ni alerte ici.
  for (const attempt of [1, 2]) {
    calls = run('Suites 3/10\nGodot 2/3\nValidation CI\n', attempt);
    assert.doesNotMatch(calls, /run rerun|issues\/591|pulls/);
  }
  // Autre job seul rouge, ou aucun échec : rien.
  assert.doesNotMatch(run('Validation CI\n', 2), /run rerun|issues\/591/);
  assert.doesNotMatch(run('', 2), /run rerun|issues\/591/);
  // Le chemin de nuit (schedule) ne change pas : première tentative rouge, relance unique des jobs en échec.
  calls = run('Suites 3/10\n', 1, 'schedule');
  assert.match(calls, /run rerun 42 --repo owner\/repo --failed/);
  assert.doesNotMatch(calls, /issues\/591|pulls/);
} finally {
  fs.rmSync(dir, { recursive: true, force: true });
}
// Le workflow d'alerte suit « Tests JavaScript » (batterie de nuit) et « Garde Godot » (push), et transmet l'événement au script ;
// le retour arrière reste réservé au schedule. Accord de Léo via le directeur, 02/12/2026.
const lire = nom => fs.readFileSync(path.join(root, '.github', 'workflows', nom), 'utf8').replace(/\r\n/g, '\n');
const alerte = lire('main-rouge.yml');
const tests = lire('tests.yml');
const garde = lire('godot-garde.yml');
const nomDe = yaml => yaml.match(/^name: (.+)$/m)[1];
assert.equal(nomDe(tests), 'Tests JavaScript');
assert.equal(nomDe(garde), 'Garde Godot');
assert.ok(alerte.includes('  workflow_run:\n    workflows: ["' + nomDe(tests) + '", "' + nomDe(garde) + '"]\n    types: [completed]\n    branches: [main]\n'));
assert.match(alerte, /EVENT: \$\{\{ github\.event\.workflow_run\.event \}\}/);
// Condition exacte du job : seule la batterie de nuit rouge et le push rouge de la garde passent (un push de
// « Tests JavaScript » ne déclenche plus rien).
const run_ = champ => 'github.event.workflow_run.' + champ;
// La batterie de nuit ne déclenche que sur « failure ». La garde n'a pas de « Validation CI » : un job coupé au délai ou
// un runner perdu laisse le run « cancelled », il doit donc déclencher aussi (un run en attente annulé a 0 job : le
// script ne fait rien).
assert.ok(alerte.includes('\n    if: ${{ (' + run_('name') + " == '" + nomDe(tests) + "' && " + run_('event') + " == 'schedule' && " + run_('conclusion') +
  " == 'failure') || (" + run_('name') + " == '" + nomDe(garde) + "' && " + run_('event') + " == 'push' && contains(fromJSON('[\"failure\",\"cancelled\",\"timed_out\"]'), " +
  run_('conclusion') + ")) }}\n"), 'condition de main-rouge');
// Relance : « --failed » peut refuser un job annulé ; le run entier est alors relancé (sinon ni relance ni alerte).
assert.ok(lire('main-rouge.yml') && fs.readFileSync(path.join(root, 'ci', 'main-rouge.sh'), 'utf8').includes('gh run rerun "$RUN_ID" --repo "$REPO" --failed || gh run rerun "$RUN_ID" --repo "$REPO" || log "relance impossible"'), 'relance de repli');
// Groupe : un run vert ou annulé, ou d'un autre workflow, n'évince jamais une alerte en attente.
assert.match(alerte, /group: main-rouge-\$\{\{ github\.event\.workflow_run\.workflow_id \}\}-\$\{\{ github\.event\.workflow_run\.event \}\}-\$\{\{ github\.event\.workflow_run\.conclusion \}\}\n  cancel-in-progress: false\n/);
const script = fs.readFileSync(path.join(root, 'ci', 'main-rouge.sh'), 'utf8').replace(/\r\n/g, '\n');
const bloc = script.split('if [[ "${EVENT:-schedule}" == "push" ]]; then')[1].split('\nfi\n')[0];
assert.doesNotMatch(bloc, /revert|pulls|pr merge/, 'aucun retour arrière automatique sur push');

// 6. Pas de dérive : godot-garde.yml recopie le job « godot » de tests.yml. Réglages du job, « env » (version, SHA-256),
// toutes les étapes d'installation, de cache, de staging et d'import, et le cadre du lancement doivent être identiques.
const jobGodot = yaml => yaml.split('\n  godot:\n')[1].split(/\n  (?=[A-Za-z0-9_-]+:\n)/)[0].trimEnd();
const source = jobGodot(tests);
const copie = jobGodot(garde);
const LANCEMENT = '\n      - name: Suites Godot';
const installation = job => {
  const debut = job.indexOf('\n    env:\n');
  const fin = job.indexOf(LANCEMENT);
  assert.ok(debut >= 0 && fin > debut, 'bloc d\'installation introuvable');
  return job.slice(debut, fin);
};
assert.equal(installation(copie), installation(source), 'étapes d\'installation de godot-garde.yml différentes de tests.yml');
for (const repere of ['sha256sum -c -', 'key: godot-4.7.2-', 'key: godot-import-4.7.2-', '--stage-only', '--headless --editor --import', 'ci/godot-env.cjs --check']) {
  assert.ok(installation(copie).includes(repere), 'installation incomplète : ' + repere);
}
for (const reglage of [/^    runs-on: .*$/m, /^    timeout-minutes: .*$/m, /^      fail-fast: .*$/m]) {
  assert.equal(copie.match(reglage)[0], source.match(reglage)[0], 'réglage de job différent : ' + reglage);
}
const lancement = job => job.slice(job.indexOf(LANCEMENT));
const cadre = job => ({
  entete: lancement(job).split('\n        env:\n')[0], // nom, shell, délai de 75 min
  rendu: lancement(job).match(/^          (?:LIBGL_ALWAYS_SOFTWARE|GALLIUM_DRIVER): .*$/gm),
  ecran: lancement(job).match(/xvfb-run [^\n]*/)[0],
  etapes: job.match(/^      - .*$/gm)
});
assert.deepEqual(cadre(copie), cadre(source), 'lancement des suites ou liste d\'étapes différents de tests.yml');

console.log('ci-godot-garde : liste (11 + 7 suites), 3 jobs, mode rapide des PR, alerte GODOT ROUGE et étapes identiques à tests.yml vérifiés');
