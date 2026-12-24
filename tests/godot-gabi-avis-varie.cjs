'use strict';
// « Gabi a toujours le même avis » (retour d'un testeur, 16/12/2026) : conseils de fatigue et avis d'écran variés selon la
// situation (godot-gabi-avis-varie.gd), sur un vrai modèle de carrière Monde. Ignorée sans SDK.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const {spawnSync} = require('node:child_process');
const {test} = require('node:test');
const Monde = require('./helpers/carriere-monde.cjs');

const godot = process.env.CD_GODOT_EXE || process.env.CD_GODOT_EXECUTABLE;

test('Gabi : avis variés selon la situation, parfois contraires', {skip: !godot && 'SDK Godot requis', timeout: 600000}, () => {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-gabi-varie-'));
  const modele = path.join(root, 'modele.json');
  const jeu = Monde.ouvrir({hebdomadaire: true, dataDir: path.join(root, 'data')});
  try {
    fs.writeFileSync(modele, JSON.stringify(Monde.jusquAuMatch(jeu, Monde.creer(jeu))));
  } finally { jeu.fermer(); }
  const result = spawnSync(godot, ['--headless', '--audio-driver', 'Dummy', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'godot-gabi-avis-varie.gd')], {
    encoding: 'utf8', windowsHide: true, timeout: 180000,
    env: {...process.env, CD_GABI_VARIE_MODELE: modele},
  });
  const log = (result.stdout || '') + (result.stderr || '');
  fs.rmSync(root, {recursive: true, force: true});
  console.log(log);
  assert.equal(result.status, 0, log);
  assert.match(log, /GABI_AVIS_VARIE \d+ controles, 0 echec/);
  assert.doesNotMatch(log, /SCRIPT ERROR/);
});
