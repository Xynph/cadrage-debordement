'use strict';
// Compétitions › Archives, « La courbe des saisons » (maquette B, 08/12/2026) : vrai Godot + vrai moteur, carrière Monde.
// Une carrière réelle (club 29, deux saisons closes par le moteur, scores posés par tests/helpers/fin-de-saison-monde.cjs)
// est exportée puis importée par le jeu (CD_ARCHIVES_IMPORT) ; voir tests/godot-archives.gd.
// CD_ARCHIVES_CAPTURES=<dossier> (+ CD_ARCHIVES_TAILLE=LxH) : captures des états (rendu fenêtré).
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const { preparerFin } = require('./helpers/fin-de-saison-monde.cjs');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;

// Carrière de deux saisons closes, au début de la troisième : texte d'export du jeu.
function carriere() {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true });
  try {
    creer(jeu, 29);
    for (let n = 0; n < 2; n++) {
      preparerFin(jeu, { dernierClub: n === 0 ? null : 29 });
      jeu.regler(jeu.call('next_season', { confirmed: true }));
    }
    return jeu.call('export').meta.exportText;
  } finally { jeu.fermer(); }
}

test('Archives : courbe des saisons, classement final, podium, phases finales (carrière Monde)', { skip: !godot && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent', timeout: 900000 }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-stats-archives-test-'));
  try {
    const importe = path.join(profil, 'carriere-s3.json');
    fs.writeFileSync(importe, carriere());
    const captures = process.env.CD_ARCHIVES_CAPTURES;
    const affichage = captures ? ['--display-driver', process.platform === 'win32' ? 'windows' : 'x11', '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', process.env.CD_ARCHIVES_TAILLE || '1920x1080'] : ['--headless'];
    const r = spawnSync(godot, [...affichage, '--audio-driver', 'Dummy', '--max-fps', '120', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'godot-archives.gd')], {
      env: { ...process.env, CD_GODOT_SEED: '12345', CD_GODOT_SELF_TEST: '0', CD_NODE_EXECUTABLE: process.env.CD_NODE_EXECUTABLE || process.execPath, CD_GODOT_DATA_DIR: path.join(profil, 'jeu'), CD_ARCHIVES_IMPORT: importe, CD_ARCHIVES_CAPTURES: captures ? path.resolve(captures) : '' },
      encoding: 'utf8', windowsHide: true, timeout: 600000, maxBuffer: 64 * 1024 * 1024,
    });
    const sortie = (r.stdout || '') + (r.stderr || '');
    console.log(sortie.split('\n').filter(l => /ARCHIVES|FAIL|SCRIPT ERROR|Parse Error/.test(l)).join('\n'));
    if (r.error) throw new Error(r.error.message + '\n' + sortie.slice(-4000));
    assert.equal(r.status, 0, sortie.slice(-6000));
    assert.match(sortie, /ARCHIVES \d+ controles, 0 echec/);
    assert.doesNotMatch(sortie, /SCRIPT ERROR|Parse Error/);
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
