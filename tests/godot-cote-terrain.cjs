'use strict';
// Côté du terrain (retour testeur du 16/12/2026) : comme dans Football Manager, les équipes changent de camp à la
// mi-temps sur le terrain 2D ; l'équipe qui reçoit est à gauche au coup d'envoi.
//   tests/godot-cote-terrain.gd : places à l'écran des deux équipes, en-buts, sens d'attaque, 1re et 2e période.
const path = require('node:path');
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');

const godot = process.env.CD_GODOT_EXECUTABLE;

test('Terrain 2D : l’équipe qui reçoit à gauche au coup d’envoi, changement de camp à la mi-temps', { skip: !godot && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent', timeout: 300000 }, () => {
  const result = spawnSync(godot, ['--headless', '--audio-driver', 'Dummy', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'godot-cote-terrain.gd')], {
    env: { ...process.env, CD_GODOT_SELF_TEST: '0' }, encoding: 'utf8', windowsHide: true, timeout: 240000,
  });
  const output = (result.stdout || '') + (result.stderr || '');
  console.log(output.trim().split('\n').filter(l => /contrôles|FAIL|ERROR/.test(l)).join('\n'));
  if (result.error) throw result.error;
  assert.equal(result.status, 0, output.slice(-6000));
  assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error/);
  assert.match(output, /Côté du terrain Godot · \d+ contrôles réussis/);
});
