'use strict';
// Fenêtre d'un Espoir (Centre de formation › Parcours, maquette « Trois blocs ») en carrière world-champ : à 2560 × 1440,
// 1920 × 1080 et 1280 × 720, la fenêtre tient dans l'écran, aucun texte coupé, les trois blocs et « Lui parler » sans
// recouvrement ; puis chaque réglage passe par sa commande enregistrée et reste marqué à la réouverture.
// Captures (affichage graphique) : CD_PARCOURS_GRAPHICS=1 CD_PARCOURS_OUTPUT=<dossier>.
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const godot = process.env.CD_GODOT_EXECUTABLE;
const racine = path.resolve(__dirname, '..');

// marque : carrière à vrais choix (choix-formation.cjs), jeunes prometteurs donc suivis par d'autres clubs ; la fenêtre
// annonce alors les qualités visées, le coût du stage U20 et le jeune convoité ou protégé. Sans la marque : rien de tel.
const lancer = marque => () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-parcours-'));
  try {
    const jeu = M.ouvrir({ dataDir: profil, mandatoryPress: false, ...(marque ? { choixFormation: true, testVm: true } : {}) });
    try {
      M.creer(jeu, 5);
      if (marque) jeu.bridge.vm.run('for(const p of S.development.academy)p.dev.potential=Math.max(p.dev.potential,76);');
      jeu.call('save');
    } finally { jeu.fermer(); }
    const sortie = process.env.CD_PARCOURS_OUTPUT || fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-parcours-captures-'));
    fs.mkdirSync(sortie, { recursive: true });
    const graphique = process.env.CD_PARCOURS_GRAPHICS === '1';
    const args = [...(graphique ? [...(process.platform === 'win32' ? [] : ['--display-driver', 'x11']), '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1280x720'] : ['--headless']), '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-centre-parcours-fenetre.gd')];
    const commande = graphique && process.platform !== 'win32' && !process.env.DISPLAY ? 'xvfb-run' : godot;
    const complet = commande === 'xvfb-run' ? ['-a', '-s', '-screen 0 2560x1440x24', godot, ...args] : args;
    const r = spawnSync(commande, complet, { cwd: racine, encoding: 'utf8', timeout: 600000, env: { ...process.env, CD_FORMATION_MARQUE: marque ? '1' : '0', CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil, CD_PARCOURS_OUTPUT: sortie } });
    const journal = (r.stdout || '') + (r.stderr || '');
    if (r.error) throw r.error;
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-3000));
    const ligne = journal.split('\n').find(l => l.startsWith('PARCOURS_FENETRE '));
    assert.ok(ligne, 'rapport Godot : ' + journal.slice(-2000));
    const rapport = JSON.parse(ligne.slice('PARCOURS_FENETRE '.length));
    console.log('Fenêtre d’un Espoir : ' + JSON.stringify(rapport));
    assert.deepEqual(rapport.failures, []);
    assert.equal(r.status, 0, journal.slice(-3000));
    console.log('Captures : ' + sortie);
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
};
test('Fenêtre d’un Espoir : trois blocs lisibles aux trois tailles, réglages par les commandes', { skip: !godot && 'SDK Godot requis', timeout: 900000 }, lancer(false));
test('Fenêtre d’un Espoir, vrais choix : qualités visées, coût du stage, convoité puis protégé', { skip: !godot && 'SDK Godot requis', timeout: 900000 }, lancer(true));
