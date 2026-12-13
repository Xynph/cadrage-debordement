'use strict';
// Compétitions › Rivalités, « Tableau des duels » (maquette A du 08/12/2026), vrai Godot et vrai moteur : carrière Monde
// jouée trois journées côté Node, puis ouverte dans le jeu ; états pauvres (aucune rencontre, aucun duel) ensuite.
// CD_RIVALITES_CAPTURES=<dossier> (+ CD_RIVALITES_TAILLE=LxH) : captures aux trois tailles (rendu fenêtré).
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;

test('Rivalités : tableau des duels, dossier et états pauvres (carrière Monde)', { skip: !godot && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent', timeout: 900000 }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-stats-rivalites-test-'));
  try {
    const jeu = M.ouvrir({ dataDir: profil, mandatoryPress: false });
    try {
      M.jouer(jeu, jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'veille' })), 3);
      jeu.call('save');
    } finally { jeu.fermer(); }
    const captures = process.env.CD_RIVALITES_CAPTURES;
    if (captures) fs.mkdirSync(path.resolve(captures), { recursive: true });
    const affichage = captures ? ['--display-driver', process.platform === 'win32' ? 'windows' : 'x11', '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', process.env.CD_RIVALITES_TAILLE || '1920x1080'] : ['--headless'];
    const r = spawnSync(godot, [...affichage, '--audio-driver', 'Dummy', '--max-fps', '120', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'godot-rivalites.gd')], {
      env: { ...process.env, CD_GODOT_SEED: '4242', CD_GODOT_SELF_TEST: '0', CD_NODE_EXECUTABLE: process.env.CD_NODE_EXECUTABLE || process.execPath, CD_GODOT_DATA_DIR: profil, CD_RIVALITES_CAPTURES: captures ? path.resolve(captures) : '' },
      encoding: 'utf8', windowsHide: true, timeout: 600000,
    });
    const sortie = (r.stdout || '') + (r.stderr || '');
    console.log(sortie.split('\n').filter(l => /RIVALITES|FAIL|ERROR/.test(l)).join('\n'));
    if (r.error) throw new Error(r.error.message + '\n' + sortie.slice(-4000));
    assert.equal(r.status, 0, sortie.slice(-6000));
    assert.match(sortie, /RIVALITES \d+ controles, 0 echec/);
    assert.doesNotMatch(sortie, /SCRIPT ERROR|Parse Error/);
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
