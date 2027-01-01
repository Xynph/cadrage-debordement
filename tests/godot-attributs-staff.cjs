'use strict';
// Attributs du staff à l'écran : grille fixe, rôle en surbrillance, comparaison, tableau des candidats, trois tailles.
// Carrière créée comme par le jeu (HISTORIQUE=0) : les attributs n'existent pas dans les carrières du harnais historique.
// Captures : CD_ATTRIBUTS_CAPTURES=<dossier>.
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const racine = path.resolve(__dirname, '..');

test('Attributs du staff : grille fixe, rôle choisi, candidats, trois tailles', { skip: !godot && 'SDK Godot requis' }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-attributs-'));
  try {
    const captures = process.env.CD_ATTRIBUTS_CAPTURES || '';
    const affichage = captures ? ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--headless', '--fixed-fps', '60'];
    const r = spawnSync(godot, [...affichage, '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-attributs-staff.gd')], {
      cwd: racine, encoding: 'utf8', timeout: 900000,
      env: { ...process.env, CD_HARNAIS_FEUILLE_HISTORIQUE: '0', CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil, CD_ATTRIBUTS_CAPTURES: captures ? path.resolve(captures) : '' },
    });
    const journal = (r.stdout || '') + (r.stderr || '');
    if (r.error) throw new Error(r.error.message + '\n' + journal.slice(-4000));
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-4000));
    const ligne = journal.split('\n').find(l => l.startsWith('ATTRIBUTS '));
    console.log(journal.split('\n').filter(l => /^(ATTRIBUTS) /.test(l)).join('\n'));
    assert.ok(ligne, 'rapport Godot\n' + journal.slice(-4000));
    const rapport = JSON.parse(ligne.slice('ATTRIBUTS '.length));
    assert.deepEqual(rapport.failures, [], `${rapport.failures.length} échecs :\n` + rapport.failures.join('\n'));
    assert.equal(r.status, 0, journal.slice(-3000));
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
