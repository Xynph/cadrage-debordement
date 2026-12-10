'use strict';
// Club › Staff › Responsabilités : chaque ligne se confie et se reprend d'un clic, la liste tient à 1280, 1920 et 2560,
// « Tout reprendre » rend la main et la barre « Qui mène le match ? » mène à l'onglet. Exécution native Godot, ignorée
// sans SDK. Captures (hors CI) : CD_RESP_CAPTURES=<dossier> sous un affichage réel.
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const racine = path.resolve(__dirname, '..');

test('Responsabilités du staff : lignes, filtre, reprise et lien depuis la préparation', { skip: !godot && 'SDK Godot requis', timeout: 900000 }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-responsabilites-'));
  try {
    const captures = process.env.CD_RESP_CAPTURES || '';
    const affichage = captures ? ['--rendering-driver', 'opengl3', '--windowed'] : ['--headless'];
    const r = spawnSync(godot, [...affichage, '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-responsabilites.gd')], {
      cwd: racine, windowsHide: true, encoding: 'utf8', timeout: 840000,
      env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil, CD_RESP_CAPTURES: captures ? path.resolve(captures) : '' },
    });
    const journal = (r.stdout || '') + (r.stderr || '');
    if (r.error) throw new Error(r.error.message + '\n' + journal.slice(-4000));
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-4000));
    const ligne = journal.split('\n').find(l => l.startsWith('RESPONSABILITES '));
    assert.ok(ligne, 'rapport Godot\n' + journal.slice(-4000));
    const rapport = JSON.parse(ligne.slice('RESPONSABILITES '.length));
    console.log('Contrôles : ' + rapport.checks);
    assert.deepEqual(rapport.failures, [], journal.slice(-3000));
    assert.equal(r.status, 0, journal.slice(-3000));
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
