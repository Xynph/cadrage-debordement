'use strict';
// Création de carrière, première carrière à 1280×720 (Monde) : panneau du club sans défilement pour tous les clubs, défis de départ
// sur un rang (« ou … » au besoin sur un second), Gabi entier ; défis choisis aux 5 tailles ; étape 2 sans défilement ni championnat coupé pour les 3 départs, toutes divisions.
// Captures : CD_CREATION_TENUE_CAPTURES=<dossier> (+ CD_CREATION_TENUE_TAILLE=1920x1080|2560x1440).
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const racine = path.resolve(__dirname, '..');

test('Création, première carrière à 1280×720 : panneau et options sans défilement', { skip: !godot && 'SDK Godot requis' }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-creation-tenue-'));
  try {
    const captures = process.env.CD_CREATION_TENUE_CAPTURES || '';
    const taille = process.env.CD_CREATION_TENUE_TAILLE || '1280x720';
    const affichage = captures ? ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', taille] : ['--headless', '--fixed-fps', '60'];
    const r = spawnSync(godot, [...affichage, '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-creation-tenue.gd')], {
      cwd: racine, encoding: 'utf8', timeout: 900000,
      env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil, CD_CREATION_TENUE_CAPTURES: captures ? path.resolve(captures) : '', CD_CREATION_TENUE_TAILLE: taille },
    });
    const journal = (r.stdout || '') + (r.stderr || '');
    if (process.env.CD_CREATION_TENUE_JOURNAL) fs.writeFileSync(process.env.CD_CREATION_TENUE_JOURNAL, journal);
    if (r.error) throw new Error(r.error.message + '\n' + journal.slice(-4000));
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-4000));
    const ligne = journal.split('\n').find(l => l.startsWith('CREATION_TENUE '));
    assert.ok(ligne, 'rapport Godot\n' + journal.slice(-4000));
    const rapport = JSON.parse(ligne.slice('CREATION_TENUE '.length));
    assert.deepEqual(rapport.failures, [], `${rapport.failures.length} échecs (${rapport.divisions} divisions, ${rapport.clubs} clubs) :\n` + rapport.failures.join('\n'));
    assert.equal(r.status, 0, journal.slice(-3000));
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
