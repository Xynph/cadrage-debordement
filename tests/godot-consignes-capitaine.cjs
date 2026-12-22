'use strict';
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');

test('Capitaines et consignes de match gardées : Effectif, Composition, Préparation, fenêtre du match (carrière Monde)', { skip: !(process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE) && 'SDK Godot requis' }, () => {
  const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
  assert.ok(godot, 'CD_GODOT_EXECUTABLE requis');
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-consignes-capitaine-'));
  try {
    // CD_CAPITAINES_CAPTURES=<dossier> : captures du vrai écran (affichage réel, pas de --headless ; sous le bureau caché).
    const argv = ['--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.join(__dirname, 'godot-consignes-capitaine.gd')];
    if (!process.env.CD_CAPITAINES_CAPTURES) argv.unshift('--headless');
    const r = spawnSync(godot, argv, {
      cwd: path.resolve(__dirname, '..'), encoding: 'utf8', windowsHide: true, timeout: 420000,
      env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_INTRO: '0', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil },
    });
    const journal = (r.stdout || '') + (r.stderr || '');
    if (r.error) throw new Error(r.error.message + '\n' + journal.slice(-4000));
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-4000));
    const prefixe = 'CONSIGNES_CAPITAINE ';
    const ligne = journal.split('\n').find(l => l.startsWith(prefixe));
    assert.ok(ligne, journal.slice(-4000));
    assert.deepEqual(JSON.parse(ligne.slice(prefixe.length)).failures, [], journal.slice(-4000));
    assert.equal(r.status, 0, journal.slice(-4000));
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
