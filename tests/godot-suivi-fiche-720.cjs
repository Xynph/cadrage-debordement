'use strict';
// Suivi, fiches joueur, Bureau et soirée de fin de saison à 1280 × 720, 1920 × 1080 et 2560 × 1440 (carrière world-champ,
// club 5) : aucun texte sous 11 px réels, aucun texte coupé, « Retour » et Échap d'une fiche ouverte depuis le Suivi
// ramènent au Suivi, fiche d'un autre club sans phrase explicative ni portrait sur le nom, masse salariale de la soirée
// avec sa période. Captures (affichage graphique) : CD_SUIVI720_GRAPHICS=1 CD_SUIVI720_OUTPUT=<dossier>.
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const godot = process.env.CD_GODOT_EXECUTABLE;
const racine = path.resolve(__dirname, '..');

test('Suivi et fiches joueur en 720p, 1080p et 1440p : lisibles, sans texte coupé, retour au Suivi', { skip: !godot && 'SDK Godot requis', timeout: 900000 }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-suivi720-'));
  try {
    const jeu = M.ouvrir({ dataDir: profil, mandatoryPress: false });
    try { M.creer(jeu, 5); jeu.call('save'); } finally { jeu.fermer(); }
    const sortie = process.env.CD_SUIVI720_OUTPUT || fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-suivi720-captures-'));
    fs.mkdirSync(sortie, { recursive: true });
    const graphique = process.env.CD_SUIVI720_GRAPHICS === '1';
    const args = [...(graphique ? [...(process.platform === 'win32' ? [] : ['--display-driver', 'x11']), '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1280x720'] : ['--headless']), '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-suivi-fiche-720.gd')];
    const commande = graphique && process.platform !== 'win32' && !process.env.DISPLAY ? 'xvfb-run' : godot;
    const complet = commande === 'xvfb-run' ? ['-a', '-s', '-screen 0 2560x1440x24', godot, ...args] : args;
    const r = spawnSync(commande, complet, { cwd: racine, encoding: 'utf8', timeout: 800000, env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil, CD_SUIVI720_OUTPUT: sortie } });
    const journal = (r.stdout || '') + (r.stderr || '');
    if (r.error) throw r.error;
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-3000));
    const ligne = journal.split('\n').find(l => l.startsWith('SUIVI720 '));
    assert.ok(ligne, 'rapport Godot : ' + journal.slice(-2000));
    const rapport = JSON.parse(ligne.slice('SUIVI720 '.length));
    console.log('Suivi 720 (Godot) : ' + JSON.stringify(rapport));
    assert.deepEqual(rapport.failures, []);
    assert.equal(r.status, 0, journal.slice(-3000));
    console.log('Captures : ' + sortie);
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
