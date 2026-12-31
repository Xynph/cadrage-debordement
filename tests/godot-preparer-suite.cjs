'use strict';
// « Préparer la suite » dans le vrai jeu (Tactique › Préparation, image choisie par Léo le 31/12/2026) : vrais clics et
// clavier, vrai moteur. Détail des contrôles : godot-preparer-suite.gd.
// CD_SUITE_CAPTURES=<dossier> : images aux trois tailles.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');

test('Préparer la suite : trois rencontres, reprise dans la feuille, objectif, essai des contrats', { skip: !process.env.CD_GODOT_EXECUTABLE && 'SDK Godot requis' }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-preparer-suite-'));
  const captures = process.env.CD_SUITE_CAPTURES;
  if (captures) fs.mkdirSync(captures, { recursive: true });
  const r = spawnSync(process.env.CD_GODOT_EXECUTABLE, [
    ...(captures ? ['--display-driver', 'x11', '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--headless']),
    '--audio-driver', 'Dummy', '--max-fps', '60', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.join(__dirname, 'godot-preparer-suite.gd'),
  ], { encoding: 'utf8', timeout: 420000, env: { ...process.env, CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_GODOT_SEED: '27', CD_GODOT_DATA_DIR: profil } });
  const sortie = (r.stdout || '') + (r.stderr || '');
  console.log(sortie.split('\n').filter(l => /PREPARER|FAIL|ERROR|REFUS|MESURE/.test(l)).join('\n'));
  assert.equal(r.status, 0, sortie.slice(-6000));
  assert.match(sortie, /PREPARER LA SUITE \d+ controles, 0 echec/);
  assert.doesNotMatch(sortie, /SCRIPT ERROR|Parse Error|Assertion failed/);
});
