'use strict';

const { test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');

const godot = process.env.CD_GODOT_EXE || process.env.CD_GODOT_EXECUTABLE;
// Captures (lancement fenêtré, sur un bureau caché) : CD_FEUILLE_SELECTION_CAPTURES=<dossier>.
const captures = process.env.CD_FEUILLE_SELECTION_CAPTURES || '';

test('Feuille de sélection incomplète : « Continuer » mène à la feuille, « Jouer » attend 23 joueurs, dans le vrai jeu Godot', { skip: !godot && 'SDK Godot requis' }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-feuille-selection-'));
  try {
    const resultat = spawnSync(godot, [
      ...(captures ? ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--headless']),
      '--max-fps', '120', '--audio-driver', 'Dummy',
      '--path', path.resolve(__dirname, '../native/godot'),
      '--script', path.join(__dirname, 'godot-feuille-selection.gd'),
    ], {
      windowsHide: true,
      encoding: 'utf8',
      timeout: 540000,
      // Graine figée : sans elle, le moteur tire la sienne au hasard (worker.cjs) et la carrière change d'un passage
      // à l'autre (sélection libre choisie, date du match, convoqués d'autres clubs et renforts du vivier). Graine 99 :
      // États-Unis, match du 22/08, des convoqués d'autres clubs et des renforts du vivier.
      // Candidatures (07/12/2026) : CD_HARNAIS_POSTE_DIRECT=1 garde la prise directe du poste libre (réglage de test, absent du jeu).
      env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_HARNAIS_POSTE_DIRECT: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil, CD_GODOT_SEED: process.env.CD_FEUILLE_SELECTION_GRAINE || '99' },
    });
    const journal = (resultat.stdout || '') + (resultat.stderr || '');
    console.log(journal);
    if (resultat.error) throw resultat.error;
    assert.equal(resultat.status, 0, journal);
    assert.match(journal, /FEUILLE SELECTION \d+ controles, 0 echec/);
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/);
  } finally {
    fs.rmSync(profil, { recursive: true, force: true });
  }
});
