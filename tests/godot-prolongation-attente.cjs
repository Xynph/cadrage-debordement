'use strict';
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');

test('Effectif : prolongation utilisable après la réponse de délégation', { skip: !(process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE) && 'SDK Godot requis' }, () => {
  const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
  assert.ok(godot, 'SDK Godot requis : renseigner CD_GODOT_EXECUTABLE');
  const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-prolongation-attente-'));
  const result = spawnSync(godot, [
    '--headless', '--audio-driver', 'Dummy', '--path', 'native/godot',
    '--script', path.resolve(__dirname, 'godot-prolongation-attente.gd'),
  ], {
    cwd: path.resolve(__dirname, '..'),
    env: { ...process.env, CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_DATA_DIR: profile },
    encoding: 'utf8', windowsHide: true, timeout: 180000,
  });
  const output = (result.stdout || '') + (result.stderr || '');
  fs.writeFileSync(path.join(profile, 'godot.log'), output);
  console.log(output.trim());
  console.log('Journal Godot : ' + path.join(profile, 'godot.log'));
  if (result.error) throw result.error;
  assert.equal(result.status, 0, output);
  assert.match(output, /PROLONGATION_ATTENTE : 0 échec/);
  assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error|ERROR:/);
});
