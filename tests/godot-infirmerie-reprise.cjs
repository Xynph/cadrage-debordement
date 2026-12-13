'use strict';
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');

const godot = process.env.CD_GODOT_EXECUTABLE;
const depot = path.resolve(__dirname, '..');

test('Infirmerie Monde : un clic décide la reprise et permet de clore le rendez-vous', {
  skip: !godot && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent', timeout: 900000,
}, () => {
  const dossier = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-godot-infirmerie-reprise-'));
  try {
    // Le moteur de préparation libère sa mémoire avant le démarrage du vrai jeu.
    const preparation = spawnSync(process.execPath, [
      path.join(__dirname, 'infirmerie-decision-reprise.cjs'), '--prepare-godot', dossier,
    ], { cwd: depot, encoding: 'utf8', windowsHide: true, timeout: 300000 });
    if (preparation.error) throw preparation.error;
    assert.equal(preparation.status, 0, preparation.stdout + preparation.stderr);

    const resultat = spawnSync(godot, [
      '--headless', '--audio-driver', 'Dummy', '--fixed-fps', '60', '--max-fps', '0',
      '--log-file', path.join(dossier, 'godot.log'), '--path', path.join(depot, 'native/godot'),
      '--script', path.join(__dirname, 'godot-infirmerie-reprise.gd'),
    ], {
      cwd: depot, encoding: 'utf8', windowsHide: true, timeout: 580000,
      env: {
        ...process.env, CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_SELF_TEST: '0',
        CD_GODOT_GUIDE_MODULE_TEST: '1', CD_GODOT_SEED: '827381', CD_GODOT_DATA_DIR: dossier,
      },
    });
    if (resultat.error) throw resultat.error;
    const journal = (resultat.stdout || '') + (resultat.stderr || '');
    assert.equal(resultat.status, 0, journal.slice(-6000));
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/);
    const bilan = journal.match(/Infirmerie reprise Godot · \d+ contrôles réussis/);
    assert.ok(bilan, journal.slice(-6000));
    console.log(bilan[0]);
  } finally {
    fs.rmSync(dossier, { recursive: true, force: true });
  }
});
