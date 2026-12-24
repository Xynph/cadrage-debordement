'use strict';
// « Un mot = un chiffre », la fin (24/12/2026) : plafond salarial, marge salariale, primes, trésorerie après prime et
// budget de transferts portent le même mot, la même unité et le même arrondi en Finances, Recrutement, Négociation,
// Contrats et salle du conseil. Carrière Monde (club 5, championnat à plafond) préparée par le vrai moteur.
// Outil de captures et de contrôle à la demande (bash ci/en-ligne.sh --captures mots-finances) ; les mêmes règles sont
// gardées en CI par tests/godot-libelles-financiers.
// Captures en affichage graphique : CD_MOTS_GRAPHICS=1 CD_MOTS_OUTPUT=<dossier>.
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const M = require('../tests/helpers/carriere-monde.cjs');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const racine = path.resolve(__dirname, '..');

test('Finances, Recrutement, Négociation : un mot = un chiffre dans le vrai jeu', { skip: !godot && 'SDK Godot requis', timeout: 1200000 }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-mots-finances-'));
  try {
    const jeu = M.ouvrir({ dataDir: profil, mandatoryPress: false, testVm: true });
    try { M.creer(jeu, 5); jeu.call('save'); } finally { jeu.fermer(); }
    const sortie = process.env.CD_MOTS_OUTPUT || path.join(profil, 'captures');
    fs.mkdirSync(sortie, { recursive: true });
    const graphique = process.env.CD_MOTS_GRAPHICS === '1';
    const fenetre = [...(process.platform === 'win32' ? [] : ['--display-driver', 'x11']), '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'];
    const args = [...(graphique ? fenetre : ['--headless']), '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, 'captures-mots-finances.gd')];
    const xvfb = graphique && process.platform !== 'win32' && !process.env.DISPLAY;
    const r = spawnSync(xvfb ? 'xvfb-run' : godot, xvfb ? ['-a', '-s', '-screen 0 2560x1440x24', godot, ...args] : args, { cwd: racine, encoding: 'utf8', timeout: 600000, maxBuffer: 1 << 26,
      env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil, CD_MOTS_OUTPUT: sortie } });
    const journal = (r.stdout || '') + (r.stderr || '');
    if (r.error) throw r.error;
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-4000));
    const ligne = journal.split('\n').find(l => l.startsWith('MOTS_FINANCES '));
    assert.ok(ligne, 'rapport Godot : ' + journal.slice(-3000));
    const rapport = JSON.parse(ligne.slice('MOTS_FINANCES '.length));
    console.log('Mots des finances (Godot) : ' + JSON.stringify(rapport, null, 1));
    assert.deepEqual(rapport.failures, []);
    assert.equal(r.status, 0, journal.slice(-3000));
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
