'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { ouvrir } = require('./helpers/carriere-monde.cjs');
const { LIMITS } = require('../native/engine/profile-safety.cjs');
const { inflate } = require('../native/engine/save-compression.cjs');
const slots = require('../native/engine/career-slots.cjs');

const temp = fs.mkdtempSync(path.join(process.env.TEMP || os.tmpdir(), 'rl27-profil-herite-'));
const dir = path.join(temp, 'PrototypeGodot');
const file = path.join(dir, 'donnees.json');
const read = target => JSON.parse(fs.readFileSync(target, 'utf8'));
const write = (target, value) => fs.writeFileSync(target, JSON.stringify(value));
const open = () => ouvrir({ dataDir: temp, testVm: true, leanModel: true });
const key = 'bdt-before-import';
let jeu;
try {
  jeu = open();
  jeu.call('new_career', { mode: 'world-champ', club: 102 });
  const raw = jeu.bridge.vm.run('JSON.stringify(createSaveDocument())');
  assert.ok(JSON.parse(raw).exportVersion < 4);
  jeu.fermer();
  jeu = null;
  const club = slots.active(dir).club;
  const legacy = read(file);
  legacy.store[key] = raw;
  legacy.store.preferences = '';
  const size = LIMITS.profile + 1024;
  legacy.store.preferences = 'p'.repeat(Math.max(0, size - Buffer.byteLength(JSON.stringify(legacy))));
  write(file, legacy);
  const legacySize = fs.statSync(file).size;
  assert.ok(legacySize > LIMITS.profile);

  jeu = open();
  const meta = jeu.call('snapshot').meta;
  assert.equal(meta.recoveryRequired, false, meta.profileError);
  assert.equal(slots.active(dir).club, club);
  assert.equal(fs.statSync(file).size, legacySize, 'la lecture seule conserve le fichier hérité');
  jeu.call('save');
  jeu.fermer();
  jeu = null;
  function verifyMigration() {
    assert.ok(fs.statSync(file).size <= LIMITS.profile);
    const saved = read(file);
    const packed = JSON.parse(saved.store[key]);
    assert.equal(packed.exportVersion, 4);
    assert.ok(inflate(packed.data, Buffer.byteLength(raw)) === raw, 'copie exacte après migration');
    assert.ok(saved.store.preferences === legacy.store.preferences, 'préférences intactes');
    assert.equal(slots.active(dir).club, club);
  }
  verifyMigration();

  // Même contenu, même taille, mais placé hors de la clé de secours.
  legacy.store['x'.repeat(key.length)] = raw;
  delete legacy.store[key];
  write(file, legacy);
  assert.equal(fs.statSync(file).size, legacySize);
  jeu = open();
  assert.equal(jeu.call('snapshot').meta.recoveryRequired, true);
  assert.equal(jeu.brut('save').ok, false);
  assert.throws(() => slots.active(dir), /volumineu/);
  assert.equal(fs.statSync(file).size, legacySize);
  console.log('Profil Monde hérité : ouverture, première sauvegarde, menu et refus hors copie vérifiés.');
  // La réouverture d'une carrière rangée trop volumineuse (compactage à l'écriture) reste hors de ce lot.
} finally {
  jeu?.fermer();
  fs.rmSync(temp, { recursive: true, force: true });
}
