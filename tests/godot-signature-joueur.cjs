'use strict';
// La signature d'un joueur (ui/immersive08/signature_joueur.gd, demande de Léo du 02/01/2027) : Godot réel + worker réel,
// carrière Monde. Prolongation d'un cadre, joueur libre et premier contrat d'un jeune signés pour de vrai ; signature de
// routine, joker et vente sans scène ; un clic ou une touche coupe sans rien faire d'autre ; mises en scène qui changent ;
// plafonds ; animations réduites ; aucun texte coupé à 1280×720, 1440×900, 1920×1080 et 2560×1440.
// Images et film : CD_SIGNATURE_CAPTURES=<dossier> (affichage graphique).
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const racine = path.resolve(__dirname, '..');

test('La signature d’un joueur : contrat, stylo, photo officielle', { skip: !godot && 'SDK Godot requis', timeout: 2400000 }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-signature-'));
  try {
    const jeu = M.ouvrir({ dataDir: profil, mandatoryPress: false, testVm: true, memoDomains: false });
    try { M.creer(jeu, 29); jeu.call('save'); } finally { jeu.fermer(); }
    const captures = process.env.CD_SIGNATURE_CAPTURES || '';
    if (captures) fs.mkdirSync(captures, { recursive: true });
    const args = [...(captures ? ['--display-driver', 'x11', '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1280x720'] : ['--headless']),
      '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-signature-joueur.gd')];
    const xvfb = captures && !process.env.DISPLAY;
    const r = spawnSync(xvfb ? 'xvfb-run' : godot, xvfb ? ['-a', '-s', '-screen 0 2560x1440x24', godot, ...args] : args, {
      cwd: racine, encoding: 'utf8', timeout: 2100000, maxBuffer: 1 << 26,
      env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil, CD_SIGNATURE_CAPTURES: captures },
    });
    const journal = (r.stdout || '') + (r.stderr || '');
    if (r.error) throw new Error(r.error.message + '\n' + journal.slice(-4000));
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error|SHADER ERROR/, journal.slice(-6000));
    const ligne = journal.split('\n').find(l => l.startsWith('SIGNATURE '));
    assert.ok(ligne, 'rapport Godot\n' + journal.slice(-4000));
    const rapport = JSON.parse(ligne.slice('SIGNATURE '.length));
    assert.deepEqual(rapport.failures, [], journal.slice(-3000));
    assert.ok(rapport.checks >= 60, 'contrôles joués : ' + rapport.checks);
    assert.equal(r.status, 0, journal.slice(-3000));
    console.log('Signature d’un joueur (Godot) : ' + rapport.checks + ' contrôles');
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
