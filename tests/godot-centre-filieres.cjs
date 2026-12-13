'use strict';
// Formation › Centre › onglet « Filières » (choix 51 du 07/12/2026 : carte du monde en points déplaçable + panneau de la
// région), carrière world-champ (club 102), parcours activés : 2560 × 1440, 1920 × 1080 et 1280 × 720 (onglet entier,
// textes ≥ 11 px, commandes ≥ 24 px, six régions sur la carte, panneau), puis les vrais gestes (observer une région et un
// jeune, essai, partenariat). Captures (affichage graphique) : CD_FILIERES_GRAPHICS=1 CD_FILIERES_OUTPUT=<dossier>.
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const godot = process.env.CD_GODOT_EXECUTABLE;
const racine = path.resolve(__dirname, '..');

test('Centre › Filières : carte du monde et panneau de la région', { skip: !godot && 'SDK Godot requis', timeout: 900000 }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-filieres-'));
  try {
    const jeu = M.ouvrir({ dataDir: profil, mandatoryPress: false });
    try { M.creer(jeu, 102); jeu.call('save'); } finally { jeu.fermer(); }
    const sortie = process.env.CD_FILIERES_OUTPUT || fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-filieres-captures-'));
    fs.mkdirSync(sortie, { recursive: true });
    const graphique = process.env.CD_FILIERES_GRAPHICS === '1';
    const args = [...(graphique ? [...(process.platform === 'win32' ? [] : ['--display-driver', 'x11']), '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--headless']), '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-centre-filieres.gd')];
    const commande = graphique && process.platform !== 'win32' && !process.env.DISPLAY ? 'xvfb-run' : godot;
    const complet = commande === 'xvfb-run' ? ['-a', '-s', '-screen 0 2560x1440x24', godot, ...args] : args;
    const r = spawnSync(commande, complet, { cwd: racine, encoding: 'utf8', timeout: 400000, env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil, CD_FILIERES_OUTPUT: sortie } });
    const journal = (r.stdout || '') + (r.stderr || '');
    if (r.error) throw r.error;
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-3000));
    const ligne = journal.split('\n').find(l => l.startsWith('FILIERES '));
    assert.ok(ligne, 'rapport Godot : ' + journal.slice(-2000));
    const rapport = JSON.parse(ligne.slice('FILIERES '.length));
    console.log('Filières (Godot) : ' + JSON.stringify(rapport));
    assert.deepEqual(rapport.failures, []);
    for (const t of ['2560x1440', '1920x1080', '1280x720']) assert.ok(rapport.mesures[t], 'mesure en ' + t);
    assert.equal(r.status, 0, journal.slice(-3000));
    console.log('Captures : ' + sortie);
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
