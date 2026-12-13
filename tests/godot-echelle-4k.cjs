'use strict';
// Échelle de Gabi (bulle flottante), des entretiens et de la causerie : 1 jusqu'à 2560 × 1440, 1,5 en 3840 × 2160
// (même règle que la coque). Carrière Monde réelle ; exécution native Godot, ignorée sans SDK (CD_GODOT_EXE ou CD_GODOT_EXECUTABLE).
// Gabi + entretien dans une exécution, la causerie dans une autre (l'entretien est une scène obligatoire).
// Captures (hors CI) : CD_ECHELLE_CAPTURES=<dossier> et CD_ECHELLE_ETIQUETTE=<avant|apres> sous un affichage réel.
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const assert = require('node:assert/strict');
const {spawnSync} = require('node:child_process');
const godot = process.env.CD_GODOT_EXE || process.env.CD_GODOT_EXECUTABLE;
if (!godot) { console.log('SKIP godot-echelle-4k.cjs : SDK Godot absent (CD_GODOT_EXE ou CD_GODOT_EXECUTABLE).'); process.exit(0); }
const root = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-echelle-4k-'));
for (const parties of ['gabi,entretien', 'causerie']) {
  const result = spawnSync(godot, [...(process.env.CD_ECHELLE_CAPTURES ? [] : ['--headless']), '--max-fps', '120', '--audio-driver', 'Dummy', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'godot-echelle-4k.gd')], {
    windowsHide: true, encoding: 'utf8', timeout: 420000,
    env: {...process.env, CD_GODOT_SELF_TEST: '0', CD_NODE_EXECUTABLE: process.execPath, CD_ECHELLE_PARTIES: parties, CD_GODOT_DATA_DIR: path.join(root, 'PrototypeGodot-' + parties.replace(',', '-'))},
  });
  const log = (result.stdout || '') + (result.stderr || '');
  fs.writeFileSync(path.join(root, 'godot-' + parties.replace(',', '-') + '.log'), log);
  console.log(log);
  if (result.error) throw result.error;
  assert.equal(result.status, 0, log);
  assert.match(log, /ECHELLE_4K \d+ controles, 0 echec/);
  assert.doesNotMatch(log, /SCRIPT ERROR|Parse Error/);
}
