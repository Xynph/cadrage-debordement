'use strict';
// Push de main déjà testé par la PR fusionnée (ci/push-deja-teste.cjs, décision de Léo du 21/12/2026) : saut des lots JS
// seulement si les trois preuves concordent (base du run == parent du commit poussé, tête du run == tête finale de la PR,
// fusion de test == arbre poussé) ; refus sur chaque écart et sur toute erreur. Vrai dépôt Git, faux gh.
const { test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { execFileSync } = require('node:child_process');
const { decider, lireNote, lireJournal, NOTE } = require('../ci/push-deja-teste.cjs');

const cwd = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-ci-push-'));
process.on('exit', () => fs.rmSync(cwd, { recursive: true, force: true }));
const git = (...args) => execFileSync('git', ['-c', 'user.name=CI', '-c', 'user.email=ci@example.test', '-c', 'commit.gpgsign=false',
  '-c', 'core.autocrlf=false', ...args], { cwd, encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'] });
const write = (file, content) => { fs.mkdirSync(path.dirname(path.join(cwd, file)), { recursive: true }); fs.writeFileSync(path.join(cwd, file), content); };
const commit = title => { git('add', '--all'); git('commit', '-q', '-m', title); return git('rev-parse', 'HEAD').trim(); };

// main : B ; PR #7 : H (depuis B) ; main avance ensuite en B2 (autre fichier).
git('init', '-q', '-b', 'main');
write('jeu.txt', 'un\n'); write('autre.txt', 'a\n');
const B = commit('base');
git('switch', '-q', '-c', 'pr');
write('jeu.txt', 'un\ndeux\n');
const H = commit('pr');
git('switch', '-q', 'main');
write('autre.txt', 'b\n');
const B2 = commit('main avance');
git('update-ref', 'refs/pull/7/head', H);
git('remote', 'add', 'origin', cwd);
const squash = (parent, tree) => git('commit-tree', tree, '-p', parent, '-m', 'squash (#7)').trim();
const arbre = (base, tete) => git('merge-tree', '--write-tree', base, tete).trim().split('\n')[0];
const S = squash(B, arbre(B, H));                       // fusion sur la base testée : même arbre
const S2 = squash(B2, arbre(B2, H));                    // fusion après que main a bougé
const S3 = squash(B, git('rev-parse', B + '^{tree}').trim()); // arbre différent de la fusion de test
const M = git('commit-tree', arbre(B, H), '-p', B, '-p', H, '-m', 'fusion à deux parents').trim();

const note = (o = {}) => `base=${o.base ?? B} tete=${o.tete ?? H} arbre=${o.arbre ?? arbre(B, H)} couverture=${o.couverture ?? 'full'}`;
const journal = (o = {}) => `2026-12-21T13:33:38Z HEAD is now at 9ac83d46a Merge ${o.tete ?? H} into ${o.base ?? B}\n` +
  `2026-12-21T13:33:41Z Couverture : ${o.couverture ?? 'full'} · fichiers Godot touchés : false\n`;
// Faux gh : réponses de l'API pour le commit `sha` ; `o` modifie un élément.
function fauxGh(sha, o = {}) {
  const api = {
    [`repos/o/r/commits/${sha}/pulls`]: o.pulls ?? [{ number: 7, merged_at: '2026-12-21T14:00:00Z', merge_commit_sha: sha, head: { sha: H } }],
    [`repos/o/r/actions/workflows/tests.yml/runs?event=pull_request&head_sha=${H}&per_page=50`]: { workflow_runs: o.runs ??
      [{ id: 100, event: 'pull_request', head_sha: H, status: 'completed', conclusion: 'success' }] },
    'repos/o/r/actions/runs/100/jobs?per_page=100': { jobs: o.jobs ?? [{ id: 1, name: 'classification', conclusion: 'success' },
      { id: 2, name: 'Suites 1/19', conclusion: 'success' }, { id: 3, name: 'Validation CI', conclusion: 'success' }] },
    'repos/o/r/actions/runs/101/jobs?per_page=100': { jobs: [{ id: 11, name: 'classification', conclusion: 'success' },
      { id: 13, name: 'Validation CI', conclusion: 'success' }] },
    'repos/o/r/check-runs/1/annotations': o.annotations ?? [{ title: NOTE, message: note(o.note) }],
    'repos/o/r/check-runs/11/annotations': [{ title: NOTE, message: note({ base: B2 }) }],
    'repos/o/r/actions/jobs/1/logs': o.journal ?? journal()
  };
  return (chemin, { texte = false } = {}) => {
    if (o.erreur && chemin.includes(o.erreur)) throw Error('HTTP 502');
    if (!(chemin in api)) throw Error('HTTP 404 ' + chemin);
    const valeur = api[chemin];
    assert.equal(typeof valeur === 'string', texte, chemin);
    return valeur;
  };
}
const decide = (sha, o = {}, before) => decider({ repo: 'o/r', sha, before: before ?? git('rev-parse', sha + '^').trim(), gh: fauxGh(sha, o), git: o.git ?? git });

test('saut seulement quand base, tête et arbre concordent', () => {
  const d = decide(S);
  assert.equal(d.sauter, true, d.raison);
  assert.equal(d.runPr, 100);
  assert.equal(d.pr, 7);
  // Run antérieur à l'annotation : base et tête lues dans le journal d'actions/checkout.
  assert.equal(decide(S, { annotations: [] }).sauter, true);
  // Autres annotations sans rapport : ignorées.
  assert.equal(decide(S, { annotations: [{ title: 'Autre', message: 'x' }, { title: NOTE, message: note() }] }).sauter, true);
});

test('refus sur chaque écart', () => {
  const refus = (attendu, ...args) => {
    const d = decide(...args);
    assert.equal(d.sauter, false, JSON.stringify(args[1] || {}));
    assert.match(d.raison, attendu);
  };
  // Commit poussé : plusieurs commits poussés, fusion à deux parents, PR introuvable ou autre commit de fusion.
  refus(/plusieurs commits/, S, {}, B2);
  refus(/exactement un parent/, M);
  refus(/aucune PR/, S, { pulls: [] });
  refus(/aucune PR/, S, { pulls: [{ number: 7, merged_at: null, merge_commit_sha: S, head: { sha: H } }] });
  refus(/aucune PR/, S, { pulls: [{ number: 7, merged_at: '2026-12-21T14:00:00Z', merge_commit_sha: S2, head: { sha: H } }] });
  // Run de PR : absent, rouge, annulé, en cours, « Validation CI » non vert ou absent.
  refus(/aucun run/, S, { runs: [] });
  refus(/aucun run/, S, { runs: [{ id: 100, event: 'pull_request', head_sha: H, status: 'completed', conclusion: 'failure' }] });
  refus(/aucun run/, S, { runs: [{ id: 100, event: 'pull_request', head_sha: H, status: 'completed', conclusion: 'cancelled' }] });
  refus(/aucun run/, S, { runs: [{ id: 100, event: 'pull_request', head_sha: H, status: 'in_progress', conclusion: null }] });
  refus(/aucun run/, S, { runs: [{ id: 100, event: 'push', head_sha: H, status: 'completed', conclusion: 'success' }] });
  refus(/Validation CI/, S, { jobs: [{ id: 1, name: 'classification', conclusion: 'success' }, { id: 3, name: 'Validation CI', conclusion: 'failure' }] });
  refus(/Validation CI/, S, { jobs: [{ id: 1, name: 'classification', conclusion: 'success' }] });
  // Dernier run vert : c'est lui qui compte (ici sa base n'est plus le parent), pas un plus ancien qui concorderait.
  refus(/main a bougé/, S, { runs: [{ id: 100, event: 'pull_request', head_sha: H, status: 'completed', conclusion: 'success' },
    { id: 101, event: 'pull_request', head_sha: H, status: 'completed', conclusion: 'success' }] });
  // Preuve 1 : base différente (main a bougé entre le run et la fusion).
  refus(/main a bougé/, S2);
  refus(/main a bougé/, S, { note: { base: B2 } });
  refus(/main a bougé/, S, { annotations: [], journal: journal({ base: B2 }) });
  // Preuve 2 : le run n'a pas testé la tête finale.
  refus(/tête finale/, S, { note: { tete: B2 } });
  // Couverture réduite (documentation, godot-ui…) : le push garde ses suites.
  refus(/couverture godot-ui/, S, { note: { couverture: 'godot-ui' } });
  refus(/couverture documentation/, S, { annotations: [], journal: journal({ couverture: 'documentation' }) });
  // Preuve 3 : arbre noté ou fusion de test différents de l'arbre poussé.
  refus(/arbre noté/, S, { note: { arbre: git('rev-parse', B + '^{tree}').trim() } });
  refus(/fusion de test différent/, S3, { note: { arbre: git('rev-parse', S3 + '^{tree}').trim() } });
  refus(/fusion de test différent/, S3, { annotations: [], journal: journal() });
  // Base testée illisible ou annotations contradictoires.
  refus(/introuvable/, S, { annotations: [], journal: 'rien\n' });
  refus(/illisible/, S, { annotations: [{ title: NOTE, message: 'base=xyz' }] });
  refus(/illisible/, S, { annotations: [{ title: NOTE, message: note() }, { title: NOTE, message: note() }] });
});

test('toute erreur d’API ou de git : run push normal', () => {
  for (const erreur of ['/pulls', '/runs?', '/jobs?', '/annotations', '/logs']) {
    const d = decide(S, { erreur, annotations: erreur === '/logs' ? [] : undefined });
    assert.equal(d.sauter, false, erreur);
    assert.match(d.raison, /erreur/, erreur);
  }
  const gitEnPanne = (...args) => { if (args[0] === 'fetch') throw Error('fatal: couldn’t find remote ref'); return git(...args); };
  assert.equal(decide(S, { git: gitEnPanne }).sauter, false);
  const fetchAutreTete = (...args) => args[0] === 'rev-parse' && args[1] === 'FETCH_HEAD' ? B2 + '\n' : git(...args);
  assert.equal(decide(S, { git: fetchAutreTete }).sauter, false);
  assert.equal(decider({ repo: 'o/r', sha: 'pas-un-sha', before: B, gh: fauxGh(S), git }).sauter, false);
  assert.equal(decider({ repo: 'o/r', sha: S, before: '', gh: fauxGh(S), git }).sauter, false);
});

test('lecture de l’annotation et du journal', () => {
  assert.deepEqual(lireNote(note()), { base: B, tete: H, arbre: arbre(B, H), couverture: 'full' });
  assert.equal(lireNote('base=' + B), null);
  assert.equal(lireNote(''), null);
  assert.deepEqual(lireJournal(journal()), { base: B, tete: H, arbre: null, couverture: 'full' });
  assert.equal(lireJournal('HEAD is now at abc Merge pull request #7\nCouverture : full · x'), null);
  // L'annotation posée par tests.yml a bien ce format.
  const yaml = fs.readFileSync(path.join(__dirname, '../.github/workflows/tests.yml'), 'utf8').replace(/\r\n/g, '\n');
  assert.ok(yaml.includes('echo "::notice title=' + NOTE + '::base=${parents[1]} tete=${parents[2]} arbre=$(git rev-parse \'HEAD^{tree}\') couverture=$COVERAGE"'));
  assert.match(yaml, /- id: pousse\n        name: [^\n]*\n        if: \$\{\{ github\.event_name == 'push' && github\.ref == 'refs\/heads\/main' \}\}\n[\s\S]*?run: node ci\/push-deja-teste\.cjs\n/);
  assert.match(yaml, /needs\.classification\.outputs\.push_deja_teste != 'true'/);
});
