'use strict';
// Copies de sécurité par le vrai moteur, partie 3/3 (répartie le 03/12 : tous les contrôles gardés, limites de la CI inchangées).
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { createStore, LIMITS } = require('../native/engine/profile-safety.cjs');
const { refuseSavePublication } = require('./helpers/save-publication-refusal.cjs');
const { fixture } = require('./helpers/profile-safety-scenario.cjs');
test('import invalide : aucun checkpoint, aucune mutation de fichier/export/RNG/horloge', t => {
  const f = fixture(t);
  const before = fs.readFileSync(f.file);
  const exported = f.good('export').meta.exportText;
  for (const text of ['{', '{}', JSON.stringify({ format: 'cadrage-debordement-save', exportVersion: 999 })]) {
    assert.equal(f.call('import', { text }).ok, false);
    assert.deepEqual(fs.readFileSync(f.file), before);
    assert.equal(f.good('export').meta.exportText, exported);
    assert.deepEqual(f.good('snapshot').meta.profileSafety.entries, []);
    assert.equal(fs.existsSync(path.join(path.dirname(f.file), 'Copies-securite')), false);
  }
});
test('import valide puis refus de publication : rollback bytewise et copie durable réutilisable', t => {
  const f = fixture(t);
  const exported = f.good('export').meta.exportText;
  f.good('set_tactics', { attack: 'conquete', defense: 'equilibre' });
  const before = fs.readFileSync(f.file), priorExport = f.good('export').meta.exportText;
  const result = refuseSavePublication(f.file, () => f.call('import', { text: exported }));
  assert.equal(result.ok, false);
  assert.deepEqual(fs.readFileSync(f.file), before);
  assert.equal(f.good('export').meta.exportText, priorExport);
  const entries = f.good('snapshot').meta.profileSafety.entries;
  assert.equal(entries.filter(entry => entry.reason === 'import').length, 1);
  const imported = f.good('import', { text: exported });
  assert.equal(imported.meta.profileSafety.entries.filter(entry => entry.reason === 'import').length, 1);
});
test('copie altérée et quota plein refusent une restauration/import sans toucher la carrière', t => {
  const f = fixture(t);
  const exported = f.good('export').meta.exportText;
  const next = f.good('new_career', { mode: 'world-champ', club: 1 });
  const entry = next.meta.profileSafety.entries[0];
  const raw = fs.readFileSync(f.file);
  const target = path.join(path.dirname(f.file), 'Copies-securite', entry.id, 'carriere.json');
  fs.appendFileSync(target, 'corruption');
  const failed = f.call('restore_checkpoint', { id: entry.id, confirmed: true });
  assert.equal(failed.ok, false); assert.match(failed.error, /empreinte/);
  assert.deepEqual(fs.readFileSync(f.file), raw);
  const safety = createStore(path.dirname(f.file));
  const { protocol, clock } = JSON.parse(raw);
  // Le quota d'entrées se vérifie avec des copies témoins compactes, comme dans profile-safety.cjs.
  // La première copie, corrompue ci-dessus, et l'import refusé portent sur de vraies carrières Monde.
  for (let i = 0; i < 7; i++) {
    const profile = Buffer.from(JSON.stringify({ protocol, seed: i, clock, store: { 'bdt-v1': '{}' } }));
    const entry = safety.checkpoint({ profile, text: '{"format":"test"}', reason: 'import', club: 'Test', season: 1, round: 0 });
    assert.equal(safety.load(entry.id).seed, i);
  }
  const priorExport = f.good('export').meta.exportText;
  assert.ok(safety.project().usedBytes + raw.length + Buffer.byteLength(priorExport) + LIMITS.manifest + 512 <= LIMITS.bytes, 'Le nombre de copies, à lui seul, doit bloquer l’import');
  const refused = f.call('import', { text: exported });
  assert.equal(refused.ok, false); assert.match(refused.error, /limite atteinte/);
  assert.deepEqual(fs.readFileSync(f.file), raw);
  assert.equal(f.good('export').meta.exportText, priorExport);
  assert.equal(f.good('snapshot').meta.profileSafety.entries.length, 8);
});
