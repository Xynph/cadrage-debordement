'use strict';
// « Mon carnet » à deux volets, carrière Monde, dans le vrai jeu. Captures : CD_CARNET_CAPTURES=<dossier>, CD_CARNET_TAILLE=LxH.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');

test('Mon carnet à deux volets (carrière Monde)', { skip: !process.env.CD_GODOT_EXECUTABLE && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent' }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-carnet-'));
  const captures = process.env.CD_CARNET_CAPTURES;
  const result = spawnSync(process.env.CD_GODOT_EXECUTABLE, [
    ...(captures ? ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', process.env.CD_CARNET_TAILLE || '1920x1080'] : ['--headless']),
    '--audio-driver', 'Dummy', '--max-fps', '120', '--path', path.resolve(__dirname, '../native/godot'),
    '--script', path.resolve(__dirname, 'godot-carnet-ecran.gd'),
  ], {
    env: { ...process.env, CD_NODE_EXECUTABLE: process.env.CD_NODE_EXECUTABLE || process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_DATA_DIR: path.join(profil, 'donnees') },
    encoding: 'utf8', windowsHide: true, timeout: 240000, maxBuffer: 64 * 1024 * 1024,
  });
  const sortie = (result.stdout || '') + (result.stderr || '');
  console.log(sortie.trim().split('\n').filter(l => /CARNET|FAIL|ERROR|at: /.test(l)).slice(0, 60).join('\n'));
  if (result.error) throw result.error;
  assert.equal(result.status, 0, sortie.slice(-6000));
  assert.match(sortie, /CARNET ECRAN \d+ controles, 0 echec/);
  assert.doesNotMatch(sortie, /SCRIPT ERROR|Parse Error/);
});
