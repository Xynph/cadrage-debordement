'use strict';
// Pastille de cap (Effectif, Développement, fiche) et « Ce qui a bougé » (Bureau) dans le vrai Godot : voir godot-pastille-cap.gd.
// CD_PC_CAPTURES=<dossier> : captures du vrai écran (affichage réel, pas de --headless). CD_PC_TAILLES=1080,720 : tailles à passer.
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');

const godot = process.env.CD_GODOT_EXECUTABLE;
const depot = path.resolve(__dirname, '..');

for (const graine of (process.env.CD_GRAINES || '1,2,3,4,5,6,7,8,9,10,11,12').split(',').map(Number)) test('Pastille de cap et « Ce qui a bougé » graine ' + graine, {
  skip: !godot && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent', timeout: 900000,
}, () => {
  const dossier = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-godot-pastille-cap-'));
  try {
    const argv = ['--audio-driver', 'Dummy', '--max-fps', '0', '--log-file', path.join(dossier, 'godot.log'),
      '--path', path.join(depot, 'native/godot'), '--script', path.join(__dirname, 'godot-pastille-cap.gd')];
    if (!process.env.CD_PC_CAPTURES) argv.unshift('--headless');
    const resultat = spawnSync(godot, argv, {
      cwd: depot, encoding: 'utf8', windowsHide: true, timeout: 420000,
      env: { ...process.env, CD_GODOT_SEED: String(graine), ...(process.env.CD_PC_CAPTURES ? { CD_PC_CAPTURES: path.join(process.env.CD_PC_CAPTURES, 'g' + graine) } : {}), CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_INTRO: '0', CD_GODOT_DATA_DIR: dossier },
    });
    const journal = (resultat.stdout || '') + (resultat.stderr || '');
    if (resultat.error) { console.log(journal.slice(-3000)); throw resultat.error; }
    console.log(journal.split('\n').filter(l => /FAIL|PASTILLE CAP/.test(l)).join('\n'));
    console.log('GRAINE ' + graine);
    assert.equal(resultat.status, 0, journal.slice(-6000));
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/);
    assert.match(journal, /PASTILLE CAP : 0 échec\(s\)/, journal.slice(-6000));
  } finally {
    fs.rmSync(dossier, { recursive: true, force: true });
  }
});
