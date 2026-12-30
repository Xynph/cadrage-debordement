'use strict';
// Budget des salaires de la saison d'arrivée (30/12/2026) dans le vrai jeu : négociation d'un achat (saison, ce qui restera),
// achat refusé, Finances › Salaires et Recrutement, à 1280×720 et 1920×1080. Captures en affichage graphique :
// CD_SALAIRES_SAISON_GRAPHICS=1 CD_SALAIRES_SAISON_OUTPUT=<dossier>.
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const { deuxAchats } = require('./helpers/salaires-saison.cjs');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;

test('Budget salaires de la saison suivante : négociation, Finances et Recrutement', { skip: !godot && 'SDK Godot requis', timeout: 1200000 }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-salaires-saison-ecran-'));
  try {
    const jeu = M.ouvrir({ dataDir: profil, mandatoryPress: false, testVm: true, memoDomains: false, budgetSalaires: true });
    let choix;
    try { M.creer(jeu, 9); choix = deuxAchats(jeu); jeu.call('save'); } finally { jeu.fermer(); }
    const sortie = process.env.CD_SALAIRES_SAISON_OUTPUT || path.join(profil, 'captures');
    fs.mkdirSync(sortie, { recursive: true });
    const graphique = process.env.CD_SALAIRES_SAISON_GRAPHICS === '1', windows = process.platform === 'win32';
    const fenetre = [...(windows ? [] : ['--display-driver', 'x11']), '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'];
    const args = [...(graphique ? fenetre : ['--headless']), '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-salaires-saison.gd')];
    const xvfb = graphique && !windows && !process.env.DISPLAY;
    const r = spawnSync(xvfb ? 'xvfb-run' : godot, xvfb ? ['-a', '-s', '-screen 0 1920x1080x24', godot, ...args] : args, { cwd: path.resolve(__dirname, '..'), encoding: 'utf8', maxBuffer: 1 << 26, windowsHide: true, timeout: 600000,
      env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil, CD_SALAIRES_SAISON_OUTPUT: sortie, CD_SALAIRES_SAISON_CHOIX: JSON.stringify(choix) } });
    const journal = (r.stdout || '') + (r.stderr || '');
    if (r.error) throw Error(r.error.message + ' : ' + journal.slice(-3000));
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-4000));
    const ligne = journal.split('\n').find(l => l.startsWith('SALAIRES_SAISON '));
    assert.ok(ligne, 'rapport Godot : ' + journal.slice(-3000));
    const rapport = JSON.parse(ligne.slice('SALAIRES_SAISON '.length));
    console.log('Budget salaires de la saison (Godot) : ' + rapport.controls + ' contrôles\n' + rapport.textes.join('\n'));
    assert.deepEqual(rapport.failures, []);
    assert.equal(r.status, 0, journal.slice(-3000));
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
