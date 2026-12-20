'use strict';
// Fenêtres douces : durées, interruption et mouvement réduit (Godot réel).
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const path = require('node:path');
const { test } = require('node:test');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const racine = path.resolve(__dirname, '..');

test('Fenêtres douces : 140 ms à l’entrée, 70 ms à la sortie, interruptibles, 0 ms en mouvement réduit', { skip: !godot && 'SDK Godot requis', timeout: 300000 }, () => {
  const r = spawnSync(godot, ['--headless', '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-fenetre-douce.gd')], {
    cwd: racine, encoding: 'utf8', timeout: 240000, windowsHide: true, env: { ...process.env, CD_GODOT_SELF_TEST: '0' },
  });
  const journal = (r.stdout || '') + (r.stderr || '');
  if (r.error) throw new Error(r.error.message + '\n' + journal.slice(-3000));
  assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-3000));
  const ligne = journal.split('\n').find(l => l.startsWith('FENETRE_DOUCE '));
  assert.ok(ligne, 'rapport Godot\n' + journal.slice(-3000));
  const rapport = JSON.parse(ligne.slice('FENETRE_DOUCE '.length));
  assert.deepEqual(rapport.failures, [], journal.slice(-3000));
  assert.equal(r.status, 0, journal.slice(-3000));
});
