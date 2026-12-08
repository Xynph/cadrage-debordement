'use strict';
// Fiche joueur, Développement, vue « Niveau » : « L'échelle » (choix 22 A de Léo, 07/12/2026), carrière Monde réelle.
//   Six niveaux nommés, visage à la lettre du bandeau, potentiel, 36 qualités avec sens sur 12 mois, fourchettes,
//   rien de coupé ni à faire défiler à 1280x720, 1920x1080 et 2560x1440.
// Captures (fenêtre sur bureau caché) : CD_PROGRESSION_CAPTURES=<dossier>.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');
const godot = process.env.CD_GODOT_EXECUTABLE;

test('Progression, vue Niveau : l’échelle des six niveaux (carrière Monde)', { skip: !godot && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent' }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-progression-echelle-'));
  try {
    const captures = process.env.CD_PROGRESSION_CAPTURES ? path.resolve(process.env.CD_PROGRESSION_CAPTURES) : '';
    const affichage = !captures ? ['--headless'] : [...(process.platform === 'linux' ? ['--display-driver', 'x11'] : []), '--rendering-method', 'gl_compatibility', '--windowed'];
    const r = spawnSync(godot, [...affichage, '--audio-driver', 'Dummy', '--max-fps', '120', '--path', path.resolve(__dirname, '../native/godot'),
      '--script', path.resolve(__dirname, 'godot-progression-echelle.gd')], {
      encoding: 'utf8', windowsHide: true, timeout: 420000,
      env: { ...process.env, CD_NODE_EXECUTABLE: process.env.CD_NODE_EXECUTABLE || process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_DATA_DIR: profil, CD_PROGRESSION_CAPTURES: captures },
    });
    const journal = (r.stdout || '') + (r.stderr || '');
    console.log(journal.split('\n').filter(l => /PROGRESSION ECHELLE|FAIL|ERROR/.test(l)).join('\n'));
    if (r.error) throw r.error;
    assert.equal(r.status, 0, journal.slice(-6000));
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error|ERROR:/);
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
