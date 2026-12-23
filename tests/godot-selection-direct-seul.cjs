'use strict';
// Match dirigé en direct par le sélectionneur sans club (22/12/2026) dans le vrai jeu Godot, vrais clics : carrière des
// États-Unis menée au 18/07/2026 côté Node, puis variante « seul » de tests/godot-selection-direct.gd (« Continuer » → feuille,
// proposition du staff, avant-match, « Je dirige », direct, après-match, compte rendu en Réception).
// CD_SELECTION_DIRECT_CAPTURES=<dossier> : rendu réel et captures 1280×720 et 2560×1440.
if (!process.execArgv.some(a => a.startsWith('--max-old-space-size'))) {
  const r = require('node:child_process').spawnSync(process.execPath, ['--max-old-space-size=3000', ...process.execArgv, __filename, ...process.argv.slice(2)], { stdio: 'inherit' });
  process.exit(r.status ?? 1);
}
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');
const F = require('./helpers/feuille-selection-commun.cjs');
const M = require('./helpers/carriere-monde.cjs');

const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const captures = process.env.CD_SELECTION_DIRECT_CAPTURES || '';

test('Sélectionneur sans club : son match en direct, de la feuille au compte rendu', { skip: !godot && 'SDK Godot requis', timeout: 1800000 }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-direct-seul-godot-'));
  try {
    const jeu = M.ouvrir({ dataDir: profil, testVm: true, directSelectionSeul: true });
    try {
      const model = jeu.regler(jeu.call('new_career', { mode: 'world-champ', nationalRole: 'nation', nation: 'USA', feuille: 'manuel' }));
      F.jusqua(jeu, model, m => !!m.international.currentManagedFixture, 'premier match');
      jeu.call('save');
    } finally { jeu.bridge.close(); }
    if (captures) fs.mkdirSync(captures, { recursive: true });
    const affichage = captures ? [...(process.platform === 'win32' ? [] : ['--display-driver', 'x11']), '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--headless'];
    const r = spawnSync(godot, [...affichage, '--max-fps', '120', '--audio-driver', 'Dummy', '--path', path.resolve(__dirname, '../native/godot'),
      '--script', path.join(__dirname, 'godot-selection-direct.gd')], {
      windowsHide: true, encoding: 'utf8', timeout: 1100000, maxBuffer: 64 * 1024 * 1024,
      env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_NODE_EXECUTABLE: process.env.CD_NODE_EXECUTABLE || process.execPath,
        CD_GODOT_DATA_DIR: profil, CD_SELECTION_DIRECT_VARIANTE: 'seul', CD_MATCH_TEMPS_FORTS_VITESSE: '4',
        CD_HARNAIS_FEUILLE_HISTORIQUE: '0', CD_HARNAIS_COURRIER_LU: '1' },
    });
    const journal = (r.stdout || '') + (r.stderr || '');
    console.log(journal.split('\n').filter(l => /contrôles|FAIL|ERROR|DIAG|Parcours/.test(l)).join('\n'));
    if (r.error) throw r.error;
    assert.equal(r.status, 0, journal.slice(-6000));
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/);
    assert.match(journal, /SELECTION EN DIRECT \(seul\) : \d+ contrôles ; 0 échec/);
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
