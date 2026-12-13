'use strict';
// Fenêtres d'alerte et de confirmation natives (chasse du 12/12/2026) dans le vrai Godot, carrière world-champ club 102 :
// - F2 : « Confirmer cette décision ? » et « Ta décision n'a pas été appliquée » ont la taille d'origine en 1280 × 720 et
//   à l'échelle de la fenêtre au-delà (2560 × 1440, 3840 × 2160), centrées, et se recadrent quand la fenêtre change ;
// - F1 : le prêt d'un jeune du centre (Centre › Passerelle pro › Prêter › club) se fait au clic sur le club, sans
//   fenêtre « Confirmer le prêt », et le prêt est bien enregistré.
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const godot = process.env.CD_GODOT_EXECUTABLE;
const racine = path.resolve(__dirname, '..');

test('Fenêtres natives à l’échelle et prêt du centre sans confirmation', { skip: !godot && 'SDK Godot requis', timeout: 900000 }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-fenetres-'));
  try {
    const jeu = M.ouvrir({ dataDir: profil, mandatoryPress: false });
    try {
      const model = M.creer(jeu, 102);
      jeu.call('academy_activate', { ...model.clubLife.academyPathways.context, confirmed: true });
      jeu.call('save');
    } finally { jeu.fermer(); }
    const args = ['--headless', '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-fenetres-natives.gd')];
    const r = spawnSync(godot, args, { cwd: racine, encoding: 'utf8', timeout: 600000, env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil } });
    const journal = (r.stdout || '') + (r.stderr || '');
    if (r.error) throw r.error;
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-3000));
    const ligne = journal.split('\n').find(l => l.startsWith('FENETRES '));
    assert.ok(ligne, 'rapport Godot : ' + journal.slice(-2000));
    const rapport = JSON.parse(ligne.slice('FENETRES '.length));
    console.log('Fenêtres natives (Godot) : ' + JSON.stringify(rapport));
    assert.deepEqual(rapport.failures, []);
    assert.ok(rapport.controles >= 20, 'contrôles joués : ' + rapport.controles);
    assert.equal(r.status, 0, journal.slice(-3000));
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
