'use strict';
// Liste des candidats de la Composition (club et feuille de la sélection, même écran) : le (i) de chaque nom reste
// dans la colonne Joueur, sans mordre sur la colonne Postes, à 1280, 1920 et 2560 (interface Godot réelle, carrière Monde).
// CD_CANDIDATS_INFO_OUTPUT=<dossier> avec un affichage graphique : captures aux trois tailles.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');

test('Candidats de la Composition : (i) dans la colonne Joueur, jamais sur Postes', { skip: !process.env.CD_GODOT_EXECUTABLE && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent' }, () => {
  const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-candidats-info-'));
  const graphique = Boolean(process.env.CD_CANDIDATS_INFO_OUTPUT);
  const result = spawnSync(process.env.CD_GODOT_EXECUTABLE, [
    ...(graphique ? ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--headless']),
    '--audio-driver', 'Dummy', '--max-fps', '120', '--path', path.resolve(__dirname, '../native/godot'),
    '--script', path.resolve(__dirname, 'godot-candidats-info.gd'),
  ], {
    env: { ...process.env, CD_NODE_EXECUTABLE: process.env.CD_NODE_EXECUTABLE || process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_DATA_DIR: profile },
    encoding: 'utf8', windowsHide: true, timeout: 420000,
  });
  const output = (result.stdout || '') + (result.stderr || '');
  fs.writeFileSync(path.join(profile, 'godot.log'), output);
  console.log(output.trim().split('\n').filter(l => /CANDIDATS INFO|FAIL|ERROR/.test(l)).join('\n'));
  if (result.error) throw result.error;
  assert.equal(result.status, 0, output.slice(-6000));
  assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error/);
});
