'use strict';
// Alternance des lignes partout (22/12/2026) : voir godot-alternance-partout.gd. Godot réel + worker réel, carrière Monde jetable.
const assert = require('node:assert/strict');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');

test('Alternance des lignes : toute liste de 4 lignes ou plus des écrans principaux est rayée', { skip: !process.env.CD_GODOT_EXECUTABLE && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent' }, () => {
  const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-alternance-'));
  const result = spawnSync(process.env.CD_GODOT_EXECUTABLE, ['--headless', '--audio-driver', 'Dummy', '--max-fps', '120', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'godot-alternance-partout.gd')], {
    env: { ...process.env, CD_NODE_EXECUTABLE: process.env.CD_NODE_EXECUTABLE || process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_DATA_DIR: profile },
    encoding: 'utf8', windowsHide: true, timeout: 600000,
  });
  const output = (result.stdout || '') + (result.stderr || '');
  fs.writeFileSync(path.join(profile, 'godot.log'), output);
  console.log(output.split('\n').filter(l => /ALTERNANCE|FAIL|ERROR/.test(l)).join('\n'));
  if (result.error) throw result.error;
  assert.equal(result.status, 0, output.slice(-6000));
  assert.match(output, /ALTERNANCE checks=\d+ failures=0/);
  assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error|ERROR:/);
});
