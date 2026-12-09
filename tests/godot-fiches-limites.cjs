'use strict';
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');

test('Fiches Monde : prêt, import, comparaison, terrain neutre, courrier et frise', { skip: !process.env.CD_GODOT_EXECUTABLE && 'SDK Godot requis' }, () => {
  const godot = process.env.CD_GODOT_EXECUTABLE;
  assert.ok(godot, 'CD_GODOT_EXECUTABLE requis');
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-fiches-limites-'));
  try {
    // Graine fixe : sans elle, une blessure du camp du manager suspend le direct (choix du remplaçant) et les lots de pas n'atteignent plus la causerie suivante.
    const resultat = spawnSync(godot, [
      '--headless', '--audio-driver', 'Dummy', '--path', path.resolve(__dirname, '../native/godot'),
      '--script', path.join(__dirname, 'godot-fiches-limites.gd'),
    ], { encoding: 'utf8', windowsHide: true, timeout: 480000, env: {
      ...process.env, CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil, CD_GODOT_SEED: '777',
      CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1',
    } });
    const sortie = (resultat.stdout || '') + (resultat.stderr || '');
    console.log(sortie.trim());
    if (resultat.error) throw resultat.error;
    assert.equal(resultat.status, 0, sortie);
    assert.doesNotMatch(sortie, /SCRIPT ERROR|Parse Error|ERROR:/);
    assert.match(sortie, /FICHES LIMITES : [1-9][0-9]* contrôles, 0 échec/);
  } finally {
    fs.rmSync(profil, { recursive: true, force: true });
  }
});
