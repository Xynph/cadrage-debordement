'use strict';
// Après-match « Bilan en chiffres » dans le vrai jeu (Godot réel + worker réel, carrière Monde) : tests/godot-apres-match-bilan.gd.
// Données du moteur à l'écran (score, sept barres, notes, fil, ▲▼), vrais clics (levier → son écran, Continuer → retour,
// « Les N notes » → détail, Retour), 2560 / 1920 / 1280 sans défilement ni coupe, Espace valide le résultat.
// CD_APRES_MATCH_BILAN_CAPTURES=<dossier> : rendu fenêtré et captures final-1920.png et final-<largeur>x<hauteur>.png ; ignorée sans SDK.
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const racine = path.resolve(__dirname, '..');

test('Après-match : bilan en chiffres, grand bandeau, vrais clics et trois tailles', { skip: !godot && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent', timeout: 900000 }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-apresmatch-bilan-'));
  try {
    const captures = process.env.CD_APRES_MATCH_BILAN_CAPTURES || '';
    const affichage = captures ? ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--headless'];
    const r = spawnSync(godot, [...affichage, '--audio-driver', 'Dummy', '--max-fps', '120', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-apres-match-bilan.gd')], {
      cwd: racine, encoding: 'utf8', timeout: 840000, windowsHide: true,
      env: { ...process.env, CD_GODOT_SEED: '777', CD_GODOT_SELF_TEST: '0', CD_NODE_EXECUTABLE: process.env.CD_NODE_EXECUTABLE || process.execPath, CD_GODOT_DATA_DIR: profil, CD_APRES_MATCH_BILAN_CAPTURES: captures ? path.resolve(captures) : '' },
    });
    const journal = (r.stdout || '') + (r.stderr || '');
    console.log(journal.split('\n').filter(l => /contrôles|FAIL|APRES_MATCH_BILAN/.test(l)).join('\n'));
    if (r.error) throw new Error(r.error.message + '\n' + journal.slice(-4000));
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-4000));
    assert.equal(r.status, 0, journal.slice(-6000));
    assert.match(journal, /Après-match bilan Godot · \d+ contrôles réussis/);
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
