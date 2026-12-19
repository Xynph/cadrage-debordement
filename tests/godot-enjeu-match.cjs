'use strict';
// « Enjeu du match » (pastilles de l'avant-match) dans le vrai Godot : voir godot-enjeu-match.gd.
// CD_ENJEU_CAPTURES=<dossier> : captures (sous affichage réel).
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');

test('Enjeu du match : pastilles de l\'avant-match, 2560×1440, 1920×1080 et 1280×720', { skip: !process.env.CD_GODOT_EXECUTABLE && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent' }, () => {
  const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-enjeu-'));
  const captures = process.env.CD_ENJEU_CAPTURES || '';
  const env = { ...process.env, CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_GODOT_DATA_DIR: profile, CD_ENJEU_CAPTURES: captures ? path.resolve(captures) : '' };
  const affichage = captures ? ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--headless'];
  const argv = [...affichage, '--audio-driver', 'Dummy', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'godot-enjeu-match.gd')];
  const result = spawnSync(process.env.CD_GODOT_EXECUTABLE, argv, { env, encoding: 'utf8', windowsHide: true, timeout: 900000 });
  const output = (result.stdout || '') + (result.stderr || '');
  console.log(output.trim().split('\n').filter(l => /ENJEU_MATCH|FAIL|ERROR/.test(l)).join('\n'));
  if (result.error) throw result.error;
  assert.equal(result.status, 0, output.slice(-6000));
  assert.match(output, /ENJEU_MATCH \{"checks":\d+,"failures":\[\]\}/);
  assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error/);
});
