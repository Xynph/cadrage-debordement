'use strict';
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');

const godot = process.env.CD_GODOT_EXECUTABLE;
const depot = path.resolve(__dirname, '..');

test('Monde : un titulaire suspendu porte sa pastille dans l’Effectif, la fiche et la Composition', {
  skip: !godot && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent', timeout: 600000,
}, () => {
  const dossier = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-godot-suspendu-pastille-'));
  try {
    const resultat = spawnSync(godot, [
      '--headless', '--audio-driver', 'Dummy', '--max-fps', '0',
      '--log-file', path.join(dossier, 'godot.log'), '--path', path.join(depot, 'native/godot'),
      '--script', path.join(__dirname, 'godot-suspendu-pastille.gd'),
    ], {
      cwd: depot, encoding: 'utf8', windowsHide: true, timeout: 580000,
      env: {
        ...process.env, CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_SELF_TEST: '0',
        CD_GODOT_GUIDE_MODULE_TEST: '1', CD_GODOT_DATA_DIR: dossier,
      },
    });
    if (resultat.error) throw resultat.error;
    const journal = (resultat.stdout || '') + (resultat.stderr || '');
    assert.equal(resultat.status, 0, journal.slice(-6000));
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/);
    assert.match(journal, /SUSPENDU PASTILLE : 0 échec\(s\)/, journal.slice(-6000));
  } finally {
    fs.rmSync(dossier, { recursive: true, force: true });
  }
});
