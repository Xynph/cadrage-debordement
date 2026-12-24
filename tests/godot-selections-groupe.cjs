'use strict';

const { test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');

const godot = process.env.CD_GODOT_EXE || process.env.CD_GODOT_EXECUTABLE;

test('Groupe de la sélection : remplacer un convoqué depuis la feuille de match, dans le vrai jeu Godot', { skip: !godot && 'SDK Godot requis' }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-selections-groupe-'));
  // Captures (CD_GROUPE_SELECTION_OUTPUT=<dossier>) : rendu réel au lieu du mode sans affichage.
  const sortie = process.env.CD_GROUPE_SELECTION_OUTPUT;
  const affichage = sortie ? [...(process.platform === 'win32' ? [] : ['--display-driver', 'x11']), '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--headless'];
  try {
    // Règles des parties du joueur (liste annoncée comprise), où que la suite soit lancée.
    const resultat = spawnSync(godot, [...affichage, '--max-fps', '120', '--audio-driver', 'Dummy',
      '--path', path.resolve(__dirname, '../native/godot'),
      '--script', path.join(__dirname, 'godot-selections-groupe.gd'),
    ], {
      windowsHide: true, encoding: 'utf8', timeout: 540000,
      env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_HARNAIS_FEUILLE_HISTORIQUE: '0', CD_HARNAIS_COURRIER_LU: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil, CD_GODOT_SEED: '4242' },
    });
    const journal = (resultat.stdout || '') + (resultat.stderr || '');
    console.log(journal);
    if (resultat.error) throw resultat.error;
    assert.equal(resultat.status, 0, journal);
    assert.match(journal, /GROUPE SELECTION \d+ controles, 0 echec/);
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/);
  } finally {
    fs.rmSync(profil, { recursive: true, force: true });
  }
});
