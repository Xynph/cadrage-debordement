'use strict';
// Amicaux du club à l'écran : calendrier, affiche du Bureau et fenêtre TRAITEMENT (tests/godot-amicaux-calendrier.gd).
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');

test('Amicaux au calendrier, au Bureau et dans Traitement (carrière Monde)', { skip: !process.env.CD_GODOT_EXECUTABLE && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent', timeout: 600000 }, () => {
  const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-amic23-godot-'));
  // CD_AMICAUX_GRAPHICS=1 + CD_AMICAUX_CAPTURES=<dossier> : rendu graphique et captures du résultat (bureau caché).
  const graphique = process.env.CD_AMICAUX_GRAPHICS === '1';
  try {
    const result = spawnSync(process.env.CD_GODOT_EXECUTABLE, [
      ...(graphique ? [] : ['--headless']), '--audio-driver', 'Dummy', '--max-fps', '120', '--path', path.resolve(__dirname, '../native/godot'),
      '--script', path.resolve(__dirname, 'godot-amicaux-calendrier.gd'),
    ], {
      env: { ...process.env, CD_GODOT_SEED: process.env.CD_GODOT_SEED || '777', CD_NODE_EXECUTABLE: process.env.CD_NODE_EXECUTABLE || process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_DATA_DIR: profile },
      encoding: 'utf8', windowsHide: true, timeout: 480000,
    });
    const output = (result.stdout || '') + (result.stderr || '');
    console.log(output.trim().split('\n').filter(l => /contrôles|FAIL|ERROR/.test(l)).join('\n'));
    if (result.error) throw result.error;
    assert.equal(result.status, 0, output.slice(-6000));
    assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error|ERROR:/);
    assert.match(output, /AMICAUX À L'ÉCRAN : \d+ contrôles ; 0 échec/);
  } finally { fs.rmSync(profile, { recursive: true, force: true }); }
});
