'use strict';
// Écrans de transfert « un écran par offre » (décision de Léo du 29/11/2026) : liste des affaires, dossier → « Faire une offre » →
// A1 (cinq paliers cliquables), clic sur un palier → A2 (réponse du club) ou A3, fil des échanges, Revoir l'offre, abandon, retours.
// Godot réel + worker réel, carrière Monde jetable, vitesse maximale. Captures : CD_TRANSFERTS_CAPTURES=<dossier>
// (rendu fenêtré ; CD_TRANSFERTS_RESOLUTIONS=1280,1920 pour plusieurs tailles, une exécution chacune).
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const racine = path.resolve(__dirname, '..');
const captures = process.env.CD_TRANSFERTS_CAPTURES || '';
const tailles = captures ? (process.env.CD_TRANSFERTS_RESOLUTIONS || '1920').split(',') : [''];
const HAUTEURS = { 1280: 720, 1920: 1080, 2560: 1440 };

for (const taille of tailles) {
  test('Écrans de transfert : liste, offre au club, réponse du club, fil, retours' + (taille ? ' · ' + taille : ''), { skip: !godot && 'SDK Godot requis' }, () => {
    const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-transferts-ecrans-'));
    try {
      const affichage = captures ? ['--display-driver', process.platform === 'win32' ? 'windows' : 'x11', '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', `${taille}x${HAUTEURS[taille] || 1080}`] : ['--headless'];
      const r = spawnSync(godot, [...affichage, '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-transferts-ecrans.gd')], {
        cwd: racine, encoding: 'utf8', timeout: 420000,
        env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil, CD_TRANSFERTS_CAPTURES: captures ? path.resolve(captures) : '', CD_TRANSFERTS_RESOLUTION: taille },
      });
      const journal = (r.stdout || '') + (r.stderr || '');
      if (r.error) throw new Error(r.error.message + '\n' + journal.slice(-4000));
      assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-4000));
      const ligne = journal.split('\n').find(l => l.startsWith('TRANSFERTS_ECRANS '));
      assert.ok(ligne, 'rapport Godot\n' + journal.slice(-4000));
      const rapport = JSON.parse(ligne.slice('TRANSFERTS_ECRANS '.length));
      assert.deepEqual(rapport.failures, [], journal.slice(-3000));
      assert.equal(r.status, 0, journal.slice(-3000));
    } finally { fs.rmSync(profil, { recursive: true, force: true }); }
  });
}
