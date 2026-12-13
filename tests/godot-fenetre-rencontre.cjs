'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');

test('Fenêtre d’une rencontre : frise, statistiques, rien d’inventé, sans texte coupé à trois tailles', { skip: !process.env.CD_GODOT_EXECUTABLE && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent' }, () => {
  const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-fenetre-rencontre-'));
  try {
    const result = spawnSync(process.env.CD_GODOT_EXECUTABLE, [
      '--headless', '--audio-driver', 'Dummy', '--max-fps', '120', '--path', path.resolve(__dirname, '../native/godot'),
      '--script', path.resolve(__dirname, 'godot-fenetre-rencontre.gd'),
    ], {
      env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_DATA_DIR: profile },
      encoding: 'utf8', windowsHide: true, timeout: 300000,
    });
    const output = (result.stdout || '') + (result.stderr || '');
    console.log(output.trim().split('\n').filter(l => /FENETRE RENCONTRE|FAIL|ERROR/.test(l)).join('\n'));
    if (result.error) throw result.error;
    assert.equal(result.status, 0, output.slice(-6000));
    assert.match(output, /FENETRE RENCONTRE : \d+ contrôles ; 0 échec/);
    assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error|is_inside_tree/);
  } finally { fs.rmSync(profile, { recursive: true, force: true }); }
});
