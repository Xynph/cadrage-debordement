'use strict';
// Trois retouches d'écran, carrière Monde (Godot réel + worker réel) à 1280 × 720 : mission de recrutement non envoyée
// deux fois, réponse depuis la file « À faire » qui y reste, liste des absents du Club (8 lignes puis défilement).

const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');

test('Mission en double, file « À faire » et absents du Club en carrière Monde', { skip: !(process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE) && 'SDK Godot requis' }, () => {
  const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-ecrans-choix-'));
  try {
    const result = spawnSync(godot, [
      '--headless', '--audio-driver', 'Dummy', '--path', 'native/godot',
      '--script', path.join(__dirname, 'godot-ecrans-choix-robustesse.gd'),
    ], {
      cwd: path.resolve(__dirname, '..'), encoding: 'utf8', windowsHide: true, timeout: 300000,
      env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_INTRO: '0', CD_GODOT_GUIDE_MODULE_TEST: '0',
        CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil, CD_GODOT_SEED: '3', CD_ECRANS_CHOIX_CAPTURES: '' },
    });
    const journal = (result.stdout || '') + (result.stderr || '');
    if (result.error) throw new Error(result.error.message + '\n' + journal);
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error|ERROR:/, journal);
    const marqueur = 'ECRANS_CHOIX_ROBUSTESSE ';
    const ligne = journal.split('\n').find(line => line.startsWith(marqueur));
    assert.ok(ligne, journal);
    assert.deepEqual(JSON.parse(ligne.slice(marqueur.length)).failures, [], journal);
    assert.equal(result.status, 0, journal);
  } finally {
    fs.rmSync(profil, { recursive: true, force: true });
  }
});
