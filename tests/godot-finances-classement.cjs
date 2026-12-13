'use strict';
// Finances > Classement (maquette du 07/12/2026 : liste des clubs et carte des puissances) dans le vrai jeu : carrière
// Monde préparée par le vrai moteur (Béziers, 16 clubs ; quelques saisons closes posées pour voir les points).
// Liste et carte liées au survol et au clic, fiche du club, aucun montant, rien de coupé aux trois tailles, ancienne
// carrière sans comptes. CD_CLASSEMENT_CAPTURES=<dossier> (+ CD_CLASSEMENT_TAILLE=LxH) : captures (rendu fenêtré).
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;

test('Finances > Classement : liste, carte des puissances et fiche (carrière Monde)', { skip: !godot && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent', timeout: 1200000 }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-classement-test-'));
  try {
    const jeu = M.ouvrir({ dataDir: profil, mandatoryPress: false, testVm: true });
    try {
      M.creer(jeu, 14);
      jeu.bridge.vm.run(`(()=>{for(const c of S.clubs.filter(c=>c.id%2===0))for(let a=2;a>=1;a--){const s=S.season;S.season=s-a;
        santeHistoriser(c.id,[600000,-900000,50000][(c.id+a)%3]);S.season=s;}})()`);
      jeu.call('save');
    } finally { jeu.fermer(); }
    const captures = process.env.CD_CLASSEMENT_CAPTURES;
    const affichage = captures ? ['--display-driver', process.platform === 'win32' ? 'windows' : 'x11', '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', process.env.CD_CLASSEMENT_TAILLE || '1920x1080'] : ['--headless'];
    if (captures) fs.mkdirSync(captures, { recursive: true });
    const r = spawnSync(godot, [...affichage, '--audio-driver', 'Dummy', '--max-fps', '120', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'godot-finances-classement.gd')], {
      env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.env.CD_NODE_EXECUTABLE || process.execPath, CD_GODOT_DATA_DIR: profil, CD_CLASSEMENT_CAPTURES: captures ? path.resolve(captures) : '' },
      encoding: 'utf8', windowsHide: true, timeout: 300000,
    });
    const sortie = (r.stdout || '') + (r.stderr || '');
    console.log(sortie.split('\n').filter(l => /FINANCES_CLASSEMENT|FAIL|ERROR/.test(l)).join('\n'));
    if (r.error) throw new Error(r.error.message + '\n' + sortie.slice(-4000));
    assert.equal(r.status, 0, sortie.slice(-6000));
    assert.match(sortie, /FINANCES_CLASSEMENT \d+ controles, 0 echec/);
    assert.doesNotMatch(sortie, /SCRIPT ERROR|Parse Error/);
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
