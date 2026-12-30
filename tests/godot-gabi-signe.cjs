'use strict';
// Signe « Gabi a un conseil » (choix de Léo du 30/12/2026 : bulle crème à trois points près de sa tête) sur une vraie
// carrière Monde : voir godot-gabi-signe.gd. Ignorée sans SDK. CD_SIGNE_CAPTURES=<dossier> : captures sous affichage réel.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const godot = process.env.CD_GODOT_EXE || process.env.CD_GODOT_EXECUTABLE;
if (!godot) { console.log('SKIP godot-gabi-signe.cjs : SDK Godot absent (CD_GODOT_EXE ou CD_GODOT_EXECUTABLE).'); process.exit(0); }
// Deux lancements : les écrans de gestion, puis un vrai jour de match (départ la veille du premier match).
for (const phase of ['gestion', 'match']) {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-gabi-signe-'));
  const result = spawnSync(godot, [...(process.env.CD_SIGNE_CAPTURES ? [] : ['--headless']), '--max-fps', '120', '--audio-driver', 'Dummy', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'godot-gabi-signe.gd')], {
    windowsHide: true, encoding: 'utf8', timeout: 420000,
    env: { ...process.env, CD_SIGNE_PHASE: phase, CD_GODOT_SELF_TEST: '0', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: path.join(root, 'PrototypeGodot') },
  });
  const log = (result.stdout || '') + (result.stderr || '');
  console.log(log);
  if (result.error) throw result.error;
  assert.equal(result.status, 0, phase + ' : ' + log.slice(-6000));
  assert.match(log, /GABI_SIGNE \d+ controles, 0 echec/);
  assert.doesNotMatch(log, /SCRIPT ERROR|Parse Error/);
}
