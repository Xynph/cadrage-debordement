'use strict';
// Horloge du match 2D (retour testeur du 16/12/2026) : les secondes ne restent pas sur « :59 » pendant que le terrain
// rejoue la minute.
//   tests/godot-horloge-2d.gd : minutes du moteur plus rapides que les faits joués par le terrain.
const path = require('node:path');
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');

const godot = process.env.CD_GODOT_EXECUTABLE;

test('Match 2D : les secondes suivent le terrain en retard, sans s’arrêter sur « :59 »', { skip: !godot && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent', timeout: 300000 }, () => {
  const result = spawnSync(godot, ['--headless', '--audio-driver', 'Dummy', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'godot-horloge-2d.gd')], {
    env: { ...process.env, CD_GODOT_SELF_TEST: '0' }, encoding: 'utf8', windowsHide: true, timeout: 240000,
  });
  const output = (result.stdout || '') + (result.stderr || '');
  console.log(output.trim().split('\n').filter(l => /contrôles|FAIL|ERROR/.test(l)).join('\n'));
  if (result.error) throw result.error;
  assert.equal(result.status, 0, output.slice(-6000));
  assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error/);
  assert.match(output, /Horloge 2D Godot · \d+ contrôles réussis/);
});
