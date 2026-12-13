'use strict';
// Centre de formation › Passerelle pro, « disposition 2 » (choix 35 de Léo, 07/12/2026 : grand escalier + registre à
// droite) dans le vrai Godot, carrière world-champ Alder Fen XV (club 102), parcours activés par la vraie commande :
// en 1280 × 720, 1920 × 1080 et 2560 × 1440, page entière dans la fenêtre, aucun texte coupé, textes ≥ 11 px et commandes
// ≥ 24 px, quatre marches, une ligne du registre par jeune pro, un clic sur un visage ouvre sa ligne (Fiche, Prêter).
// Options locales : CD_PASSERELLE_MATCHS=<n> joue n matchs délégués avant (minutes réelles en équipe 1re) ;
// CD_PASSERELLE_PRET=1 prête un jeune prêtable (vraie commande) ; captures : CD_CENTRE_GRAPHICS=1 CD_CENTRE_OUTPUT=<dossier>.
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const godot = process.env.CD_GODOT_EXECUTABLE;
const racine = path.resolve(__dirname, '..');

test('Passerelle pro : escalier et registre entiers aux trois tailles, clic sur un visage', { skip: !godot && 'SDK Godot requis', timeout: 1800000 }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-passerelle-'));
  try {
    const jeu = M.ouvrir({ dataDir: profil, mandatoryPress: false });
    try {
      let model = M.creer(jeu, 102);
      const ap = () => model.clubLife.academyPathways;
      model = jeu.call('academy_activate', { ...ap().context, confirmed: true });
      assert.equal(ap().active, true, 'parcours activés');
      const matchs = Number(process.env.CD_PASSERELLE_MATCHS || 0);
      if (matchs > 0) model = M.jouer(jeu, model, matchs);
      if (process.env.CD_PASSERELLE_PRET === '1') {
        const jeune = ap().seniors.find(p => p.loanEligible), hote = ap().loanClubs[0];
        if (jeune && hote) model = jeu.call('academy_loan', { ...ap().context, playerId: jeune.id, to: hote.id });
      }
      jeu.call('save');
    } finally { jeu.fermer(); }
    const sortie = process.env.CD_CENTRE_OUTPUT || '';
    if (sortie) fs.mkdirSync(sortie, { recursive: true });
    const graphique = process.env.CD_CENTRE_GRAPHICS === '1';
    const args = [...(graphique ? [...(process.platform === 'win32' ? [] : ['--display-driver', 'x11']), '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1280x720'] : ['--headless']), '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-centre-passerelle.gd')];
    const commande = graphique && process.platform !== 'win32' && !process.env.DISPLAY ? 'xvfb-run' : godot;
    const complet = commande === 'xvfb-run' ? ['-a', '-s', '-screen 0 2560x1440x24', godot, ...args] : args;
    const r = spawnSync(commande, complet, { cwd: racine, encoding: 'utf8', timeout: 600000, env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil, CD_CENTRE_OUTPUT: sortie } });
    const journal = (r.stdout || '') + (r.stderr || '');
    if (r.error) throw r.error;
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-3000));
    const ligne = journal.split('\n').find(l => l.startsWith('PASSERELLE '));
    assert.ok(ligne, 'rapport Godot : ' + journal.slice(-2000));
    const rapport = JSON.parse(ligne.slice('PASSERELLE '.length));
    console.log('Passerelle pro (Godot) : ' + JSON.stringify(rapport));
    assert.deepEqual(rapport.failures, []);
    for (const t of ['1280x720', '1920x1080', '2560x1440']) assert.ok(rapport.mesures[t], 'mesure en ' + t);
    assert.equal(r.status, 0, journal.slice(-3000));
    if (sortie) console.log('Captures : ' + sortie);
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
