'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { test } = require('node:test');
const { createStore, LIMITS } = require('../native/engine/profile-safety.cjs');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

test('Monde : la première sauvegarde après adaptation protège le profil au quota', t => {
  const dataDir = fs.mkdtempSync(path.join(process.env.TEMP || require('node:os').tmpdir(), 'rl27-reprise-quota-'));
  t.after(() => fs.rmSync(dataDir, { recursive: true, force: true }));
  const options = { dataDir, testVm: true, leanModel: true, hebdomadaire: true };
  const initial = ouvrir(options);
  let file;
  try {
    creer(initial);
    file = path.join(initial.call('save').meta.dataDir, 'donnees.json');
  } finally { initial.fermer(); }

  // Une ancienne appellation de stade est adaptée par le vrai chargement du Monde.
  // Le barrage japonais passe par la même protection lors de la première écriture.
  const envelope = JSON.parse(fs.readFileSync(file, 'utf8'));
  const state = JSON.parse(envelope.store['bdt-v1']);
  const stadium = state.clubs[0].stadium;
  state.clubs[0].stadium = 'Ancien nom du stade';
  assert.notEqual(state.clubs[0].stadium, stadium);
  envelope.store['bdt-v1'] = JSON.stringify(state);
  const original = Buffer.from(JSON.stringify(envelope));
  fs.writeFileSync(file, original);

  const directory = path.dirname(file);
  const safety = createStore(directory);
  for (let i = 0; i < LIMITS.entries; i++) {
    // Petites copies témoins de contenu distinct. Le magasin réel calcule leurs empreintes et leur quota.
    safety.checkpoint({
      profile: Buffer.from(JSON.stringify({ protocol: 1, seed: i, clock: envelope.clock, store: {} })),
      text: '{}', reason: 'import', club: 'Témoin', season: 1, round: 0,
    });
  }
  const checkpoints = safety.project();
  assert.equal(checkpoints.entries.length, LIMITS.entries);

  const resumed = ouvrir(options);
  try {
    assert.equal(resumed.call('snapshot').meta.profileError, '');
    assert.equal(resumed.bridge.vm.run('S.clubs[0].stadium'), stadium);
    assert.deepEqual(fs.readFileSync(file), original, 'La consultation ne publie aucune adaptation.');

    const saved = resumed.brut('save');
    assert.equal(saved.ok, true, saved.error);
    const rotating = path.join(directory, 'donnees-precedentes.json');
    assert.deepEqual(fs.readFileSync(rotating), original);
    const firstSave = fs.readFileSync(file);
    assert.equal(JSON.parse(JSON.parse(firstSave).store['bdt-v1']).clubs[0].stadium, stadium);
    const savedAgain = resumed.call('save');
    const safetyAfter = savedAgain.meta.profileSafety;
    const adaptations = safetyAfter.entries.filter(entry => entry.reason === 'adaptation-reprise');
    assert.equal(adaptations.length, 1);
    const protectedFile = path.join(directory, 'Copies-securite', adaptations[0].id, 'profil.json');
    assert.deepEqual(fs.readFileSync(rotating), firstSave, 'Le secours rotatif contient déjà le profil adapté.');
    assert.deepEqual(fs.readFileSync(protectedFile), original, 'La deuxième sauvegarde conserve le profil avant adaptation.');
    assert.equal(safetyAfter.usedBytes, checkpoints.usedBytes + adaptations[0].bytes);
    assert.deepEqual(safetyAfter.entries.filter(entry => entry.id !== adaptations[0].id), checkpoints.entries);
    for (const entry of checkpoints.entries) assert.equal(safety.load(entry.id).text, '{}');

    const before = fs.readFileSync(file);
    const refused = resumed.brut('new_career', { mode: 'world-champ', club: 102 });
    assert.equal(refused.ok, false);
    assert.match(refused.error, /limite atteinte/);
    assert.deepEqual(fs.readFileSync(file), before, 'Le quota protège toujours contre le remplacement de carrière.');
  } finally { resumed.fermer(); }
});
