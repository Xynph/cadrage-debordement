'use strict';
// Blason d'un club créé (ui/blason.gd) : toutes les valeurs se dessinent, clubs existants inchangés ; écran « Ton club ·
// Blason » à 1280, 1920 et 2560 sans défilement, clics réels. Captures : CD_BLASON_CAPTURES=<dossier>
// (+ CD_BLASON_TAILLE=1920x1080|2560x1440).
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const racine = path.resolve(__dirname, '..');

test('Blason du club créé : dessin, clubs existants intacts, écran sans défilement', { skip: !godot && 'SDK Godot requis' }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-blason-'));
  try {
    const captures = process.env.CD_BLASON_CAPTURES || '';
    const taille = process.env.CD_BLASON_TAILLE || '1280x720';
    const affichage = captures ? ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', taille] : ['--headless'];
    const r = spawnSync(godot, [...affichage, '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-blason.gd')], {
      cwd: racine, encoding: 'utf8', timeout: 600000,
      env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil, CD_BLASON_CAPTURES: captures ? path.resolve(captures) : '', CD_BLASON_TAILLE: taille },
    });
    const journal = (r.stdout || '') + (r.stderr || '');
    if (process.env.CD_BLASON_JOURNAL) fs.writeFileSync(process.env.CD_BLASON_JOURNAL, journal);
    if (r.error) throw new Error(r.error.message + '\n' + journal.slice(-4000));
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-4000));
    const ligne = journal.split('\n').find(l => l.startsWith('BLASON '));
    assert.ok(ligne, 'rapport Godot\n' + journal.slice(-4000));
    const rapport = JSON.parse(ligne.slice('BLASON '.length));
    assert.deepEqual(rapport.failures, [], `${rapport.failures.length} échecs sur ${rapport.checks} :\n` + rapport.failures.join('\n'));
    assert.equal(r.status, 0, journal.slice(-3000));
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
