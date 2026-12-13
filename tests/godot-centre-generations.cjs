'use strict';
// Centre de formation › Générations, la rivière (choix 52 = C, 07/12/2026) : une seule génération (carrière Monde réelle)
// puis sept (saisons posées dans le modèle d'affichage), aux trois tailles : rien de coupé, textes ≥ 11 px, commandes
// ≥ 24 px, clic d'une saison, liste des Espoirs en petite fenêtre (tri, Échap).
// Captures : CD_CENTRE_GEN_CAPTURES=<dossier>. Carrière déjà jouée : CD_CENTRE_GEN_PROFIL=<dossier de sauvegarde>
// (copiée avant usage ; le passage à sept saisons posées est alors sauté).
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const godot = process.env.CD_GODOT_EXECUTABLE;
const racine = path.resolve(__dirname, '..');

test('Centre › Générations : la rivière, avec une génération comme avec sept', { skip: !godot && 'SDK Godot requis', timeout: 900000 }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-formation-generations-'));
  try {
    const source = process.env.CD_CENTRE_GEN_PROFIL || '';
    if (source) fs.cpSync(source, profil, { recursive: true });
    else {
      const jeu = M.ouvrir({ dataDir: profil, mandatoryPress: false });
      try { M.creer(jeu, 102); jeu.call('save'); } finally { jeu.fermer(); }
    }
    const captures = process.env.CD_CENTRE_GEN_CAPTURES || '';
    if (captures) fs.mkdirSync(captures, { recursive: true });
    const affichage = captures ? ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--headless'];
    const r = spawnSync(godot, [...affichage, '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-centre-generations.gd')], {
      cwd: racine, encoding: 'utf8', timeout: 600000,
      env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil, CD_CENTRE_GEN_CAPTURES: captures ? path.resolve(captures) : '', CD_CENTRE_GEN_REELLE: source ? '1' : '' },
    });
    const journal = (r.stdout || '') + (r.stderr || '');
    if (r.error) throw new Error(r.error.message + '\n' + journal.slice(-4000));
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-4000));
    const ligne = journal.split('\n').find(l => l.startsWith('GENERATIONS '));
    assert.ok(ligne, 'rapport Godot\n' + journal.slice(-4000));
    const rapport = JSON.parse(ligne.slice('GENERATIONS '.length));
    console.log('Générations : ' + JSON.stringify(rapport));
    assert.deepEqual(rapport.failures, [], journal.slice(-3000));
    assert.equal(r.status, 0, journal.slice(-3000));
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
