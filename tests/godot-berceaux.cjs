'use strict';
// Berceaux des jeunes (lot 1 des origines) : bandeau de la fiche et début de la frise « Carrière au club » d'un Espoir né dans la
// carrière (Godot réel + worker réel, carrière Monde). Voir godot-berceaux.gd.
// CD_BERCEAUX_CAPTURES=<dossier> : captures des trois présentations (A, B, C) en 1920×1080, 2560×1440 et 1280×720.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');

test('Berceaux : bassin et club formateur sur la fiche et la frise', { skip: !process.env.CD_GODOT_EXECUTABLE && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent', timeout: process.env.CD_BERCEAUX_CAPTURES ? 2100000 : 900000 }, () => {
  const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-berceaux-'));
  const captures = process.env.CD_BERCEAUX_CAPTURES;
  try {
    const result = spawnSync(process.env.CD_GODOT_EXECUTABLE, [
      ...(captures ? ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--headless']),
      '--audio-driver', 'Dummy', '--max-fps', '120', '--path', path.resolve(__dirname, '../native/godot'),
      '--script', path.resolve(__dirname, 'godot-berceaux.gd'),
    ], {
      env: { ...process.env, CD_NODE_EXECUTABLE: process.env.CD_NODE_EXECUTABLE || process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_DATA_DIR: profile, CD_BERCEAUX_CAPTURES: captures ? path.resolve(captures) : '' },
      encoding: 'utf8', windowsHide: true, timeout: process.env.CD_BERCEAUX_CAPTURES ? 2000000 : 800000,
    });
    const output = (result.stdout || '') + (result.stderr || '');
    console.log(output.trim().split('\n').filter(l => /BERCEAUX|FAIL/.test(l)).join('\n'));
    if (result.error) throw result.error;
    assert.equal(result.status, 0, output.slice(-6000));
    assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error|ERROR:/);
    assert.match(output, /BERCEAUX : [1-9][0-9]* contrôles, 0 échec/);
  } finally { fs.rmSync(profile, { recursive: true, force: true }); }
});
