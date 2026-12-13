'use strict';
// Fiche joueur et mini-fiche (décisions de Léo du 19/11/2026) : interface Godot réelle + worker réel, carrière Monde.
//   36 attributs en première page, barème coloré, chiffre toujours écrit, drapeau, survol = mini-fiche (Control, aucune
//   fenêtre), clic sur le nom = fiche complète, attributs inconnus = « — ».
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');

test('Fiche joueur complète et mini-fiche au survol (carrière Monde)', { skip: !process.env.CD_GODOT_EXECUTABLE && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent' }, () => {
  const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-fiche-joueur-'));
  // CD_FICHE_CAPTURES=<dossier> : captures de la fenêtre « Apprendre un poste » (rendu fenêtré).
  const captures = process.env.CD_FICHE_CAPTURES;
  const affichage = captures ? ['--display-driver', process.platform === 'win32' ? 'windows' : 'x11', '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--headless'];
  const result = spawnSync(process.env.CD_GODOT_EXECUTABLE, [
    ...affichage, '--audio-driver','Dummy', '--max-fps', '120', '--path', path.resolve(__dirname, '../native/godot'),
    '--script', path.resolve(__dirname, 'godot-fiche-joueur.gd'),
  ], {
    env: { ...process.env, CD_NODE_EXECUTABLE: process.env.CD_NODE_EXECUTABLE || process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_DATA_DIR: profile, CD_FICHE_CAPTURES: captures ? path.resolve(captures) : '' },
    encoding: 'utf8', windowsHide: true, timeout: 300000,
  });
  const output = (result.stdout || '') + (result.stderr || '');
  fs.writeFileSync(path.join(profile, 'godot.log'), output);
  console.log(output.trim().split('\n').filter(l => /FICHE JOUEUR|FAIL|ERROR/.test(l)).join('\n'));
  if (result.error) throw result.error;
  assert.equal(result.status, 0, output.slice(-6000));
  assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error|ERROR:/);
});
