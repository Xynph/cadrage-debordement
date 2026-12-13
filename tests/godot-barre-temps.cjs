'use strict';
// Barre du haut « le temps qui défile » (lot L2) : interface Godot réelle + worker réel, carrière Monde au 13/07/2026.
//   tests/godot-barre-temps.gd : date, adversaire et délai, pastille d'heure, bouton CONTINUER / TRAITEMENT / MESSAGES,
//   priorité du bouton rouge, mode calme sans animation.
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');

const godot = process.env.CD_GODOT_EXECUTABLE;

test('Barre du haut : date, heure, CONTINUER / TRAITEMENT / MESSAGES, bouton rouge prioritaire, mode calme', { skip: !godot && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent', timeout: 600000 }, () => {
  const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-barre-temps-'));
  try {
    const result = spawnSync(godot, ['--headless', '--audio-driver', 'Dummy', '--max-fps', '120', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'godot-barre-temps.gd')], {
      env: { ...process.env, CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_DATA_DIR: profile }, encoding: 'utf8', windowsHide: true, timeout: 480000,
    });
    const output = (result.stdout || '') + (result.stderr || '');
    console.log(output.trim().split('\n').filter(l => /contrôles|FAIL|ERROR/.test(l)).join('\n'));
    if (result.error) throw result.error;
    assert.equal(result.status, 0, output.slice(-6000));
    assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error/);
    assert.match(output, /Barre du temps Godot · \d+ contrôles réussis/);
  } finally { fs.rmSync(profile, { recursive: true, force: true }); }
});
