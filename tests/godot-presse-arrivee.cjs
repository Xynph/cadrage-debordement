'use strict';
// Premier jour d'une carrière neuve (audit « débutant » du 28/12/2026) : Godot réel + worker réel, carrière Monde.
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const racine = path.resolve(__dirname, '..');

test('Premier jour : rien ne se saute tant qu’une réponse est attendue', { skip: !godot && 'SDK Godot requis' }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-debut-'));
  try {
    const r = spawnSync(godot, ['--headless', '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-presse-arrivee.gd')], {
      cwd: racine, encoding: 'utf8', timeout: 540000, maxBuffer: 1 << 26,
      env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil, CD_GODOT_SEED: '3', CD_HARNAIS_COURRIER_LU: '0', CD_HARNAIS_FEUILLE_HISTORIQUE: '0', CD_HARNAIS_PRESSE_ARRIVEE: '1' },
    });
    const journal = (r.stdout || '') + (r.stderr || '');
    console.log(journal.slice(-12000));
    if (r.error) throw new Error(r.error.message);
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/);
    const ligne = journal.split('\n').find(l => l.startsWith('PRESSE_ARRIVEE '));
    assert.ok(ligne, 'rapport Godot');
    assert.deepEqual(JSON.parse(ligne.slice('PRESSE_ARRIVEE '.length)).failures, []);
    assert.equal(r.status, 0);
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
