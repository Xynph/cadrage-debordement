'use strict';
// Club › Direction › Stratégie, onglet Finances « Le bureau financier » (maquette A, 08/12/2026), carrière Monde (club 29)
// préparée par le vrai moteur : bandeau, partenaires, trésorerie prévue, relève, installations, direction ; aucun
// défilement ni texte coupé à 1280×720, 1920×1080 et 2560×1440 ; signature et relève en un clic.
// Captures en affichage graphique : CD_BUREAU_FINANCIER_GRAPHICS=1 CD_BUREAU_FINANCIER_OUTPUT=<dossier>.
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const racine = path.resolve(__dirname, '..');

test('Stratégie · Finances : bureau financier sans défilement et décisions en un clic dans le vrai jeu', { skip: !godot && 'SDK Godot requis', timeout: 1200000 }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-bureau-financier-'));
  try {
    const jeu = M.ouvrir({ dataDir: profil, mandatoryPress: false, testVm: true });
    try { M.creer(jeu, 29); jeu.call('save'); } finally { jeu.fermer(); }
    const sortie = process.env.CD_BUREAU_FINANCIER_OUTPUT || fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-bureau-financier-captures-'));
    fs.mkdirSync(sortie, { recursive: true });
    const graphique = process.env.CD_BUREAU_FINANCIER_GRAPHICS === '1';
    const fenetre = process.platform === 'win32' ? ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--display-driver', 'x11', '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'];
    const args = [...(graphique ? fenetre : ['--headless']), '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-strategie-finances.gd')];
    const commande = graphique && process.platform !== 'win32' && !process.env.DISPLAY ? 'xvfb-run' : godot;
    const complet = commande === 'xvfb-run' ? ['-a', '-s', '-screen 0 2560x1440x24', godot, ...args] : args;
    const r = spawnSync(commande, complet, { cwd: racine, encoding: 'utf8', timeout: 300000, env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil, CD_BUREAU_FINANCIER_OUTPUT: sortie } });
    const journal = (r.stdout || '') + (r.stderr || '');
    if (r.error) throw r.error;
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-3000));
    const ligne = journal.split('\n').find(l => l.startsWith('BUREAU_FINANCIER '));
    assert.ok(ligne, 'rapport Godot : ' + journal.slice(-2000));
    const rapport = JSON.parse(ligne.slice('BUREAU_FINANCIER '.length));
    console.log('Stratégie · Finances (Godot) : ' + JSON.stringify(rapport));
    for (const l of journal.split(/\r?\n/)) if (l.startsWith('PREVISION ')) console.log(l);
    assert.deepEqual(rapport.failures, []);
    assert.equal(r.status, 0, journal.slice(-3000));
    console.log('Captures : ' + sortie);
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
