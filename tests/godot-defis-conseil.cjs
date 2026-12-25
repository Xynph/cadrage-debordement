'use strict';
// Défi du conseil à l'écran (tuiles chiffres, six genres réels) dans le vrai Godot : voir godot-defis-conseil.gd.
// CD_DEFI_CAPTURES=<dossier> : écrit les captures (1920×1080, 2560×1440, 1280×720) ; sans lui, contrôles seuls (headless).
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');

// Une des carrières de la suite, dans son propre processus (--part <genre ou mi-saison> <fichier>).
function part(nom, fichier) {
  if (nom === 'mi-saison') {
    const { ouvrir, creer, jouer } = require('./helpers/carriere-monde.cjs');
    const jeu = ouvrir({ testVm: true, hebdomadaire: true, rapide: true, seed: Number(process.env.CD_GODOT_SEED) });
    try { fs.writeFileSync(fichier, JSON.stringify(jouer(jeu, creer(jeu, 0), 14))); } finally { jeu.fermer(); }
    return;
  }
  const r = require('./helpers/defis-conseil-vrais.cjs').defiDuGenre(nom);
  try { fs.writeFileSync(fichier, JSON.stringify({ obtenu: r.obtenu, vue: r.vue })); } finally { r.jeu.fermer(); }
}

if (process.argv[2] === '--part') part(process.argv[3], process.argv[4]);
else test('Défi du conseil : Bureau et Club, six vrais défis du moteur', { skip: !process.env.CD_GODOT_EXECUTABLE && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent' }, async () => {
  const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-defi-'));
  const env = { ...process.env, CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_SEED: process.env.CD_GODOT_SEED || '7', CD_GODOT_SELF_TEST: '0', CD_GODOT_DATA_DIR: profile };
  // Sept carrières indépendantes, chacune dans son processus, deux à la fois : la mi-saison (CD_DEFI_MODELE) et les vrais défis du
  // moteur, un par genre (aucun défi fabriqué) : l'écran les affiche tels quels.
  const H = require('./helpers/defis-conseil-vrais.cjs'), { lancer, deuxALaFois } = require('./helpers/deux-a-la-fois.cjs');
  env.CD_DEFI_MODELE = path.join(profile, 'mi-saison.json');
  const lus = await deuxALaFois(['mi-saison', ...H.GENRES], async part => {
    const fichier = part === 'mi-saison' ? env.CD_DEFI_MODELE : path.join(profile, 'defi-' + part + '.json');
    const r = await lancer(process.execPath, [__filename, '--part', part, fichier], { env });
    assert.equal(r.status, 0, 'carrière « ' + part + ' » : ' + (r.error?.message || r.signal || '') + r.output.slice(-3000));
    if (part === 'mi-saison') return null;
    const { obtenu, vue } = JSON.parse(fs.readFileSync(fichier, 'utf8'));
    assert.deepEqual(obtenu, [part]);
    return [part, vue];
  });
  const vrais = Object.fromEntries(lus.filter(Boolean));
  env.CD_DEFI_VRAIS = path.join(profile, 'defis-vrais.json');
  fs.writeFileSync(env.CD_DEFI_VRAIS, JSON.stringify(vrais));
  const argv = ['--audio-driver', 'Dummy', '--max-fps', '120', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'godot-defis-conseil.gd')];
  if (!process.env.CD_DEFI_CAPTURES) argv.unshift('--headless');
  const result = spawnSync(process.env.CD_GODOT_EXECUTABLE, argv, { env, encoding: 'utf8', windowsHide: true, timeout: 900000 });
  const output = (result.stdout || '') + (result.stderr || '');
  fs.writeFileSync(path.join(profile, 'godot.log'), output);
  console.log(output.trim().split('\n').filter(l => /DEFI|FAIL|ERROR/.test(l)).join('\n'));
  if (result.error) throw result.error;
  assert.equal(result.status, 0, output.slice(-6000));
  assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error|ERROR:/);
});
