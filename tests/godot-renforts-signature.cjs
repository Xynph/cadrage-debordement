'use strict';
// Renforts d'urgence dans le vrai jeu : la confirmation de la Composition (LineupCover.confirm) signe réellement
// les Espoirs ou le joker du devis. Le moteur prépare une feuille incomplète (blessures), le vrai jeu l'importe,
// ouvre la confirmation, clique « Confirmer » et vérifie les contrats signés.
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { spawnSync } = require('node:child_process');
const Monde = require('./helpers/carriere-monde.cjs');
const godot = process.env.CD_GODOT_EXE || process.env.CD_GODOT_EXECUTABLE;

test('Renforts d\'urgence : la confirmation du vrai jeu signe le devis', { skip: !godot && 'SDK Godot requis' }, () => {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-renforts-'));
  const sauvegarde = path.join(root, 'renforts.json');
  const jeu = Monde.ouvrir({ hebdomadaire: true, testVm: true });
  let devis;
  try {
    Monde.creer(jeu, 0);
    const { run } = jeu.bridge.vm;
    run('for (const p of club().players) if (slotEligible(p, 0) || benchEligible(p, 1)) p.injury = 2; repairSheet();');
    devis = JSON.parse(run('JSON.stringify(nativeModel().selection.coverage)'));
    assert.ok(devis.slots.length >= 1 && devis.places >= devis.slots.length, 'devis de renforts disponible');
    fs.writeFileSync(sauvegarde, jeu.call('export').meta.exportText);
  } finally { jeu.fermer(); }
  const result = spawnSync(godot, ['--headless', '--max-fps', '120', '--audio-driver', 'Dummy', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'godot-renforts-signature.gd')], {
    windowsHide: true, encoding: 'utf8', timeout: 240000,
    env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: path.join(root, 'PrototypeGodot'), CD_RENFORTS_SAUVEGARDE: sauvegarde },
  });
  const log = (result.stdout || '') + (result.stderr || '');
  fs.rmSync(root, { recursive: true, force: true });
  if (result.error) { console.log(log); throw result.error; }
  assert.equal(result.status, 0, log);
  assert.match(log, /RENFORTS_SIGNATURE \d+ controles, 0 echec/, log);
  assert.doesNotMatch(log, /SCRIPT ERROR|Parse Error/, log);
});
