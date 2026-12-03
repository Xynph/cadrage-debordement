'use strict';
// Capture sur le bureau caché de godot-slot.ps1 (branche jetable, rien n'est livré).
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');

const captures = path.resolve(process.env.CD_CAPTURE_DOSSIER);
const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-maquette-dossier-'));
try {
  fs.mkdirSync(captures, { recursive: true });
  const r = spawnSync(process.env.CD_GODOT_EXECUTABLE, [
    '--display-driver', 'windows', '--rendering-method', 'gl_compatibility', '--audio-driver', 'Dummy',
    '--windowed', '--resolution', '1280x720', '--max-fps', '60', '--quit-after', '10800',
    '--path', 'native/godot', '--script', path.join(__dirname, 'maquette-dossier.gd'),
  ], {
    encoding: 'utf8', windowsHide: true, timeout: 210000,
    env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_DATA_DIR: path.join(profil, 'carriere'), CD_GODOT_INTRO: '0',
      CD_GODOT_SEED: '4242', CD_NODE_EXECUTABLE: process.execPath, CD_CAPTURE_DOSSIER: captures },
  });
  const sortie = (r.stdout || '') + (r.stderr || '');
  console.log(sortie.slice(-6000));
  if (r.error) throw r.error;
  assert.doesNotMatch(sortie, /SCRIPT ERROR|Parse Error/);
  assert.equal(r.status, 0);
} finally {
  fs.rmSync(profil, { recursive: true, force: true });
}
