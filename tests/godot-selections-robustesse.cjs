'use strict';

const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;

test('Sélections Monde à 720p : courriers vers Offres, tri et défilement au clavier', { skip: !(process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE) && 'SDK Godot requis' }, () => {
  assert.ok(godot, 'SDK Godot requis');
  const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-selections-robustesse-'));
  try {
    const result = spawnSync(godot, [
      '--headless', '--audio-driver', 'Dummy', '--max-fps', '60', '--path', 'native/godot',
      '--script', path.resolve(__dirname, 'godot-selections-robustesse.gd'),
    ], {
      cwd: path.resolve(__dirname, '..'), encoding: 'utf8', timeout: 150000,
      env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1',
        CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profile },
    });
    const log = (result.stdout || '') + (result.stderr || '');
    if (result.error) throw result.error;
    const prefix = 'SELECTIONS_ROBUSTESSE ';
    const report = log.split('\n').find(line => line.startsWith(prefix));
    assert.ok(report, log);
    assert.deepEqual(JSON.parse(report.slice(prefix.length)).failures, [], log);
    assert.doesNotMatch(log, /SCRIPT ERROR|Parse Error|ERROR:/);
    assert.equal(result.status, 0, log);
  } finally {
    fs.rmSync(profile, { recursive: true, force: true });
  }
});
