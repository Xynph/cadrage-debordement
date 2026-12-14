'use strict';
// Effectif et Statistiques, recherches gardées : filtres et vues gardés d'un clic, rappelés d'un clic, supprimés, retrouvés après
// fermeture du jeu (deux lancements du vrai Godot sur le même profil). Carrière Monde.
// Captures : CD_RECHERCHES_CAPTURES=<dossier> (hors --headless), à 1280 et 1920.
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const racine = path.resolve(__dirname, '..');

test('Recherches gardées, Effectif et Statistiques : garder, rappeler, supprimer, retrouver après fermeture', { skip: !godot && 'SDK Godot requis', timeout: 900000 }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-recherches-listes-'));
  try {
    const captures = process.env.CD_RECHERCHES_CAPTURES ? path.resolve(process.env.CD_RECHERCHES_CAPTURES) : '';
    for (const partie of ['garder', 'relancer']) {
      const affichage = captures ? ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--headless'];
      const r = spawnSync(godot, [...affichage, '--audio-driver', 'Dummy', '--max-fps', '120', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-recherches-gardees-listes.gd')], {
        cwd: racine, encoding: 'utf8', timeout: 420000, windowsHide: true,
        env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil, CD_RECHERCHES_CAPTURES: captures, CD_RECHERCHES_PARTIE: partie },
      });
      const journal = (r.stdout || '') + (r.stderr || '');
      if (r.error) throw new Error(r.error.message + '\n' + journal.slice(-4000));
      assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-4000));
      const ligne = journal.split('\n').find(l => l.startsWith('RECHERCHES_LISTES '));
      assert.ok(ligne, partie + ' : rapport Godot\n' + journal.slice(-4000));
      const rapport = JSON.parse(ligne.slice('RECHERCHES_LISTES '.length));
      console.log(partie, rapport.checks, 'contrôles');
      assert.deepEqual(rapport.failures, [], journal.slice(-3000));
      assert.equal(r.status, 0, journal.slice(-3000));
    }
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
