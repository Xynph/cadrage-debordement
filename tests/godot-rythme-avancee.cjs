'use strict';
// Rythme d'avancée de « Continuer » (Express / Équilibré / Complet) : Godot réel + worker réel, carrière Monde.
// Préférence, payload d'avance, courrier non lu, trois écrans de Réglages (tests/godot-rythme-avancee.gd).
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const racine = path.resolve(__dirname, '..');

test('Rythme d’avancée : préférence, avance, courrier et trois écrans de Réglages', { skip: !godot && 'SDK Godot requis' }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-rythme-'));
  const prefs = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-rythme-prefs-'));
  try {
    const r = spawnSync(godot, ['--headless', '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-rythme-avancee.gd')], {
      cwd: racine, encoding: 'utf8', timeout: 540000, maxBuffer: 1 << 26,
      env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil, CD_RYTHME_DIR: prefs, CD_GODOT_SEED: '3', CD_HARNAIS_COURRIER_LU: '0' },
    });
    const journal = (r.stdout || '') + (r.stderr || '');
    if (r.error) throw new Error(r.error.message + '\n' + journal.slice(-4000));
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-4000));
    const ligne = journal.split('\n').find(l => l.startsWith('RYTHME '));
    assert.ok(ligne, 'rapport Godot\n' + journal.slice(-4000));
    assert.deepEqual(JSON.parse(ligne.slice('RYTHME '.length)).failures, [], journal.slice(-3000));
    assert.equal(r.status, 0, journal.slice(-3000));
  } finally {
    fs.rmSync(profil, { recursive: true, force: true });
    fs.rmSync(prefs, { recursive: true, force: true });
  }
});
