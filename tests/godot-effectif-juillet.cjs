'use strict';
// Arrêt « Effectif au 1er juillet » (maquette A') dans le vrai jeu (tests/godot-effectif-juillet.gd).
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');

test('Arrêt « Effectif au 1er juillet » : fenêtre Traitement en cercles, repères, clavier, Planificateur (carrière Monde)', { skip: !process.env.CD_GODOT_EXECUTABLE && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent', timeout: 600000 }, () => {
  const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-effectif-juillet-'));
  // CD_EFFECTIF_GRAPHICS=1 + CD_EFFECTIF_CAPTURES=<dossier> : rendu graphique et captures du résultat (bureau caché).
  const graphique = process.env.CD_EFFECTIF_GRAPHICS === '1';
  try {
    const result = spawnSync(process.env.CD_GODOT_EXECUTABLE, [
      ...(graphique ? [] : ['--headless']), '--audio-driver', 'Dummy', '--max-fps', '120', '--path', path.resolve(__dirname, '../native/godot'),
      '--script', path.resolve(__dirname, 'godot-effectif-juillet.gd'),
    ], {
      env: { ...process.env, CD_NODE_EXECUTABLE: process.env.CD_NODE_EXECUTABLE || process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_DATA_DIR: profile },
      encoding: 'utf8', windowsHide: true, timeout: 480000,
    });
    const output = (result.stdout || '') + (result.stderr || '');
    console.log(output.trim().split('\n').filter(l => /contrôles|FAIL|ERROR/.test(l)).join('\n'));
    if (result.error) throw result.error;
    assert.equal(result.status, 0, output.slice(-6000));
    assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error|ERROR:/);
    assert.match(output, /EFFECTIF AU 1ER JUILLET : \d+ contrôles ; 0 échec/);
  } finally { fs.rmSync(profile, { recursive: true, force: true }); }
});
