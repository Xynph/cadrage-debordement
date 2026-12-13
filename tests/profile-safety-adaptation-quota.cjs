'use strict';
// Secours d'adaptation à la reprise et quota ordinaire des copies de sécurité (magasin en mémoire disque, sans simulation).
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const os = require('node:os');
const { createStore, LIMITS } = require('../native/engine/profile-safety.cjs');

function fixture(t) {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-calsauv-'));
  t.after(() => fs.rmSync(root, { recursive: true, force: true }));
  const store = createStore(root);
  const profile = seed => Buffer.from(JSON.stringify({ protocol: 1, seed, clock: 1700000000000, store: { 'bdt-v1': '{}' } }));
  const input = (seed, reason = 'import') => ({ profile: profile(seed), text: '{"format":"test"}', reason, club: 'Club témoin', season: 2, round: 4 });
  const ordinaires = () => Array.from({ length: LIMITS.entries }, (_, i) => store.checkpoint(input(i)));
  return { root, store, input, ordinaires };
}

test('au quota, un secours d’adaptation n’exige pas de suppression de plus pour reprendre une copie', t => {
  const { store, input, ordinaires } = fixture(t);
  const copies = ordinaires();
  let secours = null;
  try { secours = store.checkpoint(input(1000, 'adaptation-reprise')); } catch { /* main refusait ce secours au quota */ }
  assert.throws(() => store.checkpoint(input(500, 'restauration')), /limite atteinte/);
  // Une seule suppression libère la place de la copie de la carrière remplacée, comme sur main.
  store.remove(copies[0].id, true);
  assert.equal(store.checkpoint(input(500, 'restauration')).seed, 500);
  assert.throws(() => store.checkpoint(input(501, 'import')), /limite atteinte/);
  if (secours) assert.equal(store.load(secours.id).seed, 1000);
});

test('de nombreuses adaptations ne masquent jamais la liste ni ne bloquent la sauvegarde suivante', t => {
  const { store, input, ordinaires } = fixture(t);
  const copies = ordinaires();
  const secours = [];
  for (let i = 0; i < 25; i++) {
    try { const entry = store.checkpoint(input(2000 + i, 'adaptation-reprise')); if (entry) secours.push(entry); } catch { /* main */ }
  }
  const vue = store.project();
  assert.equal(vue.error, '');
  for (const copie of copies) {
    assert.ok(vue.entries.some(entry => entry.id === copie.id), 'Chaque copie existante reste listée.');
    assert.equal(store.load(copie.id).seed, copie.seed);
  }
  for (const entry of secours) assert.equal(store.load(entry.id).seed, entry.seed, 'Chaque secours publié reste reprenable.');
  assert.ok(vue.entries.filter(entry => entry.reason === 'adaptation-reprise').length <= LIMITS.adaptations,
    'L’espace des secours d’adaptation est borné.');
  // La publication de la carrière suivante n'est jamais bloquée par le secours.
  assert.doesNotThrow(() => store.checkpoint(input(3000, 'adaptation-reprise')));
  assert.equal(store.project().error, '');
  // Le quota ordinaire reste celui de main.
  assert.throws(() => store.checkpoint(input(3001, 'import')), /limite atteinte/);
});
