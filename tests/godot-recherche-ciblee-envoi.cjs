'use strict';
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');

test('Recherche ciblée : brouillon protégé pendant sa mission en carrière Monde', { skip: !(process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE) && 'SDK Godot requis' }, () => {
  const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
  assert.ok(godot, 'CD_GODOT_EXECUTABLE requis');
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-recherche-envoi-'));
  try {
    const r = spawnSync(godot, ['--headless', '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.join(__dirname, 'godot-recherche-ciblee-envoi.gd')], {
      cwd: path.resolve(__dirname, '..'), encoding: 'utf8', windowsHide: true, timeout: 420000,
      env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil },
    });
    const journal = (r.stdout || '') + (r.stderr || '');
    if (r.error) throw new Error(r.error.message + '\n' + journal.slice(-4000));
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-4000));
    const prefixe = 'RECHERCHE_CIBLEE_ENVOI ';
    const ligne = journal.split('\n').find(l => l.startsWith(prefixe));
    assert.ok(ligne, journal.slice(-4000));
    assert.deepEqual(JSON.parse(ligne.slice(prefixe.length)).failures, [], journal.slice(-4000));
    assert.equal(r.status, 0, journal.slice(-4000));
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
