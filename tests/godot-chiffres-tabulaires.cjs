'use strict';
// Chiffres de largeur fixe : Godot réel, mesure de « 111 » contre « 888 » dans les polices à chiffres et dans une vraie cellule.
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const path = require('node:path');
const { test } = require('node:test');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const racine = path.resolve(__dirname, '..');

test('Chiffres tabulaires : 111 et 888 de même largeur', { skip: !godot && 'SDK Godot requis', timeout: 300000 }, () => {
  const r = spawnSync(godot, ['--headless', '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-chiffres-tabulaires.gd')], {
    cwd: racine, encoding: 'utf8', timeout: 240000, windowsHide: true, env: { ...process.env, CD_GODOT_SELF_TEST: '0' },
  });
  const journal = (r.stdout || '') + (r.stderr || '');
  if (r.error) throw new Error(r.error.message + '\n' + journal.slice(-3000));
  assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-3000));
  const ligne = journal.split('\n').find(l => l.startsWith('CHIFFRES_TAB '));
  assert.ok(ligne, 'rapport Godot\n' + journal.slice(-3000));
  const rapport = JSON.parse(ligne.slice('CHIFFRES_TAB '.length));
  assert.deepEqual(rapport.failures, [], journal.slice(-3000));
  assert.equal(r.status, 0, journal.slice(-3000));
});
