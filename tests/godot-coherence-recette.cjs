'use strict';
// Recette d'une carrière de club (#1888) : mêmes chiffres d'un écran à l'autre (voir godot-coherence-recette.gd).
// CD_COHERENCE_RECETTE_CAPTURES=<dossier> : captures du vrai jeu (fenêtré) aux trois résolutions.
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const { preparer } = require('./helpers/carriere-recette-club.cjs');

test('Carrière de club : classement, salaires, jeunes, disponibles, semaine, confiance, fenêtre internationale et notes du XV dits pareil partout', {
  skip: !process.env.CD_GODOT_EXECUTABLE && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent',
  timeout: 900000,
}, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-coherence-recette-'));
  const captures = process.env.CD_COHERENCE_RECETTE_CAPTURES || '';
  try {
    preparer(profil);
    if (captures) fs.mkdirSync(captures, { recursive: true });
    const resultat = spawnSync(process.env.CD_GODOT_EXECUTABLE, [
      ...(captures ? ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--headless']),
      '--audio-driver', 'Dummy', '--max-fps', '120', '--path', 'native/godot',
      '--script', path.resolve(__dirname, 'godot-coherence-recette.gd'),
    ], {
      cwd: path.resolve(__dirname, '..'), encoding: 'utf8', windowsHide: true, timeout: 600000,
      env: { ...process.env, CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_DATA_DIR: profil, CD_COHERENCE_RECETTE_CAPTURES: captures },
    });
    const journal = (resultat.stdout || '') + (resultat.stderr || '');
    console.log(journal.trim());
    if (resultat.error) throw resultat.error;
    assert.equal(resultat.status, 0, journal);
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error|ERROR:/);
    assert.match(journal, /COHÉRENCE RECETTE : [1-9][0-9]* contrôles, 0 échec/);
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
