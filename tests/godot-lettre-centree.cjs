'use strict';
// Lettre de Niveau centrée dans son rond (demande de Léo du 04/12/2026 : « la lettre est souvent un peu basse dans le
// cercle »). Le vrai moteur amène une carrière Monde (club 102) au jour de match ; le vrai Godot ouvre l'Effectif, la
// Composition (terrain, banc, candidats), la carte joueur, la mini-fiche, la fiche joueur, la fiche d'un autre club et
// la fenêtre Équipe du direct, à 1280 × 720, 1920 × 1080 et 2560 × 1440 ; tests/godot-lettre-centree.gd mesure, pour
// chaque pastille-lettre, l'écart entre le centre de l'encre réelle des glyphes et le centre du rond.
// `--headless` par défaut ; affichage graphique (captures, zooms et contrôle par les pixels) : CD_LETTRE_GRAPHICS=1
// CD_LETTRE_OUTPUT=<dossier>.
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const godot = process.env.CD_GODOT_EXECUTABLE;
const racine = path.resolve(__dirname, '..');

test('Lettre de Niveau centrée dans son rond, partout et à toute taille (carrière Monde)', { skip: !godot && 'SDK Godot requis', timeout: 1500000 }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-lettre-profil-'));
  try {
    const jeu = M.ouvrir({ dataDir: profil, mandatoryPress: false });
    // Un match joué d’abord : la fiche d’un autre club se mesure chez cet adversaire, dont des joueurs sont observés (un
    // club jamais observé n’a aucun Niveau, donc aucune pastille : Léo, 09/12/2026).
    let adversaire;
    try {
      let m = M.jusquAuMatch(jeu, M.creer(jeu, 102));
      adversaire = m.next.pair.find(club => club !== m.club.id);
      m = M.jusquAuMatch(jeu, M.jusquALaSemaineSuivante(jeu, M.jouerLeMatch(jeu, m)));
      if (!m.selection.valid) m = jeu.call('auto_lineup');
      if (!m.selection.valid) m = jeu.call('promote_cover', { confirmed: true });
      jeu.call('save');
    } finally { jeu.fermer(); }
    const graphique = process.env.CD_LETTRE_GRAPHICS === '1';
    const sortie = process.env.CD_LETTRE_OUTPUT || '';
    if (sortie) fs.mkdirSync(sortie, { recursive: true });
    const args = [...(graphique ? [...(process.platform === 'win32' ? [] : ['--display-driver', 'x11']), '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--headless']), '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-lettre-centree.gd')];
    const commande = graphique && process.platform !== 'win32' && !process.env.DISPLAY ? 'xvfb-run' : godot;
    const complet = commande === 'xvfb-run' ? ['-a', '-s', '-screen 0 2560x1440x24', godot, ...args] : args;
    const r = spawnSync(commande, complet, { cwd: racine, encoding: 'utf8', timeout: 1200000, maxBuffer: 64 * 1024 * 1024, env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.env.CD_NODE_EXECUTABLE || process.execPath, CD_GODOT_DATA_DIR: profil, CD_LETTRE_OUTPUT: sortie, CD_LETTRE_ADVERSAIRE: String(adversaire) } });
    const journal = (r.stdout || '') + (r.stderr || '');
    fs.writeFileSync(path.join(profil, 'godot.log'), journal);
    if (r.error) { console.log('Fin du journal Godot avant arrêt : ' + journal.slice(-3000)); throw r.error; }
    const lignes = journal.split('\n');
    const premieres = lignes.map((l, i) => /SCRIPT ERROR/.test(l) ? l + '\n' + (lignes[i + 1] || '') : null).filter(Boolean).slice(0, 6).join('\n');
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, premieres + '\n…\n' + journal.slice(-2500));
    for (const l of lignes) if (/^LETTRE_ECART |^LETTRE_PIXELS |^LETTRE_PIXEL_HORS |^LETTRE_ZOOM /.test(l)) console.log(l.trim());
    const ligne = lignes.find(l => l.startsWith('LETTRE '));
    assert.ok(ligne, 'rapport Godot : ' + journal.slice(-4000));
    const rapport = JSON.parse(ligne.slice('LETTRE '.length));
    console.log('Lettre centrée (Godot) : ' + rapport.controles + ' contrôles, ' + rapport.echecs.length + ' échec(s)');
    assert.deepEqual(rapport.echecs, []);
    assert.equal(r.status, 0, journal.slice(-3000));
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
