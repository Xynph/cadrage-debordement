'use strict';
// Personnalisation « Deux affiches pleine hauteur » : sans défilement aux trois tailles, un clic sur l'affiche agit.
// Godot réel + worker réel, Monde (world-champ). CD_PACKS_CAPTURES=<dossier> : captures du vrai jeu.
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const racine = path.resolve(__dirname, '..');

test('Personnalisation : deux affiches, aux trois tailles', { skip: !godot && 'SDK Godot requis' }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-packs-affiches-'));
  try {
    const captures = process.env.CD_PACKS_CAPTURES || '';
    const affichage = captures ? ['--display-driver', process.platform === 'win32' ? 'windows' : 'x11', '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--headless'];
    const r = spawnSync(godot, [...affichage, '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-personnalisation-affiches.gd')], {
      cwd: racine, encoding: 'utf8', timeout: 280000,
      env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_NODE_EXECUTABLE: process.env.CD_NODE_EXECUTABLE || process.execPath, CD_GODOT_DATA_DIR: profil, CD_PACKS_CAPTURES: captures ? path.resolve(captures) : '' },
    });
    const journal = (r.stdout || '') + (r.stderr || '');
    if (r.error) throw new Error(r.error.message + '\n' + journal.slice(-4000));
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-4000));
    const ligne = journal.split('\n').find(l => l.startsWith('PERSONNALISATION '));
    assert.ok(ligne, 'rapport Godot\n' + journal.slice(-4000));
    const rapport = JSON.parse(ligne.slice('PERSONNALISATION '.length));
    assert.deepEqual(rapport.failures, [], journal.slice(-4000));
    assert.equal(r.status, 0, journal.slice(-3000));
    if (captures) for (const nom of ['packs-1280', 'packs-1920', 'packs-2560']) assert.ok(rapport.captures.includes(nom), nom);
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
