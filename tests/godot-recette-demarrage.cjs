'use strict';
// Recette de démarrage (28/11/2026) : la même autovérification que la recette de l'EXE Windows (mode « fresh »,
// CD_GODOT_SELF_TEST=1, qa_runner.gd) lancée sous Linux, en version de débogage. Toute ligne « ERROR: » ou
// « SCRIPT ERROR: » du jeu fait échouer la suite, avec la pile GDScript que la version finale Windows n'imprime pas
// (« Lambda capture at index 0 was freed » ne s'y voyait qu'en archive).
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const racine = path.resolve(__dirname, '..');

test('Recette de démarrage : autovérification du jeu sans erreur Godot', { skip: !godot && 'SDK Godot requis' }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-recette-demarrage-'));
  try {
    const r = spawnSync(godot, ['--headless', '--audio-driver', 'Dummy', '--max-fps', '120', '--path', 'native/godot'], {
      cwd: racine, encoding: 'utf8', timeout: 1380000, maxBuffer: 256 * 1024 * 1024,
      env: { ...process.env, CD_GODOT_SELF_TEST: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil,
        CD_GODOT_QA_CAPTURES: path.join(profil, 'captures'), CD_GODOT_FRESH_REPORT: path.join(profil, 'fresh-report.json'),
        CD_GODOT_SEED: '13', QA_RESOLUTION: '2560x1440' },
    });
    const journal = (r.stdout || '') + (r.stderr || '');
    if (r.error) throw new Error(r.error.message + '\n' + journal.slice(-12000));
    const lignes = journal.split('\n'), erreurs = [];
    lignes.forEach((l, i) => { if (/^(?:\x1b\[[0-9;]*m)*(?:SCRIPT ERROR:|ERROR:)|Parse Error:/.test(l)) erreurs.push(lignes.slice(i, i + 16).join('\n')); });
    assert.deepEqual(erreurs.slice(0, 5), [], 'erreurs du jeu au démarrage (même motif que la recette Windows)');
    assert.equal(r.status, 0, journal.slice(-3000));
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
