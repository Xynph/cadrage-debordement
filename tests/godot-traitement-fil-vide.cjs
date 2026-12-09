'use strict';
// Fenêtre TRAITEMENT (maquette B) au début d'une carrière Monde : colonne « CE QUI SE PASSE » jamais vide, courriers du
// jour de départ et de l'arrêt dans le fil, amicaux sur les pastilles, rien de coupé (tests/godot-traitement-fil-vide.gd).
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');

const godot = process.env.CD_GODOT_EXECUTABLE;

test('Fenêtre Traitement : fil vide rempli, courriers du départ et de l\'arrêt, amicaux', { skip: !godot && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent', timeout: 600000 }, () => {
  const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-traitement-fil-vide-'));
  try {
    const result = spawnSync(godot, ['--headless', '--audio-driver', 'Dummy', '--max-fps', '120', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'godot-traitement-fil-vide.gd')], {
      env: { ...process.env, CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_DATA_DIR: profile, CD_GODOT_SEED: process.env.CD_GODOT_SEED || '777' }, encoding: 'utf8', windowsHide: true, timeout: 480000,
    });
    const output = (result.stdout || '') + (result.stderr || '');
    console.log(output.trim().split('\n').filter(l => /contrôles|FAIL|ERROR/.test(l)).join('\n'));
    if (result.error) throw result.error;
    assert.equal(result.status, 0, output.slice(-6000));
    assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error/);
    assert.match(output, /Fil vide Traitement Godot · \d+ contrôles réussis/);
  } finally { fs.rmSync(profile, { recursive: true, force: true }); }
});
