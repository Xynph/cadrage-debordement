'use strict';
// Fenêtre de dilemme (trois variantes) : interface Godot réelle + worker réel, carrière Monde menée jusqu'à un dilemme
// ouvert (tests/helpers/dilemme-en-attente.cjs), reprise par le jeu.
//   CD_DILEMME_CAPTURES=<dossier> : captures 1280, 1920 et 2560, variantes A B C, états normal / plein / vide (rendu fenêtré requis).
//   CD_DILEMME_PROFIL=<dossier>   : carrière préparée gardée et réutilisée (mise au point).
//   CD_DILEMME_VARIANTES=A,B      : limite les variantes.
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');

const godot = process.env.CD_GODOT_EXECUTABLE;
const captures = process.env.CD_DILEMME_CAPTURES;
const garde = process.env.CD_DILEMME_PROFIL;

test('Fenêtre de dilemme : trois variantes, trois états, trois tailles, sans défilement ni texte coupé ; un clic décide', { skip: !godot && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent', timeout: 1800000 }, () => {
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-dilemme-ecran-'));
  const profil = path.join(racine, 'profil');
  try {
    if (garde && fs.existsSync(garde)) fs.cpSync(garde, profil, { recursive: true });
    else {
      process.env.CD_HARNAIS_FEUILLE_HISTORIQUE = '1';
      const { preparer } = require('./helpers/dilemme-en-attente.cjs');
      fs.mkdirSync(profil);
      preparer({ dataDir: profil }).jeu.fermer();
      if (garde) fs.cpSync(profil, garde, { recursive: true });
    }
    const args = [...(captures ? [] : ['--headless']), '--audio-driver', 'Dummy', '--max-fps', '120', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'godot-dilemme-fenetre.gd')];
    const result = spawnSync(godot, args, {
      env: { ...process.env, CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_DATA_DIR: profil }, encoding: 'utf8', windowsHide: true, timeout: 1500000,
    });
    const output = (result.stdout || '') + (result.stderr || '');
    console.log(output.trim().split('\n').filter(l => /contrôles|FAIL|ERROR/.test(l)).join('\n'));
    if (result.error) { console.log(output.slice(-3000)); throw result.error; }
    assert.equal(result.status, 0, output.slice(-6000));
    assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error/);
    assert.match(output, /Fenêtre de dilemme Godot · \d+ contrôles réussis/);
  } finally { fs.rmSync(racine, { recursive: true, force: true }); }
});
