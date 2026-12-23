'use strict';
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');

// CD_CAPTURE_DIR : rendu réel (bureau caché) et captures 1280 / 1920 ; sinon sans affichage.
const lancer = (marque) => {
  const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-calentr-'));
  const affichage = process.env.CD_CAPTURE_DIR ? ['--rendering-driver', 'opengl3'] : ['--headless'];
  const result = spawnSync(process.env.CD_GODOT_EXECUTABLE, [
    ...affichage, '--audio-driver', 'Dummy', '--max-fps', '120', '--path', 'native/godot',
    '--script', path.resolve(__dirname, 'godot-calendrier-entrainement.gd'),
  ], {
    // Carrière à vrais choix : créée comme par le jeu (worker.cjs, partieJoueur), le harnais « historique » la crée sans.
    env: { ...process.env, CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_DATA_DIR: profile,
      ...(marque ? { CD_HARNAIS_FEUILLE_HISTORIQUE: '0', CD_FORMATION_MARQUE: '1' } : { CD_HARNAIS_FEUILLE_HISTORIQUE: '1', CD_FORMATION_MARQUE: '0' }) },
    encoding: 'utf8', windowsHide: true, timeout: 150000,
  });
  const output = (result.stdout || '') + (result.stderr || '');
  console.log(output.trim());
  fs.rmSync(profile, { recursive: true, force: true });
  if (result.error) throw result.error;
  assert.equal(result.status, 0, output);
  assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error|ERROR:/);
};
const skip = !process.env.CD_GODOT_EXECUTABLE && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent';
test('Calendrier d’entraînement : glisser permis et refusé, créneau, retirer, adjoint, ligne d’effets, 1280 / 1920', { skip }, () => lancer(false));
test('Calendrier d’entraînement, carrière à vrais choix : « ½ » puis séance éteinte, part annoncée au créneau', { skip }, () => lancer(true));
