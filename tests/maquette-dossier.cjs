'use strict';

// Capture native sous Linux : TEMP, CD_GODOT_EXECUTABLE et CD_CAPTURE_DOSSIER.
// Xvfb et xauth sont nécessaires. Le serveur graphique de la session n'est jamais utilisé.
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs');
const path = require('node:path');

const racine = path.resolve(__dirname, '..');
const tailles = ['1280x720', '1440x900', '2560x1440'];
const etats = ['actuel', 'rangs', 'ville'];

function main() {
  assert.equal(process.platform, 'linux', 'La capture invisible requiert Linux et xvfb-run.');
  const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
  assert.ok(godot, 'CD_GODOT_EXECUTABLE doit désigner le SDK Godot.');
  assert.ok(process.env.CD_CAPTURE_DOSSIER, 'CD_CAPTURE_DOSSIER doit désigner le dossier des PNG.');
  const temp = process.env.TEMP;
  assert.ok(temp && path.isAbsolute(temp), 'TEMP doit désigner un dossier temporaire absolu.');
  const captures = path.resolve(process.env.CD_CAPTURE_DOSSIER);
  const profil = fs.mkdtempSync(path.join(temp, 'rl27-maquette-dossier-'));
  try {
    fs.mkdirSync(captures, { recursive: true });
    const resultat = spawnSync('xvfb-run', [
      '-a', '-s', '-screen 0 2560x1440x24', godot,
      '--display-driver', 'x11', '--rendering-method', 'gl_compatibility', '--audio-driver', 'Dummy',
      '--windowed', '--position', '0,0', '--resolution', tailles[0], '--max-fps', '60', '--quit-after', '10800',
      '--log-file', path.join(profil, 'godot.log'), '--path', 'native/godot',
      '--script', path.join(__dirname, 'maquette-dossier.gd'),
    ], {
      cwd: racine,
      encoding: 'utf8',
      timeout: 210000,
      env: {
        PATH: process.env.PATH || '/usr/bin:/bin',
        LANG: process.env.LANG || 'C.UTF-8',
        TMPDIR: profil,
        XDG_DATA_HOME: path.join(profil, 'data'),
        XDG_CONFIG_HOME: path.join(profil, 'config'),
        XDG_CACHE_HOME: path.join(profil, 'cache'),
        XDG_STATE_HOME: path.join(profil, 'state'),
        XDG_RUNTIME_DIR: profil,
        CD_GODOT_DATA_DIR: path.join(profil, 'carriere'),
        CD_GODOT_INTRO: '0',
        CD_GODOT_SEED: '4242',
        CD_NODE_EXECUTABLE: process.execPath,
        CD_CAPTURE_DOSSIER: captures,
      },
    });
    const sortie = resultat.stdout || '';
    const erreurs = resultat.stderr || '';
    process.stdout.write(sortie);
    process.stderr.write(erreurs);
    if (resultat.error) throw resultat.error;
    assert.doesNotMatch(sortie + erreurs, /SCRIPT ERROR|Parse Error/, 'Erreur de script Godot.');
    assert.equal(resultat.status, 0, 'Échec de la capture Godot.');
    const rapports = sortie.split(/\r?\n/).filter(ligne => ligne.startsWith('MAQUETTE '));
    assert.deepEqual(rapports, tailles.flatMap(taille => etats.map(etat => `MAQUETTE dossier-${etat}-${taille} OK`)));
  } finally {
    fs.rmSync(profil, { recursive: true, force: true });
  }
}

try {
  main();
} catch (erreur) {
  console.error(erreur.message);
  process.exitCode = 1;
}
