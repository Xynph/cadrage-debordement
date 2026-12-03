'use strict';
// Préparation du match, dossier adverse : forme de l'adversaire en pastilles V/N/D (confrontations directes,
// mêmes rencontres et même ordre que « Les faits récents »). Carrière world-champ, deux matchs joués (délégués)
// avant de découvrir un nouvel adversaire, puis dossier de retour préparé avec trois scores connus.
// Captures (affichage graphique) : CD_CONFR_GRAPHICS=1 CD_CONFR_OUTPUT=<dossier>.
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const vm = require('node:vm');
const M = require('./helpers/carriere-monde.cjs');
const godot = process.env.CD_GODOT_EXECUTABLE;
const racine = path.resolve(__dirname, '..');

function projeterRetour(jeu, contexte, model) {
  const club = model.club.id;
  const adversaire = model.decisions.preparation.opponent.id;
  // S.history est chronologique. Les scores vont du plus ancien (D) au plus récent (V à l'extérieur).
  const historique = [
    { pair: [club, adversaire], score: [10, 16], tries: [1, 1], round: 0, phase: 'league' },
    { pair: [club, adversaire], score: [12, 12], tries: [0, 0], round: 1, phase: 'league' },
    { pair: [adversaire, club], score: [17, 24], tries: [2, 3], round: 1, phase: 'league' },
  ];
  vm.runInContext(`S.history.push(...${JSON.stringify(historique)})`, contexte, { timeout: 120000 });
  try { return jeu.call('snapshot'); }
  finally { vm.runInContext(`S.history.length -= ${historique.length}`, contexte, { timeout: 120000 }); }
}

test('Préparation : confrontations directes en pastilles V/N/D', { skip: !godot && 'SDK Godot requis', timeout: 900000 }, ({ mock }) => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-confr-'));
  try {
    // Récupère le contexte de la carrière pour préparer la projection, avec les gardes normales du worker.
    const creationVm = mock.method(vm, 'createContext');
    let jeu, contexte;
    try {
      jeu = M.ouvrir({ dataDir: profil, mandatoryPress: false });
      contexte = creationVm.mock.calls.find(({ arguments: [global] }) => global?.CDNativeHeadless === true)?.result;
    }
    finally { creationVm.mock.restore(); }
    let attendu = [];
    const retour = path.join(profil, 'confrontations-retour.json');
    try {
      assert.ok(contexte && vm.isContext(contexte), 'contexte de la carrière Monde');
      let m = M.creer(jeu, 102);
      m = M.jouer(jeu, m, 2);
      m = M.jusquAuMatch(jeu, m);
      const recent = m.decisions?.preparation?.headToHead;
      assert.deepEqual(recent, [], 'le troisième adversaire est inédit dans cette carrière Monde');
      attendu = recent.slice(0, 5).filter(r => Array.isArray(r.score) && r.score.length === 2).map(r => { const a = r.score[r.side || 0], b = r.score[1 - (r.side || 0)]; return a > b ? 'V' : a < b ? 'D' : 'N'; });
      jeu.call('save');
      const projete = projeterRetour(jeu, contexte, m);
      assert.equal(projete.decisions?.preparation?.headToHead?.length, 3, "le dossier de retour porte les trois confrontations");
      fs.writeFileSync(retour, JSON.stringify(projete));
    } finally { jeu.fermer(); }
    const sortie = process.env.CD_CONFR_OUTPUT || fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-confr-captures-'));
    fs.mkdirSync(sortie, { recursive: true });
    const graphique = process.env.CD_CONFR_GRAPHICS === '1';
    const args = [...(graphique ? ['--display-driver', 'x11', '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--headless']), '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-confrontations-directes.gd')];
    const commande = graphique && !process.env.DISPLAY ? 'xvfb-run' : godot;
    const complet = commande === 'xvfb-run' ? ['-a', '-s', '-screen 0 1920x1080x24', godot, ...args] : args;
    const r = spawnSync(commande, complet, { cwd: racine, encoding: 'utf8', timeout: 300000, env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil, CD_CONFR_OUTPUT: sortie, CD_CONFR_RETOUR: retour } });
    const journal = (r.stdout || '') + (r.stderr || '');
    if (r.error) throw r.error;
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-3000));
    const ligne = journal.split('\n').find(l => l.startsWith('CONFR '));
    assert.ok(ligne, 'rapport Godot : ' + journal.slice(-2000));
    const rapport = JSON.parse(ligne.slice('CONFR '.length));
    console.log('Forme adverse (Godot) : ' + JSON.stringify(rapport) + ' ; attendu (moteur) : ' + attendu.join(''));
    assert.deepEqual(rapport.failures, []);
    assert.deepEqual(rapport.pastilles, attendu);
    assert.deepEqual(rapport.pastillesRetour, ['V', 'N', 'D'], 'au retour, les trois confrontations s’affichent dans l’ordre du dossier');
    assert.equal(r.status, 0, journal.slice(-3000));
    console.log('Captures : ' + sortie);
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
