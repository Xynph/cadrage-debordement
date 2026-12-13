'use strict';

const assert = require('node:assert/strict');
const { createHash } = require('node:crypto');
const fs = require('node:fs');
const path = require('node:path');
const { test } = require('node:test');
const vm = require('node:vm');
const { createStore, LIMITS } = require('../native/engine/profile-safety.cjs');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const adaptation = model => model.meta.profileSafety.entries.find(entry => entry.reason === 'adaptation-reprise');

function ancienProfil(t, auQuota = false) {
  const dataDir = fs.mkdtempSync(path.join(process.env.TEMP || require('node:os').tmpdir(), 'rl27-secours-'));
  t.after(() => fs.rmSync(dataDir, { recursive: true, force: true }));
  const options = { dataDir, testVm: true, leanModel: true, hebdomadaire: true };
  const jeu = ouvrir(options);
  let directory;
  try { directory = creer(jeu).meta.dataDir; }
  finally { jeu.fermer(); }
  const file = path.join(directory, 'donnees.json');
  const envelope = JSON.parse(fs.readFileSync(file, 'utf8'));
  const state = JSON.parse(envelope.store['bdt-v1']);
  const stade = state.clubs[0].stadium;
  state.clubs[0].stadium = 'Ancien nom du stade';
  envelope.store['bdt-v1'] = JSON.stringify(state);
  const original = Buffer.from(JSON.stringify(envelope));
  fs.writeFileSync(file, original);

  const store = createStore(directory);
  if (auQuota) {
    for (let seed = 0; seed < LIMITS.entries; seed++) {
      store.checkpoint({
        profile: Buffer.from(JSON.stringify({ protocol: 1, seed, clock: envelope.clock, store: {} })),
        text: '{}', reason: 'import', club: 'Témoin', season: 1, round: 0,
      });
    }
  }
  const dossierCopie = id => path.join(directory, 'Copies-securite', id);
  const restart = () => ouvrir(options);
  return { directory, file, original, stade, store, dossierCopie, restart };
}

test('Monde : au quota, deux sauvegardes conservent une seule copie d’adaptation visible et restaurable', t => {
  const f = ancienProfil(t, true);
  const avant = f.store.project();
  const jeu = f.restart();
  try {
    assert.equal(jeu.call('snapshot').meta.profileError, '');
    assert.equal(jeu.bridge.vm.run('S.clubs[0].stadium'), f.stade);
    jeu.call('save');
    const firstSave = fs.readFileSync(f.file);
    const model = jeu.call('save');
    assert.deepEqual(fs.readFileSync(path.join(f.directory, 'donnees-precedentes.json')), firstSave);
    const secours = adaptation(model);
    assert.ok(secours?.available, 'Le profil original doit rester accessible depuis Copies de sécurité.');
    const quota = model.meta.profileSafety;
    assert.equal(quota.entries.length, LIMITS.entries + 1);
    assert.equal(quota.maxEntries, LIMITS.entries);
    assert.equal(quota.maxBytes, LIMITS.bytes);
    assert.equal(quota.usedBytes, avant.usedBytes + secours.bytes);
    assert.deepEqual(fs.readFileSync(path.join(f.dossierCopie(secours.id), 'profil.json')), f.original);
    for (const entry of avant.entries) assert.equal(f.store.load(entry.id).text, '{}');

    const refus = jeu.brut('restore_checkpoint', { id: secours.id, confirmed: true });
    assert.equal(refus.ok, false);
    assert.match(refus.error, /limite atteinte/, 'La protection de la carrière en cours s’applique aussi à ce secours.');
    const expectedTactic = jeu.bridge.vm.run('S.tactic');
    const attack = expectedTactic === 'conquete' ? 'large' : 'conquete';
    jeu.call('set_tactics', { attack, defense: 'equilibre' });
    assert.equal(jeu.bridge.vm.run('S.tactic'), attack);
    // Le manager libère une seule place, comme sur main : le secours d’adaptation est hors du quota ordinaire.
    jeu.call('remove_checkpoint', { id: avant.entries[0].id, confirmed: true });
    const restored = jeu.call('restore_checkpoint', { id: secours.id, confirmed: true });
    assert.deepEqual(restored.meta.profileSafetyReceipt, { command: 'restore_checkpoint', id: secours.id });
    assert.equal(jeu.bridge.vm.run('S.tactic'), expectedTactic);
    assert.equal(adaptation(restored).id, secours.id);
    assert.ok(restored.meta.profileSafety.entries.some(entry => entry.reason === 'restauration'));
  } finally { jeu.fermer(); }
});

