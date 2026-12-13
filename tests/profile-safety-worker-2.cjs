'use strict';
// Copies de sécurité par le vrai moteur, partie 2/3 (répartie le 03/12 : tous les contrôles gardés, limites de la CI inchangées).
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { fixture } = require('./helpers/profile-safety-scenario.cjs');
for (const [first, second] of [[0, 1], [30, 31]]) {
  test(`Monde, clubs ${first} → ${second} : copie avant remplacement, reprise explicite et RNG/horloge conservés`, t => {
    const f = fixture(t, first);
    const original = fs.readFileSync(f.file);
    const { seed, clock } = JSON.parse(original);
    const { checksum } = JSON.parse(f.good('export').meta.exportText);
    const { meta: { profileSafety } } = f.good('new_career', { mode: 'world-champ', club: second });
    const entry = profileSafety.entries.find(item => item.reason === 'nouvelle-carriere');
    assert.ok(entry);
    assert.deepEqual(fs.readFileSync(path.join(path.dirname(f.file), 'Copies-securite', entry.id, 'profil.json')), original);
    const current = fs.readFileSync(f.file);
    const { ok, error } = f.call('restore_checkpoint', { id: entry.id });
    assert.equal(ok, false); assert.match(error, /Confirmation explicite/);
    assert.deepEqual(fs.readFileSync(f.file), current);
    const { club, meta } = f.good('restore_checkpoint', { id: entry.id, confirmed: true });
    assert.equal(club.id, first);
    assert.deepEqual(meta.profileSafetyReceipt, { command: 'restore_checkpoint', id: entry.id });
    assert.equal(JSON.parse(f.good('export').meta.exportText).checksum, checksum, 'Même état sportif après reprise');
    const restoredEnvelope = JSON.parse(fs.readFileSync(f.file));
    assert.equal(restoredEnvelope.seed, seed);
    assert.equal(restoredEnvelope.clock, clock);
    assert.ok(meta.profileSafety.entries.some(item => item.reason === 'restauration'));
    // Later normal writes and restarts cannot rotate a durable checkpoint away.
    f.good('save'); f.restart();
    assert.ok(f.good('snapshot').meta.profileSafety.entries.some(item => item.id === entry.id));
    assert.deepEqual(fs.readFileSync(path.join(path.dirname(f.file), 'Copies-securite', entry.id, 'profil.json')), original);
  });
}
