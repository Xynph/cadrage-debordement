'use strict';
// Grands moments du club (ui/contextual/grand_moment_view.gd, demande de Léo du 02/01/2027) en vrai Godot, carrière Monde : chaque
// scène jouée une seule fois par la régie, coupée d'un clic ou d'une touche sans avancer la carrière, écran souvenir, « Revoir »
// depuis Club › Histoire › Souvenirs, animations réduites, sauvegarde plus ancienne ; aucun texte coupé à 1280×720, 1440×900,
// 1920×1080 et 2560×1440.
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const racine = path.resolve(__dirname, '..');

test('Grands moments : titre, montée, finale, finale perdue', { skip: !godot && 'SDK Godot requis' }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-moments-'));
  try {
    const r = spawnSync(godot, ['--headless', '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-grands-moments.gd')], {
      cwd: racine, encoding: 'utf8', timeout: 540000, maxBuffer: 1 << 26,
      env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil, CD_GODOT_SEED: '3', CD_HARNAIS_COURRIER_LU: '1', CD_HARNAIS_PRESSE_ARRIVEE: '0', CD_HARNAIS_ARRIVEE_CLUB: '0', CD_HARNAIS_FEUILLE_HISTORIQUE: '0', CD_HARNAIS_ACCUEIL_GABI: '0' },
    });
    const journal = (r.stdout || '') + (r.stderr || '');
    if (r.error) throw new Error(r.error.message + '\n' + journal.slice(-4000));
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error|SHADER ERROR/, journal.slice(-4000));
    const ligne = journal.split('\n').find(l => l.startsWith('MOMENTS '));
    assert.ok(ligne, 'rapport Godot\n' + journal.slice(-4000));
    const rapport = JSON.parse(ligne.slice('MOMENTS '.length));
    assert.deepEqual(rapport.failures, [], journal.slice(-3000));
    assert.ok(rapport.checks >= 60, 'contrôles joués : ' + rapport.checks);
    assert.equal(r.status, 0, journal.slice(-3000));
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