test('Monde : un secours tronqué est signalé, puis réparé par la sauvegarde du profil original', t => {
  const f = ancienProfil(t, true);
  const jeu = f.restart();
  let secours;
  try { secours = adaptation(jeu.call('save')); }
  finally { jeu.fermer(); }

  // HEAD conservait le même original au quota sous un nom invisible.
  const hash = createHash('sha256').update(f.original).digest('hex');
  const tronque = secours ? path.join(f.dossierCopie(secours.id), 'profil.json')
    : path.join(f.directory, `donnees-avant-adaptation-${hash}.json`);
  fs.truncateSync(tronque, 2);
  fs.writeFileSync(f.file, f.original);
  const reprise = f.restart();
  try {
    const diagnostic = adaptation(reprise.call('snapshot'));
    const result = reprise.brut('save');
    assert.equal(result.ok, true, result.error);
    assert.equal(diagnostic?.available, false);
    assert.match(diagnostic.error, /empreinte différente|endommagée/);
    const repaired = adaptation(result.model);
    assert.equal(repaired.id, secours.id);
    assert.equal(repaired.available, true);
    assert.deepEqual(fs.readFileSync(tronque), f.original);
    assert.ok(f.store.load(repaired.id).text);
    assert.equal(result.model.meta.profileSafety.entries.length, LIMITS.entries + 1);
  } finally { reprise.fermer(); }
});

test('Monde : le fichier de secours déjà orphelin est repris ou remplacé s’il est tronqué', t => {
  const f = ancienProfil(t);
  const hash = createHash('sha256').update(f.original).digest('hex');
  const orphelin = path.join(f.directory, `donnees-avant-adaptation-${hash}.json`);
  fs.writeFileSync(orphelin, f.original);
  const jeu = f.restart();
  try {
    const secours = adaptation(jeu.call('snapshot'));
    assert.ok(secours?.available, 'Un secours créé avant le correctif doit être accessible lui aussi.');
    assert.equal(secours.bytes, f.original.length);
    fs.truncateSync(orphelin, 2);
    const abime = adaptation(jeu.call('snapshot'));
    assert.equal(abime.available, false);
    assert.match(abime.error, /empreinte différente/);
    const repaired = adaptation(jeu.call('save'));
    assert.equal(repaired.id, secours.id);
    assert.equal(repaired.available, true);
    assert.equal(fs.existsSync(orphelin), false);
    assert.deepEqual(fs.readFileSync(path.join(f.dossierCopie(repaired.id), 'profil.json')), f.original);

    // Un profil déjà adapté peut aussi reprendre le fichier brut seul, sans attendre une republication.
    jeu.call('remove_checkpoint', { id: repaired.id, confirmed: true });
    fs.writeFileSync(orphelin, f.original);
    const restored = jeu.call('restore_checkpoint', { id: secours.id, confirmed: true });
    assert.deepEqual(restored.meta.profileSafetyReceipt, { command: 'restore_checkpoint', id: secours.id });
    assert.equal(jeu.bridge.vm.run('S.clubs[0].stadium'), f.stade);
  } finally { jeu.fermer(); }
});

test('Monde : l’ouverture puis la fermeture sans sauvegarde ne préparent aucun export de secours', t => {
  const f = ancienProfil(t);
  const run = vm.runInContext;
  let exports = 0;
  vm.runInContext = (source, context, options) => {
    const result = run(source, context, options);
    if (path.basename(options?.filename || '') === 'saves.js') {
      context.compterExportSecours = () => { exports++; };
      run(`{
        const exporter = createSaveDocument;
        createSaveDocument = (...args) => { compterExportSecours(); return exporter(...args); };
      }`, context);
    }
    return result;
  };
  try {
    let jeu = f.restart();
    try { assert.equal(jeu.bridge.vm.run('S.clubs[0].stadium'), f.stade); }
    finally { jeu.fermer(); }
    assert.deepEqual(fs.readFileSync(f.file), f.original);
    assert.equal(exports, 0, 'Le secours ne doit pas être exporté pour une simple consultation.');
    jeu = f.restart();
    try {
      assert.equal(exports, 0);
      assert.ok(adaptation(jeu.call('save'))?.available);
      assert.equal(exports, 1, 'La sonde voit l’export au moment de publier le secours.');
      jeu.call('save');
      assert.equal(exports, 1);
    } finally { jeu.fermer(); }
  } finally { vm.runInContext = run; }
});
