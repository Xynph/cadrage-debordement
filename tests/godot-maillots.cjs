'use strict';
// Maillots d'un club créé (ui/maillot.gd) : toutes les valeurs se dessinent, clubs existants inchangés, tenue choisie au
// terrain 2D ; onglet « Ton club · Maillots » à 1280, 1920 et 2560 sans défilement, clics réels.
// Captures : CD_MAILLOTS_CAPTURES=<dossier> (+ CD_MAILLOTS_TAILLE=1920x1080|2560x1440).
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const racine = path.resolve(__dirname, '..');

test('Maillots du club créé : dessin, clubs existants intacts, terrain 2D, écran sans défilement', { skip: !godot && 'SDK Godot requis' }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-maillots-'));
  try {
    const captures = process.env.CD_MAILLOTS_CAPTURES || '';
    const taille = process.env.CD_MAILLOTS_TAILLE || '1280x720';
    const affichage = captures ? ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', taille] : ['--headless'];
    const r = spawnSync(godot, [...affichage, '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-maillots.gd')], {
      cwd: racine, encoding: 'utf8', timeout: 600000,
      env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil, CD_MAILLOTS_CAPTURES: captures ? path.resolve(captures) : '', CD_MAILLOTS_TAILLE: taille },
    });
    const journal = (r.stdout || '') + (r.stderr || '');
    if (process.env.CD_MAILLOTS_JOURNAL) fs.writeFileSync(process.env.CD_MAILLOTS_JOURNAL, journal);
    if (r.error) throw new Error(r.error.message + '\n' + journal.slice(-4000));
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-4000));
    const ligne = cle => {
      const l = journal.split('\n').find(x => x.startsWith(cle + ' '));
      assert.ok(l, 'rapport Godot ' + cle + '\n' + journal.slice(-4000));
      return JSON.parse(l.slice(cle.length + 1));
    };
    const rapport = ligne('MAILLOTS');
    assert.deepEqual(rapport.failures, [], `${rapport.failures.length} échecs sur ${rapport.checks} :\n` + rapport.failures.join('\n'));
    assert.equal(r.status, 0, journal.slice(-3000));
    // Les maillots choisis à l'écran passent le contrôle du moteur (quand le moteur « club créé » est là).
    const moteur = process.env.CD_CLUB_MOTEUR || path.join(racine, 'native/engine/club-cree.cjs');
    if (fs.existsSync(moteur)) {
      const { champ, clubs } = ligne('CLUB_CREE');
      assert.doesNotThrow(() => require(path.resolve(moteur)).nouveau(champ, champ.clubId, clubs));
    }
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
