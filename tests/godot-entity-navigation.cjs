'use strict';
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const assert = require('node:assert/strict');
const { createHash } = require('node:crypto');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');

function empreinteExport(vm, fichier) {
  vm.ctx.texteExport = fs.readFileSync(fichier, 'utf8');
  try {
    // Le parseur du jeu vérifie l'intégrité, décompresse et restitue les références réduites.
    const etat = vm.run('JSON.stringify(parseSaveDocument(texteExport).state)');
    return createHash('sha256').update(etat, 'utf8').digest('hex');
  } finally {
    delete vm.ctx.texteExport;
  }
}

function verifierExports(profile, empreinteMoteur) {
  const verification = require('./helpers/carriere-monde.cjs').ouvrir({
    dataDir: path.join(profile, 'verification-exports'), testVm: true,
  });
  try {
    const vm = verification.bridge.vm;
    const avant = empreinteExport(vm, path.join(profile, 'avant-navigation.json'));
    const apres = empreinteExport(vm, path.join(profile, 'apres-navigation.json'));
    assert.equal(avant, empreinteMoteur, 'Le premier export restitue exactement l’état et le RNG du moteur');
    assert.equal(apres, avant, 'Les deux exports décodés restituent exactement le même état et RNG');
  } finally {
    verification.fermer();
  }
}

test('Liens natifs : identifiants projetés, refus sans effet et historique de lecture', {
  skip: !process.env.CD_GODOT_EXECUTABLE && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent',
}, () => {
  const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-entity-navigation-'));
  const result = spawnSync(process.env.CD_GODOT_EXECUTABLE, [
    '--headless', '--audio-driver', 'Dummy', '--max-fps', '120', '--path', 'native/godot',
    '--script', path.resolve(__dirname, 'godot-entity-navigation.gd'),
  ], {
    env: { ...process.env, CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_DATA_DIR: profile, CD_GODOT_SEED: '4242' },
    encoding: 'utf8', windowsHide: true, timeout: 180000,
  });
  const output = (result.stdout || '') + (result.stderr || '');
  fs.writeFileSync(path.join(profile, 'godot.log'), output);
  console.log(output.trim());
  console.log('Preuves liens natifs : ' + profile);
  if (result.error) throw result.error;
  assert.equal(result.status, 0, output);
  assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error|ERROR:/);
  const preuve = /^ENTITY_EXPORT_SHA256 ([a-f0-9]{64})\r?$/m.exec(output);
  assert.ok(preuve, 'Empreinte de l’état moteur avant réduction et compression');
  verifierExports(profile, preuve[1]);
});
