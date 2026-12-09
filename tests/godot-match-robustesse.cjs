'use strict';
process.env.CD_MATCH_3D = '1'; // Cette suite couvre aussi le match 3D, coupé dans le jeu (native/godot/match_3d.gd).
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');

const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
if (!godot) { console.log('SKIP godot-match-robustesse.cjs : SDK Godot absent (CD_GODOT_EXE ou CD_GODOT_EXECUTABLE).'); process.exit(0); }
assert.ok(godot && fs.existsSync(godot), 'SDK Godot requis (CD_GODOT_EXECUTABLE ou CD_GODOT_EXE)');
const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-ecrans-match-'));
try {
  const resultat = spawnSync(godot, ['--headless', '--audio-driver', 'Dummy', '--path',
    path.resolve(__dirname, '../native/godot'), '--script', path.join(__dirname, 'godot-match-robustesse.gd')], {
    encoding: 'utf8', windowsHide: true, timeout: 240000,
    env: { ...process.env, CD_GODOT_SEED: '777', CD_GODOT_SELF_TEST: '0', CD_NODE_EXECUTABLE: process.execPath,
      CD_GODOT_DATA_DIR: profil, CD_MATCH_TEMPS_FORTS: '1', CD_MATCH_TEMPS_FORTS_NIVEAU: 'aucun',
      CD_MATCH_TEMPS_FORTS_HORLOGE: 'eclair', CD_MATCH_TEMPS_FORTS_VITESSE: '4' },
  });
  if (resultat.error) throw resultat.error;
  const sortie = resultat.stdout + resultat.stderr;
  assert.equal(resultat.status, 0, sortie);
  assert.doesNotMatch(sortie, /SCRIPT ERROR|Parse Error|ERROR:/);
  assert.match(sortie, /Robustesse des écrans du match · PASS/);
  console.log('Robustesse des écrans du match · PASS');
} finally {
  fs.rmSync(profil, { recursive: true, force: true });
}
