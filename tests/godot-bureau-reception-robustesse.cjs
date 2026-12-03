'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');

test('Bureau et Réception : guide, courrier ciblé et réponse unique en carrière Monde', { skip: !(process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE) && 'SDK Godot requis' }, () => {
  const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
  assert.ok(godot, 'SDK Godot requis');
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-bureau-reception-'));
  try {
    const result = spawnSync(godot, [
      '--headless', '--audio-driver', 'Dummy', '--path', 'native/godot',
      '--script', path.join(__dirname, 'godot-bureau-reception-robustesse.gd'),
    ], {
      cwd: path.resolve(__dirname, '..'), encoding: 'utf8', windowsHide: true, timeout: 180000,
      env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_INTRO: '0', CD_GODOT_GUIDE_MODULE_TEST: '0',
        CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil, CD_GODOT_SEED: '3' },
    });
    const journal = (result.stdout || '') + (result.stderr || '');
    if (result.error) throw new Error(result.error.message + '\n' + journal);
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error|ERROR:/, journal);
    const marqueur = 'BUREAU_RECEPTION_ROBUSTESSE ';
    const ligne = journal.split('\n').find(line => line.startsWith(marqueur));
    assert.ok(ligne, journal);
    assert.deepEqual(JSON.parse(ligne.slice(marqueur.length)).failures, [], journal);
    assert.equal(result.status, 0, journal);
  } finally {
    fs.rmSync(profil, { recursive: true, force: true });
  }
});
