'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const os = require('node:os');
const M = require('./helpers/carriere-monde.cjs');
const { skipMatchTalk } = require('./helpers/scene-match-talks.cjs');
const { createStore, LIMITS } = require('../native/engine/profile-safety.cjs');
const { refuseSavePublication } = require('./helpers/save-publication-refusal.cjs');
function fixture(t, club = 0, { ancienDirect = false } = {}) {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'oval-safety-worker-'));
  const ouvrir = (dataDir, options) => M.ouvrir({ dataDir, hebdomadaire: !ancienDirect, matchHighlights: null, ...options });
  let jeu = ouvrir(root, { seed: 312, now: 1700000000000, ...(ancienDirect ? { matchResume: false } : {}) });
  const fermer = () => {
    const bridge = jeu?.bridge;
    jeu = null;
    bridge?.close();
  };
  t.after(() => { fermer(); fs.rmSync(root, { recursive: true, force: true }); });
  const call = (command, payload) => jeu.brut(command, payload);
  const good = (command, payload) => jeu.call(command, payload);
  const { meta: { dataDir } } = ancienDirect
    ? jeu.regler(jeu.call('new_career', { mode: 'world-champ', club, start: 'veille' })) : M.creer(jeu, club);
  const file = path.join(dataDir, 'donnees.json');
  return {
    root, file, call, good, ouvrir,
    creer: club => M.creer(jeu, club),
    jourDeMatch: () => M.jusquAuMatch(jeu, good('snapshot')),
    restart() { fermer(); jeu = ouvrir(root, { seed: 999, now: 1800000000000 }); },
  };
}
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
test('A → B → A → B : copie de B cohérente, rollback restauration et action suivante identique au témoin', t => {
  const f = fixture(t);
  const second = f.creer(1);
  const copyA = second.meta.profileSafety.entries[0];
  const rawB = fs.readFileSync(f.file);
  const { seed, clock } = JSON.parse(rawB);
  const afterA = f.good('restore_checkpoint', { id: copyA.id, confirmed: true });
  const copyB = afterA.meta.profileSafety.entries.find(item => item.reason === 'restauration');
  assert.ok(copyB);
  assert.equal(copyB.seed, seed);
  assert.equal(copyB.clock, clock);
  const before = fs.readFileSync(f.file);
  const failed = refuseSavePublication(f.file, () => f.call('restore_checkpoint', { id: copyB.id, confirmed: true }));
  assert.equal(failed.ok, false);
  assert.deepEqual(fs.readFileSync(f.file), before);
  f.good('restore_checkpoint', { id: copyB.id, confirmed: true });
  const resumedB = JSON.parse(fs.readFileSync(f.file));
  assert.equal(resumedB.seed, seed);
  assert.equal(resumedB.clock, clock);
  const witness = path.join(f.root, 'temoin', 'PrototypeGodot');
  fs.mkdirSync(witness, { recursive: true });
  fs.writeFileSync(path.join(witness, 'donnees.json'), rawB);
  const temoin = f.ouvrir(witness, { seed: 999, now: 1700000000000 });
  try {
    const result = temoin.brut('train', { mode: 'intense' });
    assert.equal(result.ok, true, result.error);
    f.good('train', { mode: 'intense' });
    const reference = temoin.brut('export');
    assert.equal(JSON.parse(f.good('export').meta.exportText).checksum, JSON.parse(reference.model.meta.exportText).checksum);
    assert.equal(JSON.parse(fs.readFileSync(f.file)).seed, JSON.parse(fs.readFileSync(path.join(witness, 'donnees.json'))).seed);
  } finally { temoin.bridge.close(); }
});
test('adaptation de reprise : profil disque brut préservé, consultation sans écriture', t => {
  const f = fixture(t, 102, { ancienDirect: true });
  if (!f.jourDeMatch().selection.valid) f.good('auto_lineup');
  skipMatchTalk(f.good('begin_match'), f.good);
  const raw = fs.readFileSync(f.file);
  const envelope = JSON.parse(raw);
  assert.equal(JSON.parse(envelope.store['bdt-v1']).live.paused, false);
  f.restart();
  const snapshot = f.good('snapshot');
  assert.equal(snapshot.live.paused, true);
  assert.deepEqual(fs.readFileSync(f.file), raw);
  assert.equal(snapshot.meta.profileSafety.entries.length, 0);
  const saved = f.good('save');
  const copy = saved.meta.profileSafety.entries.find(item => item.reason === 'adaptation-reprise');
  assert.ok(copy);
  assert.deepEqual(fs.readFileSync(path.join(path.dirname(f.file), 'Copies-securite', copy.id, 'profil.json')), raw);
  const replay = f.good('restore_checkpoint', { id: copy.id, confirmed: true });
  assert.equal(replay.live.paused, true, 'La reprise compatible fige le match ; le brut original reste archivé');
});
