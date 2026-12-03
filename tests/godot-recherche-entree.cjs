'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');

test('Accueil et recherche en carrière Monde', { skip: !(process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE) && 'SDK Godot requis' }, () => {
  const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
  assert.ok(godot, 'CD_GODOT_EXECUTABLE doit désigner le SDK Godot');
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-recherche-entree-'));
  const resultat = spawnSync(godot, [
    '--headless', '--audio-driver', 'Dummy', '--path', 'native/godot',
    '--script', path.resolve(__dirname, 'godot-recherche-entree.gd'),
  ], {
    cwd: path.resolve(__dirname, '..'), encoding: 'utf8', windowsHide: true, timeout: 180000,
    env: { ...process.env, CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_SELF_TEST: '0',
      CD_GODOT_IMMERSIVE_SELF_TEST: '0', CD_GODOT_INTRO: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_GODOT_DATA_DIR: profil },
  });
  const journal = (resultat.stdout || '') + (resultat.stderr || '');
  fs.writeFileSync(path.join(profil, 'godot.log'), journal);
  console.log(journal.trim());
  console.log('Preuves recherche · ' + profil);
  if (resultat.error) throw resultat.error;
  assert.equal(resultat.status, 0, journal);
  assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error|ERROR:/);
  assert.match(journal, /RECHERCHE ENTREE · 0 échec\(s\)/);
});
