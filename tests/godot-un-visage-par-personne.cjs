'use strict';
// Même personne, même visage, sur tous les écrans du jeu : voir tests/godot-un-visage-par-personne.gd. Le moteur : tests/un-visage-par-personne.cjs.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');

test('Même personne, même visage, du choix du club à tous les écrans', { skip: !process.env.CD_GODOT_EXECUTABLE && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent' }, () => {
  const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-un-visage-'));
  const result = spawnSync(process.env.CD_GODOT_EXECUTABLE, [
    '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080', '--audio-driver', 'Dummy', '--max-fps', '120', '--path', path.resolve(__dirname, '../native/godot'),
    '--script', path.resolve(__dirname, 'godot-un-visage-par-personne.gd'),
  ], {
    env: { ...process.env, CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_SEED: '12345', CD_HARNAIS_COURRIER_LU: '1', CD_HARNAIS_FEUILLE_HISTORIQUE: '0', CD_HARNAIS_PRESSE_ARRIVEE: '0', CD_HARNAIS_ARRIVEE_CLUB: '0', CD_HARNAIS_NEGO_CLASSIQUE: '0', CD_HARNAIS_ACCUEIL_GABI: '0', CD_GODOT_DATA_DIR: profile },
    encoding: 'utf8', windowsHide: true, timeout: Number(process.env.CD_PLANCHER_DELAI || 1500000),
  });
  const output = (result.stdout || '') + (result.stderr || '');
  fs.writeFileSync(path.join(profile, 'godot.log'), output);
  console.log(output.trim().split('\n').filter(l => /UN VISAGE|FAIL|ERROR/.test(l)).join('\n'));
  if (result.error) throw result.error;
  assert.equal(result.status, 0, output.slice(-6000));
  // Les fenêtres ouvertes par le parcours laissent des ressources à la sortie : seules ces lignes-là sont tolérées.
  assert.doesNotMatch(output.split('\n').filter(l => !/(leaked|still in use) at exit/.test(l)).join('\n'), /SCRIPT ERROR|Parse Error|ERROR:/);
  assert.match(output, /UN VISAGE : [1-9]\d* portraits/);
});
