'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');
const Monde = require('./helpers/carriere-monde.cjs');

const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;

test('Monde : Composition ouvre la couverture et retourne aux candidats sans changer la feuille', {
 skip: !godot && 'SDK Godot requis',
}, () => {
 const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-rotation-godot-'));
 try {
  const exportPath = path.join(profile, 'carriere.json');
  const caps = process.env.CD_ROTATION_CAPTURES;
  if (caps) fs.mkdirSync(caps, { recursive: true });
  const jeu = Monde.ouvrir({ testVm: true });
  try {
   Monde.creer(jeu, 0);
   fs.writeFileSync(exportPath, jeu.call('export').meta.exportText);
  } finally { jeu.fermer(); }
  for (const size of caps ? ['1280x720', '1920x1080', '2560x1440'] : ['1280x720']) {
   const dataDir = path.join(profile, size);
   const result = spawnSync(godot, [
    ...(caps ? ['--windowed', '--rendering-driver', 'opengl3'] : ['--headless']),
    '--audio-driver', 'Dummy', '--max-fps', '120',
    '--path', path.resolve(__dirname, '../native/godot'),
    '--script', path.join(__dirname, 'godot-rotation-premiere-ligne.gd'),
   ], {
    env: { ...process.env, CD_NODE_EXECUTABLE: process.env.CD_NODE_EXECUTABLE || process.execPath,
     CD_GODOT_SELF_TEST: '0', CD_GODOT_DATA_DIR: dataDir, CD_ROTATION_EXPORT: exportPath, CD_ROTATION_SIZE: size },
    encoding: 'utf8', windowsHide: true, timeout: 240000,
   });
   const output = (result.stdout || '') + (result.stderr || '');
   console.log(output.split('\n').filter(line => /ROTATION|FAIL|SCRIPT ERROR/.test(line)).join('\n'));
   assert.ifError(result.error);
   assert.equal(result.status, 0, output.slice(-6000));
   assert.match(output, /ROTATION \d+ contrôles, 0 échec/);
   assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error/);
  }
 } finally { fs.rmSync(profile, { recursive: true, force: true }); }
});
