'use strict';
// Plancher de 12 px réels (après l'échelle de la coque) sur les écrans principaux à 1280×720, 1920×1080 et 2560×1440 : voir tests/godot-plancher-12px.gd.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');

test('Plancher de 12 px réels sur les écrans principaux', { skip: !process.env.CD_GODOT_EXECUTABLE && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent' }, () => {
  const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-plancher-'));
  const result = spawnSync(process.env.CD_GODOT_EXECUTABLE, [
    ...(process.env.CD_PLANCHER_CAPTURES ? ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--headless']), '--audio-driver', 'Dummy', '--max-fps', '120', '--path', path.resolve(__dirname, '../native/godot'),
    '--script', path.resolve(__dirname, 'godot-plancher-12px.gd'),
  ], {
    env: { ...process.env, CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_SELF_TEST: '0', CD_HARNAIS_COURRIER_LU: '1', CD_GODOT_DATA_DIR: profile },
    encoding: 'utf8', windowsHide: true, timeout: Number(process.env.CD_PLANCHER_DELAI || 900000),
  });
  const output = (result.stdout || '') + (result.stderr || '');
  fs.writeFileSync(path.join(profile, 'godot.log'), output);
  console.log(output.trim().split('\n').filter(l => /PLANCHER|FAIL|ERROR/.test(l)).join('\n'));
  if (result.error) throw result.error;
  assert.equal(result.status, 0, output.slice(-6000));
  assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error|ERROR:/);
});
