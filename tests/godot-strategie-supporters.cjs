'use strict';
// Club › Direction › Stratégie · Supporters « Le stade vu d'en haut » (maquette B, 08/12/2026), carrière Monde (club 29)
// préparée par le vrai moteur : aucun défilement à 1920×1080, 1280×720 et 2560×1440, plan du stade, groupes, actions et
// avis du staff dans le vrai Godot. Captures : CD_SUPPORTERS_GRAPHICS=1 CD_SUPPORTERS_OUTPUT=<dossier> ; dans un
// lancement « en ligne » (ci/en-ligne.sh --suites), elles rejoignent seules les résultats publiés.
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const racine = path.resolve(__dirname, '..');
const enLigne = process.env.RUNNER_TEMP && fs.existsSync(path.join(process.env.RUNNER_TEMP, 'resultats'))
  ? path.join(process.env.RUNNER_TEMP, 'resultats', 'captures', 'supporters') : '';

test('Stratégie · Supporters : le stade vu d’en haut, sans défilement, dans le vrai jeu', { skip: !godot && 'SDK Godot requis', timeout: 1200000 }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-supporters-'));
  try {
    const jeu = M.ouvrir({ dataDir: profil, mandatoryPress: false, testVm: true });
    try { M.creer(jeu, 29); jeu.call('save'); } finally { jeu.fermer(); }
    const sortie = process.env.CD_SUPPORTERS_OUTPUT || enLigne || fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-supporters-captures-'));
    fs.mkdirSync(sortie, { recursive: true });
    const graphique = process.env.CD_SUPPORTERS_GRAPHICS === '1' || !!enLigne;
    const fenetre = process.platform === 'win32' ? ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--display-driver', 'x11', '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'];
    const args = [...(graphique ? fenetre : ['--headless']), '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-strategie-supporters.gd')];
    // Sous Linux, un écran virtuel à la taille de la plus grande capture (celui du lanceur peut être plus petit).
    const virtuel = graphique && process.platform !== 'win32';
    const r = spawnSync(virtuel ? 'xvfb-run' : godot, virtuel ? ['-a', '-s', '-screen 0 2560x1440x24', godot, ...args] : args,
      { cwd: racine, encoding: 'utf8', timeout: 600000, env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil, CD_SUPPORTERS_OUTPUT: sortie } });
    const journal = (r.stdout || '') + (r.stderr || '');
    if (r.error) throw r.error;
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-3000));
    const ligne = journal.split('\n').find(l => l.startsWith('SUPPORTERS_STADE '));
    assert.ok(ligne, 'rapport Godot : ' + journal.slice(-2000));
    const rapport = JSON.parse(ligne.slice('SUPPORTERS_STADE '.length));
    console.log('Stratégie · Supporters (Godot) : ' + JSON.stringify(rapport));
    if (enLigne) fs.writeFileSync(path.join(sortie, 'rapport.json'), JSON.stringify(rapport, null, 2));
    assert.deepEqual(rapport.failures, []);
    assert.equal(r.status, 0, journal.slice(-3000));
    console.log('Captures : ' + sortie);
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
