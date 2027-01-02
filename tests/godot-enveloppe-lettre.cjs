'use strict';
// Lettre de l'ancien coach sous enveloppe (ui/immersive08/reception_enveloppe.gd, demande de Léo du 02/01/2027) : Godot réel +
// worker réel, carrière Monde, vraie lettre du premier jour. Enveloppe au premier affichage, clic, Entrée et Espace sans
// « Continuer », second geste, réouverture directe, animations réduites, sortie en route, mémoire perdue, ancienne version ;
// aucun texte coupé à 1280×720, 1440×900, 1920×1080 et 2560×1440.
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const racine = path.resolve(__dirname, '..');

test('Lettre de l’ancien coach : enveloppe, ouverture, réouverture', { skip: !godot && 'SDK Godot requis' }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-enveloppe-'));
  try {
    const r = spawnSync(godot, ['--headless', '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-enveloppe-lettre.gd')], {
      cwd: racine, encoding: 'utf8', timeout: 540000, maxBuffer: 1 << 26,
      env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil, CD_GODOT_SEED: '3', CD_HARNAIS_COURRIER_LU: '0', CD_HARNAIS_PRESSE_ARRIVEE: '0', CD_HARNAIS_ARRIVEE_CLUB: '1', CD_HARNAIS_FEUILLE_HISTORIQUE: '0', CD_HARNAIS_ACCUEIL_GABI: '0' },
    });
    const journal = (r.stdout || '') + (r.stderr || '');
    if (r.error) throw new Error(r.error.message + '\n' + journal.slice(-4000));
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error|SHADER ERROR/, journal.slice(-4000));
    const ligne = journal.split('\n').find(l => l.startsWith('ENVELOPPE '));
    assert.ok(ligne, 'rapport Godot\n' + journal.slice(-4000));
    const rapport = JSON.parse(ligne.slice('ENVELOPPE '.length));
    assert.deepEqual(rapport.failures, [], journal.slice(-3000));
    assert.ok(rapport.checks >= 60, 'contrôles joués : ' + rapport.checks);
    assert.equal(r.status, 0, journal.slice(-3000));
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
