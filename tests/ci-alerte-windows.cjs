'use strict';
// Alerte « VERSION WINDOWS ROUGE » (ci/alerte-windows.cjs) sur de faux passages : rien n'est lu ni posté sur GitHub.
const assert = require('node:assert/strict');
const fs = require('node:fs'), path = require('node:path');
const { test } = require('node:test');
const { decider, message, AUTEUR } = require('../ci/alerte-windows.cjs');

const LETTRE = { R: 'failure', V: 'success', A: 'cancelled', S: 'skipped', T: 'timed_out' };
const heure = n => new Date(Date.UTC(2026, 11, 1) + n * 4 * 3600000).toISOString().replace('.000', '');
const passage = (l, n, plus = {}) => ({ id: 1000 + n, run_number: n, event: 'schedule', head_branch: 'main', status: 'completed', conclusion: LETTRE[l],
  created_at: heure(n), head_sha: String(n).padStart(40, 'a'), html_url: 'https://exemple.test/' + n, ...plus });
const JOBS = [{ name: 'Préqualification', conclusion: 'skipped', steps: [] },
  { name: 'Recette Windows EXE (non bloquante)', conclusion: 'failure', steps: [{ name: 'Checkout', conclusion: 'success' }, { name: 'Construire l’EXE', conclusion: 'failure' }] }];

// Joue la suite de passages comme en ligne : après chacun, l'alerte lit tout ce qui précède et ses propres messages.
function derouler(suite, { rate = () => false, double = false } = {}) {
  const runs = [], fil = [], dits = [];
  [...suite].forEach((l, n) => {
    runs.unshift(passage(l, n));
    if (l === 'A' || l === 'S') return; // filtré par le workflow
    for (let k = 0; k < (double ? 2 : 1); k++) {
      const d = decider(runs, depuis => fil.filter(c => c.created_at >= depuis));
      if (!d || rate(n)) continue;
      const body = message(d, () => JOBS);
      fil.push({ user: { login: AUTEUR }, body, created_at: heure(n + .5) });
      dits.push(n + ':' + d.type);
    }
  });
  return { dits, fil };
}

test('deux passages rouges de suite : un seul message, puis un seul au retour au vert', () => {
  assert.deepEqual(derouler('VVR').dits, [], 'un rouge isolé ne dit rien');
  assert.deepEqual(derouler('VRVRV').dits, []);
  assert.deepEqual(derouler('VRRRRRVVV').dits, ['2:rouge', '6:verte']);
  assert.deepEqual(derouler('RR').dits, ['1:rouge']);
  assert.deepEqual(derouler('VRRVRVRRRV').dits, ['2:rouge', '3:verte', '7:rouge', '9:verte'], 'une seconde panne est annoncée');
  assert.deepEqual(derouler('VRTV').dits, ['2:rouge', '3:verte'], 'délai dépassé = échec');
});

test('un passage annulé ou sauté ne compte pas', () => {
  assert.deepEqual(derouler('VRA').dits, []);
  assert.deepEqual(derouler('VRAAR').dits, ['4:rouge'], 'les deux rouges se suivent malgré les annulés');
  assert.deepEqual(derouler('VRRASRAV').dits, ['2:rouge', '7:verte']);
});

test('panne réelle du 19 au 26/12/2026 : prévenu au 2e passage rouge, une fois', () => {
  assert.deepEqual(derouler('VVVV' + 'RRRRRRRRRRRR' + 'A' + 'R' + 'A' + 'RRRRRRR' + 'VVV').dits, ['5:rouge', '26:verte']);
});

test('jamais deux fois le même message, jamais un message perdu', () => {
  assert.deepEqual(derouler('VRRRVV', { double: true }).dits, ['2:rouge', '4:verte'], 'alerte relancée : rien de plus');
  assert.deepEqual(derouler('VRRRV', { rate: n => n === 2 }).dits, ['3:rouge', '4:verte'], 'envoi raté : dit au passage suivant');
  assert.deepEqual(derouler('VRRVV', { rate: n => n === 3 }).dits, ['2:rouge', '4:verte']);
  // Premier rouge relancé après coup et devenu vert : la série commence plus tard, l'alerte déjà postée est retrouvée.
  const runs = [passage('V', 0), passage('V', 1), passage('R', 2), passage('R', 3)], { fil } = derouler('VRR');
  assert.equal(decider(runs, depuis => fil.filter(c => c.created_at >= depuis)), null);
});

test('seuls les passages programmés de main et les messages du robot comptent', () => {
  const autres = [passage('R', 1, { event: 'workflow_dispatch' }), passage('R', 2, { head_branch: 'x' }), passage('R', 3, { event: 'pull_request' }), passage('R', 4, { status: 'in_progress', conclusion: null }), passage('R', 5)];
  assert.equal(decider(autres, () => []), null);
  const faux = [{ user: { login: 'quelqu-un' }, body: '<!-- alerte-windows:rouge -->', created_at: heure(9) }];
  assert.equal(decider([passage('R', 1), passage('R', 2)], () => faux).type, 'rouge', 'une marque recopiée par un autre ne fait pas taire l’alerte');
});

test('le message dit le premier passage rouge et les étapes en échec', () => {
  const [rouge, verte] = derouler('VRRRV').fil.map(c => c.body);
  assert.match(rouge, /^<!-- .* -->\nVERSION WINDOWS ROUGE : 2 passages/);
  assert.match(rouge, /Premier passage rouge : \[passage 1\]\(https:\/\/exemple\.test\/1\)/);
  assert.match(rouge, /Recette Windows EXE \(non bloquante\) : « Construire l’EXE »/);
  assert.doesNotMatch(rouge, /Checkout|Préqualification/);
  assert.match(verte, /VERSION WINDOWS VERTE de nouveau : \[passage 4\]/);
  assert.match(verte, /Rouge depuis : \[passage 1\].*\(3 passages programmés rouges\)/);
});

test('workflow : bon déclencheur, droits minimaux, aucun secret', () => {
  const lire = f => fs.readFileSync(path.join(__dirname, '../.github/workflows', f), 'utf8');
  const yaml = lire('alerte-windows.yml'), nom = /^name: (.*)$/m.exec(lire('windows-release.yml'))[1].trim();
  assert.ok(yaml.includes(`workflows: ["${nom}"]`), 'nom exact du workflow surveillé');
  assert.match(yaml, /workflow_run\.event == 'schedule'/);
  assert.deepEqual(yaml.match(/^ +\w+: write$/gm).map(l => l.trim()), ['issues: write']);
  assert.doesNotMatch(yaml, /secrets\.|write-all|pull_request|run: .*\$\{\{/);
});
