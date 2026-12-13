'use strict';
// Banc des remplaçants lisible dans la fenêtre Équipe (chantier banc-remplacants) : le vrai moteur amène un match Monde
// au coup d'envoi, le vrai Godot ouvre la vraie fenêtre Équipe, puis tests/godot-banc-lisible.gd contrôle sur le banc :
// la pastille de disponibilité (Prêt, Blessé, Choc, Déjà sorti), le remplaçant indisponible estompé et non cliquable,
// la jauge de fraîcheur et les minutes jouées, le marqueur au poste (✓ ◐ ✕), le titre « N changements restants » et
// l'absence de tout bouton Confirmer.
// Captures (affichage graphique, Windows ou xvfb) : CD_BANC_GRAPHICS=1 CD_BANC_OUTPUT=<dossier>.
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const godot = process.env.CD_GODOT_EXECUTABLE;
const racine = path.resolve(__dirname, '..');

test('Banc lisible : pastilles de disponibilité, fraîcheur, au poste, changements restants', { skip: !godot && 'SDK Godot requis', timeout: 900000 }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-banc-'));
  try {
    const jeu = M.ouvrir({ dataDir: profil, mandatoryPress: false });
    try {
      let m = M.jusquAuMatch(jeu, M.creer(jeu, 102));
      if (!m.selection.valid) m = jeu.call('auto_lineup');
      if (!m.selection.valid) m = jeu.call('promote_cover', { confirmed: true });
      jeu.call('save');
    } finally { jeu.fermer(); }
    const sortie = process.env.CD_BANC_OUTPUT || fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-banc-captures-'));
    fs.mkdirSync(sortie, { recursive: true });
    const graphique = process.env.CD_BANC_GRAPHICS === '1';
    const args = [...(graphique ? [...(process.platform === 'win32' ? [] : ['--display-driver', 'x11']), '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--headless']), '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-banc-lisible.gd')];
    const commande = graphique && process.platform !== 'win32' && !process.env.DISPLAY ? 'xvfb-run' : godot;
    const complet = commande === 'xvfb-run' ? ['-a', '-s', '-screen 0 2560x1440x24', godot, ...args] : args;
    const r = spawnSync(commande, complet, { cwd: racine, encoding: 'utf8', timeout: 600000, env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil, CD_BANC_OUTPUT: sortie } });
    const journal = (r.stdout || '') + (r.stderr || '');
    if (r.error) { console.log('Fin du journal Godot avant arrêt : ' + JSON.stringify(journal.slice(0, 2500) + ' [...] ' + journal.slice(-1200))); throw r.error; }
    // Premières erreurs de script en tête du message (la fin du journal ne montre que leurs conséquences).
    const lignes = journal.split('\n');
    const premieres = lignes.map((l, i) => /SCRIPT ERROR/.test(l) ? l + '\n' + (lignes[i + 1] || '') : null).filter(Boolean).slice(0, 6).join('\n');
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, premieres + '\n…\n' + journal.slice(0, 2500) + ' [...] ' + journal.slice(-1200));
    const ligne = journal.split('\n').find(l => l.startsWith('BANC '));
    assert.ok(ligne, 'rapport Godot : ' + journal.slice(-4000));
    const rapport = JSON.parse(ligne.slice('BANC '.length));
    console.log('Banc lisible (Godot) : ' + JSON.stringify(rapport));
    assert.deepEqual(rapport.failures, []);
    assert.equal(r.status, 0, journal.slice(-3000));
    console.log('Captures : ' + sortie);
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
