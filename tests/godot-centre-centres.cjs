'use strict';
// Formation › Centre › onglet « Centres » (choix 47 du 07/12/2026 : carte du monde en points déplaçable + registre par
// pays), carrière world-champ (club 102), parcours activés : 2560 × 1440, 1920 × 1080 et 1280 × 720 (onglet entier,
// textes ≥ 11 px, commandes ≥ 24 px, carte glissée, zoomée, recentrée, pastille cliquée = liste du pays), puis
// observation d'un centre depuis sa ligne. Captures (affichage graphique) : CD_CENTRES_GRAPHICS=1 CD_CENTRES_OUTPUT=<dossier>.
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const godot = process.env.CD_GODOT_EXECUTABLE;
const racine = path.resolve(__dirname, '..');

test('Centre › Centres : carte du monde déplaçable et registre par pays', { skip: !godot && 'SDK Godot requis', timeout: 900000 }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-centres-'));
  try {
    const jeu = M.ouvrir({ dataDir: profil, mandatoryPress: false });
    try { M.creer(jeu, 102); jeu.call('save'); } finally { jeu.fermer(); }
    const sortie = process.env.CD_CENTRES_OUTPUT || fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-centres-captures-'));
    fs.mkdirSync(sortie, { recursive: true });
    const graphique = process.env.CD_CENTRES_GRAPHICS === '1';
    const args = [...(graphique ? [...(process.platform === 'win32' ? [] : ['--display-driver', 'x11']), '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--headless']), '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-centre-centres.gd')];
    const commande = graphique && process.platform !== 'win32' && !process.env.DISPLAY ? 'xvfb-run' : godot;
    const complet = commande === 'xvfb-run' ? ['-a', '-s', '-screen 0 2560x1440x24', godot, ...args] : args;
    const r = spawnSync(commande, complet, { cwd: racine, encoding: 'utf8', timeout: 400000, env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil, CD_CENTRES_OUTPUT: sortie } });
    const journal = (r.stdout || '') + (r.stderr || '');
    if (r.error) throw r.error;
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-3000));
    const ligne = journal.split('\n').find(l => l.startsWith('CENTRES '));
    assert.ok(ligne, 'rapport Godot : ' + journal.slice(-2000));
    const rapport = JSON.parse(ligne.slice('CENTRES '.length));
    console.log('Centres (Godot) : ' + JSON.stringify(rapport));
    assert.deepEqual(rapport.failures, []);
    for (const t of ['2560x1440', '1920x1080', '1280x720']) assert.ok(rapport.mesures[t], 'mesure en ' + t);
    assert.equal(r.status, 0, journal.slice(-3000));
    console.log('Captures : ' + sortie);
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});

// Division d'un centre = division courante de son club (montées et descentes), pas celle du registre de départ
// (vérificateur du 08/12/2026 : 6 centres faux en saison 2, graine 7). Sans Godot : projection du vrai moteur.
test('Centre › Centres : division courante après une montée et une descente', { timeout: 300000 }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-centres-div-'));
  try {
    const jeu = M.ouvrir({ dataDir: profil, testVm: true, mandatoryPress: false });
    try {
      let model = M.creer(jeu, 102);
      model = jeu.call('academy_activate', { ...model.clubLife.academyPathways.context, confirmed: true });
      const vm = jeu.bridge.vm;
      // Échange un club de l'Élite et un club de l'Accession (hors club du joueur), comme une montée / descente.
      const echange = vm.run(`(()=>{const L=S.worldMode.leagues,a=L.elite.members.find(id=>id!==S.club),b=L.accession.members.find(id=>id!==S.club);
        L.elite.members[L.elite.members.indexOf(a)]=b;L.accession.members[L.accession.members.indexOf(b)]=a;return [a,b];})()`);
      model = jeu.call('snapshot');
      const centres = model.clubLife.academyPathways.centers;
      const ligue = id => (centres.find(c => c.clubId === id) || {}).league;
      assert.equal(ligue(echange[0]), 'accession', 'club descendu : centre en Accession');
      assert.equal(ligue(echange[1]), 'elite', 'club monté : centre en Élite');
      for (const c of centres.filter(c => c.clubId != null && c.league)) {
        const courante = vm.run(`CDWorldCareer.leagueId(S,${JSON.stringify(c.clubId)})`);
        if (courante !== 'guest') assert.equal(c.league, courante, 'division courante du centre ' + c.name);
      }
    } finally { jeu.fermer(); }
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
