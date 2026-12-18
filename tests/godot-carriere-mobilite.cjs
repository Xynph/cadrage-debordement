'use strict';
// Carrière › « Mobilité et recrutement » (choix 48 du 07/12/2026 : carte du monde en points déplaçable + postes
// ouverts), carrière world-champ (club 102), candidatures activées par l'interrupteur : 2560 × 1440, 1920 × 1080 et
// 1280 × 720 (onglet entier, aucun texte coupé, textes ≥ 11 px, commandes ≥ 24 px, carte glissée et zoomée), club
// choisi depuis la liste et la carte, petites fenêtres. Captures : CD_MOBILITE_GRAPHICS=1 CD_MOBILITE_OUTPUT=<dossier>.
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const godot = process.env.CD_GODOT_EXECUTABLE;
const racine = path.resolve(__dirname, '..');

test('Carrière › Mobilité : carte du monde déplaçable et postes ouverts', { skip: !godot && 'SDK Godot requis', timeout: 900000 }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-mobilite-'));
  try {
    const jeu = M.ouvrir({ dataDir: profil, mandatoryPress: false, testVm: true });
    try {
      // Le Carnet liste les rapports datés (notes chiffrées) que seule l'ancienne mission de repérage produit : avec la
      // recherche « comme FM » (décision du 17/12/2026), un joueur trouvé n'a ni note ni rapport tant qu'il n'est pas observé
      // (couverte par tests/recherche-ciblee-fm.cjs et tests/godot-recrutement-recherches). Même méthode que
      // tests/godot-une-seule-note.cjs et tests/godot-tris-lettre.cjs.
      jeu.bridge.vm.run('globalThis.nativeAncienneRechercheFM=true');
      let m = M.creer(jeu, 102);
      // Vrais rapports datés : missions de recherche ciblée des recruteurs, terminées avant le premier match.
      const scouts = m.clubLife.rechercheCiblee.recruteurs.map(x => x.id);
      // Trois missions en file (une semaine chacune) : plus de huit rapports, pour lire « les huit plus récents ».
      for (const [position, role] of [[12, 'centre-perceur'], [13, null], [12, null]]) {
        m = jeu.call('scout_mission', { family: 7, position, ...(role ? { role } : {}), maxAge: 35, minAge: 18, minNote: 0, minPotential: 0, budget: 10000000, maxWage: 100000, confirmed: true, scouts, priority: 'prioritaire' });
      }
      m = M.jusquAuMatch(jeu, m);
      const rapports = JSON.parse(jeu.call('export').meta.exportText).state.manager.reports || [];
      assert.ok(rapports.length > 8, 'plus de huit rapports datés (' + rapports.length + ')');
      if (!m.selection.valid) m = jeu.call('auto_lineup');
      if (!m.selection.valid) m = jeu.call('promote_cover', { confirmed: true });
      jeu.call('save');
    } finally { jeu.fermer(); }
    const sortie = process.env.CD_MOBILITE_OUTPUT || fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-mobilite-captures-'));
    fs.mkdirSync(sortie, { recursive: true });
    const graphique = process.env.CD_MOBILITE_GRAPHICS === '1';
    const args = [...(graphique ? [...(process.platform === 'win32' ? [] : ['--display-driver', 'x11']), '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--headless']), '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-carriere-mobilite.gd')];
    const commande = graphique && process.platform !== 'win32' && !process.env.DISPLAY ? 'xvfb-run' : godot;
    const complet = commande === 'xvfb-run' ? ['-a', '-s', '-screen 0 2560x1440x24', godot, ...args] : args;
    const r = spawnSync(commande, complet, { cwd: racine, encoding: 'utf8', timeout: 400000, env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil, CD_MOBILITE_OUTPUT: sortie } });
    const journal = (r.stdout || '') + (r.stderr || '');
    if (r.error) throw r.error;
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-3000));
    const ligne = journal.split('\n').find(l => l.startsWith('MOBILITE '));
    assert.ok(ligne, 'rapport Godot : ' + journal.slice(-2000));
    const rapport = JSON.parse(ligne.slice('MOBILITE '.length));
    console.log('Mobilité (Godot) : ' + JSON.stringify(rapport));
    assert.deepEqual(rapport.failures, []);
    for (const t of ['2560x1440', '1920x1080', '1280x720']) assert.ok(rapport.mesures[t], 'mesure en ' + t);
    assert.equal(r.status, 0, journal.slice(-3000));
    console.log('Captures : ' + sortie);
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
