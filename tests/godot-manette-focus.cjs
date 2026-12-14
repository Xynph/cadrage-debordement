'use strict';
// Manette : croix et stick donnent le focus à un élément logique sur chaque écran principal, puis on circule partout
// (vrais événements joypad injectés, carrière Monde). Souris et clavier n'en font pas apparaître.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');

test('Manette : le focus vient à la croix et au stick, sur chaque écran', { skip: !process.env.CD_GODOT_EXECUTABLE && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent' }, () => {
  const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-manette-focus-'));
  // CD_MANETTE_FOCUS_CAPTURES=<dossier> CD_MANETTE_FOCUS_SIZE=LxH : rendu fenêtré (X11 / gl_compatibility) et une capture par écran.
  const captures = process.env.CD_MANETTE_FOCUS_CAPTURES || '';
  const taille = process.env.CD_MANETTE_FOCUS_SIZE || '1920x1080';
  const affichage = captures ? ['--display-driver', 'x11', '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', taille] : ['--headless'];
  const result = spawnSync(process.env.CD_GODOT_EXECUTABLE, [
    ...affichage, '--audio-driver', 'Dummy', '--max-fps', '120', '--path', path.resolve(__dirname, '../native/godot'),
    '--script', path.resolve(__dirname, 'godot-manette-focus.gd'),
  ], {
    env: { ...process.env, CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_DATA_DIR: profile, CD_MANETTE_FOCUS_CAPTURES: captures ? path.resolve(captures) : '', CD_MANETTE_FOCUS_SIZE: taille },
    encoding: 'utf8', windowsHide: true, timeout: 360000,
  });
  const output = (result.stdout || '') + (result.stderr || '');
  fs.writeFileSync(path.join(profile, 'godot.log'), output);
  console.log(output.trim().split('\n').filter(l => /MANETTE|FAIL|SCRIPT ERROR/.test(l)).join('\n'));
  if (result.error) throw result.error;
  assert.equal(result.status, 0, output.slice(-6000));
  assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error/);
});
