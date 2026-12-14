'use strict';
// Fenêtre TRAITEMENT d'un sélectionneur : le courrier des sélections arrivé pendant l'avance est dans « Ce qui se passe »
// (tests/godot-traitement-selection.gd, modèle factice, aucun moteur).
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');

const godot = process.env.CD_GODOT_EXECUTABLE;

test('Fenêtre Traitement : courrier de la sélection dans le fil', { skip: !godot && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent', timeout: 240000 }, () => {
  const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-traitement-selection-'));
  try {
    const result = spawnSync(godot, ['--headless', '--audio-driver', 'Dummy', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'godot-traitement-selection.gd')], {
      env: { ...process.env, CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_DATA_DIR: profile }, encoding: 'utf8', windowsHide: true, timeout: 200000,
    });
    const output = (result.stdout || '') + (result.stderr || '');
    console.log(output.trim().split('\n').filter(l => /contrôles|FAIL|ERROR/.test(l)).join('\n'));
    if (result.error) throw result.error;
    assert.equal(result.status, 0, output.slice(-6000));
    assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error/);
    assert.match(output, /Traitement sélection Godot · \d+ contrôles réussis/);
  } finally { fs.rmSync(profile, { recursive: true, force: true }); }
});
