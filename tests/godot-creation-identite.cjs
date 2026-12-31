'use strict';
// Création de carrière, écrans « Identité », « Visage », « Ton passé », « Ta fiche » et page « Surnom et tenue » : 8 visages par genre et tranche d'âge,
// aucun visage hors catégorie choisi, âge borné, tenue à 1280/1920/2560, identité enregistrée et visage à l'organigramme.
// Captures : CD_CREATION_IDENTITE_CAPTURES=<dossier>.
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const racine = path.resolve(__dirname, '..');

test('Création, quatre écrans Identité, Visage, Ton passé, Ta fiche : visages par genre et âge, fiche, identité dans la carrière', { skip: !godot && 'SDK Godot requis' }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-creation-identite-'));
  try {
    const captures = process.env.CD_CREATION_IDENTITE_CAPTURES || '';
    const affichage = captures ? ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--headless', '--fixed-fps', '60'];
    const r = spawnSync(godot, [...affichage, '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-creation-identite.gd')], {
      cwd: racine, encoding: 'utf8', timeout: 900000,
      env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil, CD_CREATION_IDENTITE_CAPTURES: captures ? path.resolve(captures) : '' },
    });
    const journal = (r.stdout || '') + (r.stderr || '');
    console.log(journal.split('\n').filter(l => l.startsWith('CREATION_CATEGORIE ')).join('\n'));
    if (process.env.CD_CREATION_IDENTITE_JOURNAL) fs.writeFileSync(process.env.CD_CREATION_IDENTITE_JOURNAL, journal);
    if (r.error) throw new Error(r.error.message + '\n' + journal.slice(-4000));
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-4000));
    const ligne = journal.split('\n').find(l => l.startsWith('CREATION_IDENTITE '));
    assert.ok(ligne, 'rapport Godot\n' + journal.slice(-4000));
    const rapport = JSON.parse(ligne.slice('CREATION_IDENTITE '.length));
    assert.deepEqual(rapport.failures, [], `${rapport.failures.length} échecs :\n` + rapport.failures.join('\n'));
    assert.equal(r.status, 0, journal.slice(-3000));
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
