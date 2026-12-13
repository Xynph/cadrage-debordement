'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');
const Monde = require('./helpers/carriere-monde.cjs');

test('Recruter ouvre une recherche ciblée préremplie depuis le Planificateur', {
  skip: !process.env.CD_GODOT_EXECUTABLE && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent',
}, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-plan-recherche-'));
  const exportPath = path.join(profil, 'carriere.json');
  const jeu = Monde.ouvrir({ testVm: true });
  try {
    Monde.creer(jeu, 102);
    fs.writeFileSync(exportPath, jeu.call('export').meta.exportText);
  } finally {
    jeu.fermer();
  }
  const captures = process.env.CD_PLAN_RECHERCHE_CAPTURES;
  if (captures) fs.mkdirSync(captures, { recursive: true });
  const result = spawnSync(process.env.CD_GODOT_EXECUTABLE, [
    ...(captures ? ['--windowed', '--rendering-driver', 'opengl3'] : ['--headless']),
    '--audio-driver', 'Dummy', '--max-fps', '120',
    '--path', path.resolve(__dirname, '../native/godot'),
    '--script', path.resolve(__dirname, 'godot-planificateur-recherche.gd'),
  ], {
    env: { ...process.env, CD_NODE_EXECUTABLE: process.env.CD_NODE_EXECUTABLE || process.execPath,
      CD_GODOT_SELF_TEST: '0', CD_GODOT_DATA_DIR: path.join(profil, 'donnees'), CD_PLAN_RECHERCHE_EXPORT: exportPath },
    encoding: 'utf8', windowsHide: true, timeout: 240000,
  });
  const output = (result.stdout || '') + (result.stderr || '');
  fs.writeFileSync(path.join(profil, 'godot.log'), output);
  console.log(output.trim().split('\n').filter(line => /PLAN_RECHERCHE|FAIL|ERROR/.test(line)).join('\n'));
  if (result.error) throw result.error;
  assert.equal(result.status, 0, output.slice(-6000));
  assert.match(output, /PLAN_RECHERCHE \d+ contrôles, 0 échec/);
  assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error/);
});
