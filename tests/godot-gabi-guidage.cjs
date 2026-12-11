'use strict';
// Guidage des premiers pas par Gabi (bulle de BD, flèche et spot sur la cible du pas MAINTENANT, jamais bloquant,
// avance quand le pas est fait, masquable dans Réglages) : carrière Monde réelle. Exécution native Godot, sautée sans SDK.
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const assert = require('node:assert/strict');
const {spawnSync} = require('node:child_process');
const godot = process.env.CD_GODOT_EXE || process.env.CD_GODOT_EXECUTABLE;
if (!godot) { console.log('SKIP godot-gabi-guidage.cjs : SDK Godot absent (CD_GODOT_EXE ou CD_GODOT_EXECUTABLE).'); process.exit(0); }
const root = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-gabi-guidage-'));
try {
  const result = spawnSync(godot, ['--headless', '--max-fps', '120', '--audio-driver', 'Dummy', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'godot-gabi-guidage.gd')], {
    windowsHide: true, encoding: 'utf8', timeout: 360000,
    env: {...process.env, CD_GODOT_SEED: process.env.CD_GODOT_SEED || '777', CD_GODOT_SELF_TEST: '0', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: path.join(root, 'PrototypeGodot')},
  });
  const log = (result.stdout || '') + (result.stderr || '');
  console.log(log);
  if (result.error) throw result.error;
  assert.doesNotMatch(log, /SCRIPT ERROR|Parse Error/);
  assert.match(log, /GABI_GUIDAGE \d+ controles, 0 echec/);
  assert.equal(result.status, 0, log);
} finally { fs.rmSync(root, {recursive: true, force: true}); }
