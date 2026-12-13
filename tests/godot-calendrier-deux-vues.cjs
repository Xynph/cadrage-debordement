'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');

// Captures (lancement fenêtré, sur un bureau caché) : CD_CALENDRIER_VUES_SORTIE=<dossier>.
const captures = process.env.CD_CALENDRIER_VUES_SORTIE || '';

test('Calendrier : deux vues (liste, mois), jour cliqué, boutons de ligne, 1280, 1920 et 2560 (carrière Monde)', { skip: !process.env.CD_GODOT_EXECUTABLE && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent' }, () => {
  const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-cal-test-'));
  try {
    const result = spawnSync(process.env.CD_GODOT_EXECUTABLE, [
      ...(captures ? ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--headless']), '--audio-driver', 'Dummy', '--max-fps', '120', '--path', path.resolve(__dirname, '../native/godot'),
      '--script', path.resolve(__dirname, 'godot-calendrier-deux-vues.gd'),
    ], {
      env: { ...process.env, CD_NODE_EXECUTABLE: process.env.CD_NODE_EXECUTABLE || process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_DATA_DIR: profile },
      encoding: 'utf8', windowsHide: true, timeout: 150000,
    });
    const output = (result.stdout || '') + (result.stderr || '');
    console.log(output.trim().split('\n').filter(l => /CALENDRIER DEUX VUES|FAIL|ERROR|Parse|at: /.test(l)).join('\n'));
    if (result.error) throw result.error;
    assert.equal(result.status, 0, output.slice(-6000));
    assert.match(output, /CALENDRIER DEUX VUES : \d+ contrôles ; 0 échec/);
    assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error|ERROR:/);
  } finally {
    fs.rmSync(profile, { recursive: true, force: true, maxRetries: 5, retryDelay: 200 });
  }
});
