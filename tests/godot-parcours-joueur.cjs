'use strict';
// « Parcours du joueur » : frise « Carrière au club » dans l'onglet Parcours de la fiche (Godot réel + worker réel, carrière
// Monde). Trois joueurs : un vétéran (nombreuses saisons), un jeune (débuts) et un nouveau sans aucun fait (rien dessiné).
// CD_PARCOURS_CAPTURES=<dossier> : captures 1920×1080, 2560×1440 et 1280×720 ; CD_PARCOURS_VARIANTE=A|B|C force la présentation.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');

test('Parcours du joueur : frise datée sur la fiche', { skip: !process.env.CD_GODOT_EXECUTABLE && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent', timeout: 900000 }, () => {
  const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-parcours-joueur-'));
  const captures = process.env.CD_PARCOURS_CAPTURES;
  try {
    const result = spawnSync(process.env.CD_GODOT_EXECUTABLE, [
      ...(captures ? ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--headless']),
      '--audio-driver', 'Dummy', '--max-fps', '120', '--path', path.resolve(__dirname, '../native/godot'),
      '--script', path.resolve(__dirname, 'godot-parcours-joueur.gd'),
    ], {
      env: { ...process.env, CD_NODE_EXECUTABLE: process.env.CD_NODE_EXECUTABLE || process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_DATA_DIR: profile, CD_PARCOURS_CAPTURES: captures ? path.resolve(captures) : '' },
      encoding: 'utf8', windowsHide: true, timeout: 800000,
    });
    const output = (result.stdout || '') + (result.stderr || '');
    console.log(output.trim().split('\n').filter(l => /PARCOURS JOUEUR|FAIL/.test(l)).join('\n'));
    if (result.error) throw result.error;
    assert.equal(result.status, 0, output.slice(-6000));
    assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error|ERROR:/);
    assert.match(output, /PARCOURS JOUEUR : [1-9][0-9]* contrôles, 0 échec/);
  } finally { fs.rmSync(profile, { recursive: true, force: true }); }
});
