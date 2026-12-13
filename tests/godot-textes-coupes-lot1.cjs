'use strict';
const path = require('node:path');
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');

test('Textes coupés (lot 1) : liste du sélecteur du comparateur et carte adversaire d’avant-match', {
  skip: !process.env.CD_GODOT_EXECUTABLE && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent',
}, () => {
  const result = spawnSync(process.env.CD_GODOT_EXECUTABLE, [
    '--headless', '--audio-driver', 'Dummy', '--path', 'native/godot',
    '--script', path.resolve(__dirname, 'godot-textes-coupes-lot1.gd'),
  ], { env: { ...process.env, CD_GODOT_SELF_TEST: '0' }, encoding: 'utf8', windowsHide: true, timeout: 120000 });
  const output = (result.stdout || '') + (result.stderr || '');
  console.log(output.trim());
  if (result.error) throw result.error;
  assert.equal(result.status, 0, output);
  assert.match(output, /TEXTES COUPÉS LOT 1 : \d+ contrôles ; 0 échecs/);
  assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error|ERROR:/);
});
