'use strict';

const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const Monde = require('./helpers/carriere-monde.cjs');

test('Club en mode Monde : affectation de mentor, choix de jalon et tri du Centre', { skip: !process.env.CD_GODOT_EXECUTABLE && 'SDK Godot requis' }, () => {
  const godot = process.env.CD_GODOT_EXECUTABLE;
  assert.ok(godot, 'SDK Godot requis');
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-club-contextuel-'));
  try {
    const jeu = Monde.ouvrir({ dataDir: profil });
    try {
      // Garder les vrais rendez-vous d'arrivée pour tester le focus chez la Direction.
      const modele = jeu.call('new_career', { mode: 'world-champ', club: 5 });
      const { scene, queue } = modele.clubLife.clubMeetings;
      assert.ok([scene, ...queue].some(reunion => reunion?.kind === 'board'), 'Rendez-vous Direction créé');
      jeu.call('save');
    } finally {
      jeu.fermer();
    }
    const racine = path.resolve(__dirname, '..');
    const r = spawnSync(godot, ['--headless', '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.join(__dirname, 'godot-robustesse-club-contextuel.gd')], {
      cwd: racine, encoding: 'utf8', windowsHide: true, timeout: 180000,
      env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil },
    });
    const journal = (r.stdout || '') + (r.stderr || '');
    if (r.error) throw r.error;
    assert.equal(r.status, 0, journal);
    // Le Centre en affichage compact retient ses scripts à la sortie de Godot, avec ou sans ce parcours (même alerte
    // avec godot-centre-compact.gd) : seule cette ligne de fermeture est écartée.
    assert.doesNotMatch(journal.replace(/^ERROR: [0-9]+ resources still in use at exit.*$/m, ''), /SCRIPT ERROR|Parse Error|ERROR:/, journal);
    assert.match(journal, /ROBUSTESSE_CLUB_CONTEXTUEL_OK/, journal);
  } finally {
    fs.rmSync(profil, { recursive: true, force: true });
  }
});
