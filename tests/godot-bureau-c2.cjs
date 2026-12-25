'use strict';
// Bureau C2 (choix de Léo du 08/12/2026) : quatre tailles et noms longs sans coupe ni défilement, chaque clic ouvre sa
// destination, survol visible, états de carrière (premiers pas, jour de match, match en cours, sans match, intersaison, amical).
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');

test('Bureau C2 : mise en page, destinations, survol, états', { skip: !process.env.CD_GODOT_EXECUTABLE && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent' }, () => {
  const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-bureau-c2-'));
  const result = spawnSync(process.env.CD_GODOT_EXECUTABLE, [
    // --fixed-fps : chaque image dure le même temps de jeu qu'à 120 images par seconde, sans attendre entre deux (25/12/2026).
    '--headless', '--audio-driver', 'Dummy', '--fixed-fps', '120', '--path', path.resolve(__dirname, '../native/godot'),
    '--script', path.resolve(__dirname, 'godot-bureau-c2.gd'),
  ], {
    env: { ...process.env, CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_SEED: '777', CD_GODOT_SELF_TEST: '0', CD_GODOT_DATA_DIR: profile },
    encoding: 'utf8', windowsHide: true, timeout: 900000,
  });
  const output = (result.stdout || '') + (result.stderr || '');
  fs.writeFileSync(path.join(profile, 'godot.log'), output);
  console.log(output.trim().split('\n').filter(l => /BUREAU C2|FAIL|ERROR/.test(l)).join('\n'));
  if (result.error) throw result.error;
  assert.equal(result.status, 0, output.slice(-6000));
  assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error|ERROR:/);
});
