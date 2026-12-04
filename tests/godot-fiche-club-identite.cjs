'use strict';
// Fiche d'un autre club dans le vrai jeu Godot (carrière Monde) : l'onglet Effectif montre la nationalité et le
// nombre de sélections de chaque joueur (plus aucun « — » dans ces colonnes) ; le nom d'un joueur ouvre son dossier.
// 1280 × 720 et 2560 × 1440.
// Captures (CD_FICHE_CAPTURES=1) : fiche-club-identite-<taille>-effectif / -joueur (.png) dans CD_FICHE_OUTPUT.
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const { createBridge } = require('../native/engine/worker.cjs');
const godot = process.env.CD_GODOT_EXECUTABLE;
const racine = path.resolve(__dirname, '..');

// Profil préparé par le vrai moteur : carrière Monde neuve (club 0), enregistrée.
function preparer(profil) {
  const bridge = createBridge({ dataDir: profil, seed: 4242, now: 1794315600000 });
  let id = 0;
  const call = (command, payload = {}) => { const r = bridge.handle({ id: ++id, command, payload }); assert.equal(r.ok, true, command + ' : ' + r.error); return r.model; };
  try { call('new_career', { mode: 'world-champ', club: 0 }); call('save'); } finally { bridge.close(); }
}

function lancer(profil, sortie, largeur, hauteur, captures) {
  const linux = process.platform === 'linux';
  const affichage = linux ? 'x11' : process.platform === 'darwin' ? 'macos' : 'windows';
  const args = ['--display-driver', affichage, '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', largeur + 'x' + hauteur, '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-fiche-club-identite.gd')];
  const commande = linux && !process.env.DISPLAY ? 'xvfb-run' : godot;
  const complet = commande === 'xvfb-run' ? ['-a', '-s', '-screen 0 ' + largeur + 'x' + hauteur + 'x24', godot, ...args] : args;
  const r = spawnSync(commande, complet, { cwd: racine, encoding: 'utf8', timeout: 600000, windowsHide: true, env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil, CD_FICHE_OUTPUT: sortie, CD_FICHE_SIZE: largeur + 'x' + hauteur, CD_FICHE_CAPTURE: captures ? '1' : '0' } });
  const journal = (r.stdout || '') + (r.stderr || '');
  if (r.error) throw new Error(r.error.message + '\n' + journal.slice(-4000));
  assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-4000));
  const ligne = journal.split('\n').find(l => l.startsWith('FICHE_CLUB_IDENTITE '));
  assert.ok(ligne, 'rapport Godot\n' + journal.slice(-4000));
  const rapport = JSON.parse(ligne.slice('FICHE_CLUB_IDENTITE '.length));
  assert.deepEqual(rapport.failures, [], journal.slice(-2000));
  assert.equal(r.status, 0, journal.slice(-3000));
  return rapport;
}

test('Fiche club (Godot, Monde) : nationalité et sélections dans l’Effectif, dossier du joueur', { skip: !godot && 'SDK Godot requis' }, () => {
  const sortie = process.env.CD_FICHE_OUTPUT || fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-fiche-club-identite-ui-'));
  fs.mkdirSync(sortie, { recursive: true });
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-fiche-club-identite-'));
  try {
    preparer(profil);
    const captures = process.env.CD_FICHE_CAPTURES === '1';
    for (const [l, h] of [[1280, 720], [2560, 1440]]) {
      const copie = profil + '-' + l;
      fs.rmSync(copie, { recursive: true, force: true }); fs.cpSync(profil, copie, { recursive: true });
      try { console.log(l + 'x' + h + ' : ' + JSON.stringify(lancer(copie, sortie, l, h, captures).mesures)); }
      finally { fs.rmSync(copie, { recursive: true, force: true }); }
    }
    if (captures) console.log('captures : ' + sortie);
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
