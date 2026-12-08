'use strict';
// Formation › « Suivi des jeunes » (classement de progression, choix de Léo du 07/12/2026) : sans défilement à
// 1280×720, 1920×1080 et 2560×1440, tri, filtres, cases à cocher, objectif d'un clic pour plusieurs jeunes, détail d'un
// jeune. Godot réel + worker réel, carrière Monde (world-champ).
// Captures : CD_FORMATION_SUIVI_CAPTURES=<dossier> (rendu graphique).
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const racine = path.resolve(__dirname, '..');

test('Suivi des jeunes : classement de progression, objectif groupé en un clic, sans défilement', { skip: !godot && 'SDK Godot requis' }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-formation-suivi-'));
  try {
    const captures = process.env.CD_FORMATION_SUIVI_CAPTURES || '';
    const pilote = process.platform === 'win32' ? [] : ['--display-driver', 'x11'];
    const affichage = captures ? [...pilote, '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--headless'];
    const r = spawnSync(godot, [...affichage, '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-formation-suivi.gd')], {
      cwd: racine, encoding: 'utf8', timeout: 420000,
      env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil, CD_FORMATION_SUIVI_CAPTURES: captures ? path.resolve(captures) : '' },
    });
    const journal = (r.stdout || '') + (r.stderr || '');
    if (r.error) throw new Error(r.error.message + '\n' + journal.slice(-4000));
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-4000));
    const ligne = journal.split('\n').find(l => l.startsWith('FORMATION_SUIVI '));
    assert.ok(ligne, 'rapport Godot\n' + journal.slice(-4000));
    const rapport = JSON.parse(ligne.slice('FORMATION_SUIVI '.length));
    assert.deepEqual(rapport.failures, [], journal.slice(-3000));
    assert.equal(r.status, 0, journal.slice(-3000));
    console.log(journal.split('\n').filter(l => /^(LOT|FORMATION_SUIVI) /.test(l)).join('\n'));
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
