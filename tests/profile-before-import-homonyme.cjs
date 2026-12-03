'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { ouvrir } = require('./helpers/carriere-monde.cjs');
const { createStore, LIMITS } = require('../native/engine/profile-safety.cjs');
const { compressChampBeforeImport } = require('../native/engine/save-compression.cjs');

const temp = fs.mkdtempSync(path.join(process.env.TEMP || os.tmpdir(), 'rl27-homonyme-'));
const dir = path.join(temp, 'PrototypeGodot');
const file = path.join(dir, 'donnees.json');
const key = 'bdt-before-import';
const safety = createStore(dir);
let jeu;
try {
  jeu = ouvrir({ dataDir: temp, testVm: true, leanModel: true });
  jeu.call('new_career', { mode: 'world-champ', club: 102 });
  const raw = jeu.bridge.vm.run('JSON.stringify(createSaveDocument())');
  jeu.fermer();
  jeu = null;
  const packed = compressChampBeforeImport(raw);
  assert.ok(packed.length < raw.length);
  const profile = JSON.parse(fs.readFileSync(file, 'utf8'));

  function writeOversized(homonym, backup) {
    profile.store[key] = backup;
    fs.writeFileSync(file, JSON.stringify({ other: { store: { [key]: homonym } }, ...profile }));
    // Espaces JSON valides : dépasser le plafond réel sans modifier les données de carrière.
    const remaining = LIMITS.profile + 1 - fs.statSync(file).size;
    assert.ok(remaining > 0);
    fs.appendFileSync(file, ' '.repeat(remaining));
  }

  writeOversized(raw, packed);
  assert.throws(() => safety.readProfile(file), /volumineux/, 'une copie déjà compacte ne justifie aucune dérogation');
  assert.equal(fs.statSync(file).size, LIMITS.profile + 1);

  writeOversized('note du manager', raw);
  const read = JSON.parse(safety.readProfile(file));
  assert.equal(read.other.store[key], 'note du manager');
  assert.ok(read.store[key] === packed, 'seule la copie avant import du profil est compactée');
  assert.ok(read.store['bdt-v1'] === profile.store['bdt-v1']);
  assert.equal(fs.statSync(file).size, LIMITS.profile + 1);
  console.log('Profil Monde : champ homonyme conservé et dérogation limitée à store.bdt-before-import.');
} finally {
  jeu?.fermer();
  fs.rmSync(temp, { recursive: true, force: true });
}
