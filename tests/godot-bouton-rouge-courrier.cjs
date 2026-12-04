'use strict';
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const godot = process.env.CD_GODOT_EXECUTABLE;
const depot = path.resolve(__dirname, '..');

test('Bouton rouge, convocation, compte rendu et match de sélection archivé', {
  skip: !godot && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent', timeout: 900000,
}, () => {
  const dossier = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-bouton-rouge-courrier-'));
  try {
    const result = spawnSync(godot, [
      '--headless', '--audio-driver', 'Dummy', '--fixed-fps', '60', '--max-fps', '0',
      '--log-file', path.join(dossier, 'godot.log'), '--path', path.join(depot, 'native/godot'),
      '--script', path.join(__dirname, 'godot-bouton-rouge-courrier.gd'),
    ], {
      cwd: depot, env: { ...process.env, CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_SELF_TEST: '0',
        CD_GODOT_SEED: '13', CD_GODOT_DATA_DIR: dossier }, encoding: 'utf8', windowsHide: true, timeout: 840000,
      maxBuffer: 8 * 1024 * 1024,
    });
    if (result.error) throw result.error;
    const sortie = (result.stdout || '') + (result.stderr || '');
    console.log(sortie.split(/\r?\n/).filter(ligne => /contrôles réussis|FAIL|ERROR/.test(ligne)).join('\n'));
    assert.equal(result.status, 0, sortie.slice(-6000));
    assert.doesNotMatch(sortie, /SCRIPT ERROR|Parse Error/);
    assert.match(sortie, /Bouton rouge et courrier Godot · \d+ contrôles réussis/);
  } finally {
    fs.rmSync(dossier, { recursive: true, force: true });
  }
});
