'use strict';
// Défauts vus à 1280 × 720 en qualités « En fourchette » (revue des captures, 04/12/2026). Le vrai moteur crée une
// carrière Monde (club 102, qualités « fourchette ») et l'amène au jour de match ; le vrai Godot
// (tests/godot-defauts-1280.gd) vérifie à 1280 × 720 la fiche joueur (fourchettes du rôle entières, en-tête sans
// chevauchement, rien sous le pied), l'encart « Première ligne formée » de la Composition, et « +1 autre ».
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const godot = process.env.CD_GODOT_EXECUTABLE;
const racine = path.resolve(__dirname, '..');

test('Fiche joueur et Composition lisibles à 1280 × 720 (carrière Monde en fourchette)', { skip: !godot && 'SDK Godot requis', timeout: 1200000 }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-defauts-1280-'));
  try {
    const jeu = M.ouvrir({ dataDir: profil, mandatoryPress: false });
    try {
      let m = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, qualites: 'fourchette' }));
      m = M.jusquAuMatch(jeu, m);
      if (!m.selection.valid) m = jeu.call('auto_lineup');
      if (!m.selection.valid) m = jeu.call('promote_cover', { confirmed: true });
      jeu.call('save');
    } finally { jeu.fermer(); }
    // `--headless` par défaut ; captures : CD_DEFAUTS_GRAPHICS=1 CD_DEFAUTS_OUTPUT=<dossier>.
    const graphique = process.env.CD_DEFAUTS_GRAPHICS === '1';
    const sortie = process.env.CD_DEFAUTS_OUTPUT || '';
    const args = [...(graphique ? [...(process.platform === 'win32' ? [] : ['--display-driver', 'x11']), '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1280x720'] : ['--headless']), '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-defauts-1280.gd')];
    const commande = graphique && process.platform !== 'win32' && !process.env.DISPLAY ? 'xvfb-run' : godot;
    const complet = commande === 'xvfb-run' ? ['-a', '-s', '-screen 0 2560x1440x24', godot, ...args] : args;
    const r = spawnSync(commande, complet, { cwd: racine, encoding: 'utf8', timeout: 900000, maxBuffer: 64 * 1024 * 1024, env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.env.CD_NODE_EXECUTABLE || process.execPath, CD_GODOT_DATA_DIR: profil, CD_DEFAUTS_OUTPUT: sortie } });
    const journal = (r.stdout || '') + (r.stderr || '');
    if (r.error) { console.log('Fin du journal Godot avant arrêt : ' + journal.slice(-3000)); throw r.error; }
    const lignes = journal.split('\n');
    const premieres = lignes.map((l, i) => /SCRIPT ERROR/.test(l) ? l + '\n' + (lignes[i + 1] || '') : null).filter(Boolean).slice(0, 6).join('\n');
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, premieres + '\n…\n' + journal.slice(-2500));
    for (const l of lignes) if (/^DEFAUTS_1280 |^DEFAUTS_1280_CAPTURE |^FAIL: /.test(l)) console.log(l.trim());
    const ligne = lignes.find(l => l.startsWith('DEFAUTS_1280_RAPPORT '));
    assert.ok(ligne, 'rapport Godot : ' + journal.slice(-4000));
    const rapport = JSON.parse(ligne.slice('DEFAUTS_1280_RAPPORT '.length));
    console.log('Défauts 1280 (Godot) : ' + rapport.controles + ' contrôles, ' + rapport.echecs.length + ' échec(s)');
    assert.deepEqual(rapport.echecs, []);
    assert.equal(r.status, 0, journal.slice(-3000));
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
