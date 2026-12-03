'use strict';

const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const Monde = require('./helpers/carriere-monde.cjs');

function preparer(profil) {
  const jeu = Monde.ouvrir({ dataDir: profil, testVm: true });
  try {
    let model = Monde.creer(jeu, 102);
    const parcours = () => model.clubLife.academyPathways;
    model = jeu.call('academy_activate', { ...parcours().context, confirmed: true });
    const jeune = parcours().players.find(p => p.age >= 18 && p.age <= 21);
    assert.ok(jeune, 'Espoir à promouvoir pour la recette du prêt');
    model = jeu.call('academy_promote', { ...parcours().context, playerId: jeune.id, years: 2, confirmed: true });
    assert.ok(parcours().seniors.some(p => p.id === jeune.id && p.loanEligible));
    assert.ok(parcours().loanClubs.length >= 2);

    // Produire la véritable proposition en vue de la revue, sans simuler une saison entière.
    jeu.bridge.vm.run('CDNativeAcademyGroups.afterSeason(S, S.club)');
    model = jeu.call('save');
    assert.equal(model.meta.mode, 'world');
    assert.ok(model.clubLife.academyIntake.available && model.clubLife.academyIntake.players.length > 0);
    assert.ok(model.decisions.development.academy.some(p => p.age <= 17));
    return jeune.id;
  } finally {
    jeu.fermer();
  }
}

module.exports = { preparer };

if (require.main === module) {
  test('Formation et Préparation conservent les décisions en cours sur une carrière Monde', () => {
    const godot = process.env.CD_GODOT_EXECUTABLE;
    assert.ok(godot, 'SDK Godot requis');
    const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-formation-preparation-'));
    try {
      const jeune = preparer(profil);
      const resultat = spawnSync(godot, [
        '--headless', '--audio-driver', 'Dummy', '--path', 'native/godot',
        '--script', path.join(__dirname, 'godot-formation-preparation-robustesse.gd'),
      ], {
        cwd: path.resolve(__dirname, '..'), encoding: 'utf8', windowsHide: true, timeout: 180000,
        env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1',
          CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil, CD_RECETTE_JEUNE_PRETABLE: jeune },
      });
      if (resultat.error) throw resultat.error;
      const journal = (resultat.stdout || '') + (resultat.stderr || '');
      assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error|ERROR:|Assertion failed/, journal);
      assert.equal(resultat.status, 0, journal);
      assert.match(journal, /^FORMATION_PREPARATION_ROBUSTESSE OK$/m, journal);
    } finally {
      fs.rmSync(profil, { recursive: true, force: true });
    }
  });
}
