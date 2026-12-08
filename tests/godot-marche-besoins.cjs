'use strict';
// Marché entre clubs, variante C « Par besoin de poste » (choix de Léo du 08/12/2026) : « Nos postes » (besoin calculé sur
// l'effectif, Numéro 8 en 3e ligne), sections du poste choisi (dans le budget, pré-contrat, hors budget et indisponibles
// repliés), règles du moteur sur les boutons, ☆ suivre (commande interclub_follow) et comparer depuis la liste, « transferts »
// jamais « mutations », page sans défilement. Godot réel + worker réel, carrière Monde jetable.
// Captures : CD_MARCHE_CAPTURES=<dossier> (rendu fenêtré) et CD_MARCHE_RESOLUTIONS=1280,1920,2560 (une exécution chacune).
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const racine = path.resolve(__dirname, '..');
const captures = process.env.CD_MARCHE_CAPTURES || '';
const tailles = (process.env.CD_MARCHE_RESOLUTIONS || '1280').split(',');
const HAUTEURS = { 1280: 720, 1920: 1080, 2560: 1440 };

for (const taille of tailles) {
  test('Marché entre clubs par besoin de poste · ' + taille, { skip: !godot && 'SDK Godot requis' }, () => {
    const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-perso-marche-besoins-'));
    try {
      const affichage = captures ? ['--display-driver', process.platform === 'win32' ? 'windows' : 'x11', '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', `${taille}x${HAUTEURS[taille] || 720}`] : ['--headless'];
      const r = spawnSync(godot, [...affichage, '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-marche-besoins.gd')], {
        cwd: racine, encoding: 'utf8', timeout: 420000,
        env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil, CD_MARCHE_CAPTURES: captures ? path.resolve(captures) : '', CD_MARCHE_RESOLUTION: taille },
      });
      const journal = (r.stdout || '') + (r.stderr || '');
      if (r.error) throw new Error(r.error.message + '\n' + journal.slice(-4000));
      assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-4000));
      const ligne = journal.split('\n').find(l => l.startsWith('MARCHE_BESOINS '));
      assert.ok(ligne, 'rapport Godot\n' + journal.slice(-4000));
      const rapport = JSON.parse(ligne.slice('MARCHE_BESOINS '.length));
      console.log('Marché par besoin de poste (Godot ' + taille + ') : ' + rapport.checks + ' contrôles');
      assert.deepEqual(rapport.failures, [], journal.slice(-3000));
      assert.ok(rapport.checks >= 60, 'contrôles : ' + rapport.checks);
      assert.equal(r.status, 0, journal.slice(-3000));
    } finally { fs.rmSync(profil, { recursive: true, force: true }); }
  });
}
