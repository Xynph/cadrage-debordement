'use strict';
// Maillots à motifs des joueurs 3D (lot 7 de « Créer mon club ») : clubs existants inchangés, corps des gabarits
// avec la position de repos par sommet, même tenue qu'au terrain 2D, motif et couleurs du club créé au match et au vestiaire.
// Captures et mesure GPU : CD_MAILLOTS3D_CAPTURES=<dossier> (rendu graphique, bureau caché via temp/godot-slot.ps1).
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const racine = path.resolve(__dirname, '..');

test('Maillots 3D : shader du motif branché sur le seul club créé (source)', () => {
  const v5 = fs.readFileSync(path.join(racine, 'native/godot/match_joueur_v5.gd'), 'utf8');
  assert.ok(v5.includes('if kit.get("jeu") is Dictionary and not (kit.jeu as Dictionary).is_empty() and _habiller_motif(model, kit)'));
  assert.match(fs.readFileSync(path.join(racine, 'native/godot/shaders/maillot_motif.gdshader'), 'utf8'), /repos = CUSTOM0;/);
  const vue = fs.readFileSync(path.join(racine, 'native/godot/match_view.gd'), 'utf8');
  assert.ok(vue.includes('Kit.resolve(_team_colors) if _equipes.is_empty()'));
});

test('Maillots 3D du club créé : clubs existants intacts, tenue du 2D, motif au match et au vestiaire', { skip: !godot && 'SDK Godot requis' }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-maillots3d-'));
  try {
    const captures = process.env.CD_MAILLOTS3D_CAPTURES || '';
    const affichage = captures ? ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1280x720'] : ['--headless'];
    const r = spawnSync(godot, [...affichage, '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-maillots-3d.gd')], {
      cwd: racine, encoding: 'utf8', timeout: 600000, windowsHide: true,
      env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil, CD_MAILLOTS3D_CAPTURES: captures ? path.resolve(captures) : '' },
    });
    const journal = (r.stdout || '') + (r.stderr || '');
    if (process.env.CD_MAILLOTS3D_JOURNAL) fs.writeFileSync(process.env.CD_MAILLOTS3D_JOURNAL, journal);
    if (r.error) throw new Error(r.error.message + '\n' + journal.slice(-4000));
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error|SHADER ERROR/, journal.slice(-4000));
    const ligne = journal.split('\n').find(x => x.startsWith('MAILLOTS_3D '));
    assert.ok(ligne, 'rapport Godot\n' + journal.slice(-4000));
    const rapport = JSON.parse(ligne.slice('MAILLOTS_3D '.length));
    assert.deepEqual(rapport.failures, [], `${rapport.failures.length} échecs sur ${rapport.checks} :\n` + rapport.failures.join('\n'));
    assert.equal(r.status, 0, journal.slice(-3000));
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
