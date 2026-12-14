'use strict';
// Marché entre clubs après un accord conclu (défaut du 11/12/2026) : la ligne du joueur porte le mot « Accord », sans
// bulle ni action, et « Faire une offre » reste grisé. Godot réel + worker réel, carrière Monde jetable.
// Captures : CD_ACCORD_CAPTURES=<dossier> (rendu fenêtré), CD_ACCORD_RESOLUTIONS=1280,2560, CD_ACCORD_PREFIXE=avant-|apres-.
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const racine = path.resolve(__dirname, '..');
const captures = process.env.CD_ACCORD_CAPTURES || '';
const tailles = (process.env.CD_ACCORD_RESOLUTIONS || '1280').split(',');
const HAUTEURS = { 1280: 720, 1920: 1080, 2560: 1440 };

for (const taille of tailles) {
  test('Entre clubs : « Accord » sur la ligne d’un accord conclu · ' + taille, { skip: !godot && 'SDK Godot requis' }, () => {
    const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-perso-entre-clubs-accord-'));
    try {
      const affichage = captures ? ['--display-driver', process.platform === 'win32' ? 'windows' : 'x11', '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', `${taille}x${HAUTEURS[taille] || 720}`] : ['--headless'];
      const r = spawnSync(godot, [...affichage, '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-entre-clubs-accord.gd')], {
        cwd: racine, encoding: 'utf8', timeout: 420000,
        env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil, CD_ACCORD_CAPTURES: captures ? path.resolve(captures) : '', CD_ACCORD_RESOLUTION: taille },
      });
      const journal = (r.stdout || '') + (r.stderr || '');
      if (r.error) throw new Error(r.error.message + '\n' + journal.slice(-4000));
      assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-4000));
      const ligne = journal.split('\n').find(l => l.startsWith('ENTRE_CLUBS_ACCORD '));
      assert.ok(ligne, 'rapport Godot\n' + journal.slice(-4000));
      const rapport = JSON.parse(ligne.slice('ENTRE_CLUBS_ACCORD '.length));
      assert.deepEqual(rapport.failures, [], journal.slice(-3000));
      assert.ok(rapport.checks >= 8, 'contrôles : ' + rapport.checks);
      assert.equal(r.status, 0, journal.slice(-3000));
    } finally { fs.rmSync(profil, { recursive: true, force: true }); }
  });
}
