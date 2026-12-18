'use strict';
// Tris, comparateurs et filtres sur la LETTRE AFFICHÉE du staff (04/12/2026, décision du directeur) : jamais une valeur
// cachée ; à lettre égale, départage par le nom. Carrière Monde en qualités « En fourchette » (la lettre affichée y
// diffère de la valeur cachée) et mission de recruteurs, vrai moteur ; le vrai Godot (tests/godot-tris-lettre.gd)
// vérifie l'Effectif, les rôles, les postes, la recherche ciblée, le marché entre clubs, le rapport, la comparaison...
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const godot = process.env.CD_GODOT_EXECUTABLE;
const racine = path.resolve(__dirname, '..');

test('Tris, comparateurs et filtres sur la lettre affichée (carrière Monde en fourchette)', { skip: !godot && 'SDK Godot requis', timeout: 1500000 }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-tris-profil-'));
  try {
    const jeu = M.ouvrir({ dataDir: profil, mandatoryPress: false, testVm: true });
    try {
      // Joueurs déjà observés pour ce parcours : l'ancienne mission de repérage (la recherche « comme FM » est couverte par
      // tests/recherche-ciblee-fm.cjs et tests/godot-recrutement-recherches).
      jeu.bridge.vm.run('globalThis.nativeAncienneRechercheFM=true');
      let m = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, qualites: 'fourchette' }));
      // Joueurs des autres clubs observés de loin : une vraie mission de recherche (comme tests/recherche-ciblee.cjs).
      const scouts = m.clubLife.rechercheCiblee.recruteurs.map(x => x.id);
      m = jeu.call('scout_mission', { family: 7, position: 12, role: 'centre-perceur', maxAge: 35, minAge: 18, minNote: 0, minPotential: 0, budget: 10000000, maxWage: 100000, confirmed: true, scouts, priority: 'prioritaire' });
      // Seconde mission, à un autre poste : plus de joueurs observés à comparer.
      try { m = jeu.call('scout_mission', { family: 4, position: 9, maxAge: 35, minAge: 18, minNote: 0, minPotential: 0, budget: 10000000, maxWage: 100000, confirmed: true, scouts, priority: 'continue' }); } catch (e) { console.log('Seconde mission refusée : ' + e.message); }
      m = M.jusquAuMatch(jeu, m);
      const rapports = JSON.parse(jeu.call('export').meta.exportText).state.manager.reports || [];
      assert.ok(rapports.length > 0, 'des joueurs observés par nos recruteurs avant le match');
      if (!m.selection.valid) m = jeu.call('auto_lineup');
      if (!m.selection.valid) m = jeu.call('promote_cover', { confirmed: true });
      jeu.call('save');
    } finally { jeu.fermer(); }
    // `--headless` par défaut ; captures : CD_TRIS_GRAPHICS=1 CD_TRIS_OUTPUT=<dossier>.
    const graphique = process.env.CD_TRIS_GRAPHICS === '1';
    const sortie = process.env.CD_TRIS_OUTPUT || '';
    const args = [...(graphique ? [...(process.platform === 'win32' ? [] : ['--display-driver', 'x11']), '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--headless']), '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-tris-lettre.gd')];
    const commande = graphique && process.platform !== 'win32' && !process.env.DISPLAY ? 'xvfb-run' : godot;
    const complet = commande === 'xvfb-run' ? ['-a', '-s', '-screen 0 2560x1440x24', godot, ...args] : args;
    const r = spawnSync(commande, complet, { cwd: racine, encoding: 'utf8', timeout: 1200000, maxBuffer: 64 * 1024 * 1024, env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.env.CD_NODE_EXECUTABLE || process.execPath, CD_GODOT_DATA_DIR: profil, CD_TRIS_OUTPUT: sortie } });
    const journal = (r.stdout || '') + (r.stderr || '');
    if (r.error) { console.log('Fin du journal Godot avant arrêt : ' + journal.slice(-3000)); throw r.error; }
    const lignes = journal.split('\n');
    const premieres = lignes.map((l, i) => /SCRIPT ERROR/.test(l) ? l + '\n' + (lignes[i + 1] || '') : null).filter(Boolean).slice(0, 6).join('\n');
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, premieres + '\n…\n' + journal.slice(-2500));
    for (const l of lignes) if (/^TRIS_LETTRE |^TRIS_LETTRE_CAPTURE |^FAIL: /.test(l)) console.log(l.trim());
    const ligne = lignes.find(l => l.startsWith('TRIS_LETTRE_RAPPORT '));
    assert.ok(ligne, 'rapport Godot : ' + journal.slice(-4000));
    const rapport = JSON.parse(ligne.slice('TRIS_LETTRE_RAPPORT '.length));
    console.log('Tris sur la lettre (Godot) : ' + rapport.controles + ' contrôles, ' + rapport.echecs.length + ' échec(s)');
    assert.deepEqual(rapport.echecs, []);
    assert.equal(r.status, 0, journal.slice(-3000));
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
