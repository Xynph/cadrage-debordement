'use strict';
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');

const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
if (!godot) { console.log('SKIP godot-entree-regressions.cjs : SDK Godot absent (CD_GODOT_EXE ou CD_GODOT_EXECUTABLE).'); process.exit(0); }
const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-entree-regressions-'));
try {
  const resultat = spawnSync(godot, [
    '--headless', '--audio-driver', 'Dummy', '--path', 'native/godot',
    '--script', path.resolve(__dirname, 'godot-entree-regressions.gd'),
  ], {
    cwd: path.resolve(__dirname, '..'), encoding: 'utf8', windowsHide: true, timeout: 180000,
    env: { ...process.env, CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_SELF_TEST: '0',
      CD_GODOT_IMMERSIVE_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_GODOT_INTRO: '0',
      CD_GODOT_DATA_DIR: path.join(profil, 'PrototypeGodot') },
  });
  const journal = (resultat.stdout || '') + (resultat.stderr || '');
  console.log(journal.trim());
  if (resultat.error) throw resultat.error;
  assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error|ERROR:/);
  assert.match(journal, /^ENTREE REGRESSIONS .+$/m);
  assert.equal(resultat.status, 0, journal);
} finally {
  fs.rmSync(profil, { recursive: true, force: true });
}
