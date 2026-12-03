'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { randomUUID } = require('node:crypto');
const { createBridge } = require('../native/engine/worker.cjs');
const slots = require('../native/engine/career-slots.cjs');
const monde = require('./helpers/carriere-monde.cjs');

const temp = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-entree-robustesse-'));
const options = { dataDir: temp, testVm: true, leanModel: true, journal: true };
const dir = path.join(temp, 'PrototypeGodot');
const profile = path.join(dir, 'donnees.json');
const previous = path.join(dir, 'donnees-precedentes.json');
const lock = path.join(dir, 'profil.lock');
const b = randomUUID();
const archive = path.join(dir, 'Carrieres', b);
const careerFile = path.join(archive, 'carriere.json');
const resumeFile = path.join(archive, 'resume.json');
const sideName = 'journal-recette.jsonl';
const json = file => JSON.parse(fs.readFileSync(file, 'utf8'));
const write = (file, value) => fs.writeFileSync(file, JSON.stringify(value));
let bridge, original, second, backup, dateA, dateB, next = 99, failures = 0;
const request = (command, payload = {}) => bridge.handle({ id: ++next, command, payload });
const slot = (action, payload = {}) => {
  const message = { id: ++next, command: 'career_slots', payload: { action, ...payload } };
  const result = bridge.handle(message);
  // Exerce aussi l'entrée stdio antérieure au correctif, pour reproduire les défaillances initiales.
  return result.error?.includes('Commande inconnue') ? slots.command(message, {
    get bridge() { return bridge; }, set bridge(value) { bridge = value; }, options, create: createBridge,
  }) : result;
};
function prepare(clock = second.clock) {
  bridge?.close();
  const directory = path.join(dir, 'Carrieres');
  fs.rmSync(directory, { recursive: true, force: true });
  write(profile, original);
  fs.writeFileSync(previous, backup);
  fs.mkdirSync(archive, { recursive: true });
  const store = Object.fromEntries(Object.entries(second.store).filter(([key]) => slots.CAREER_KEYS.includes(key)));
  store['bdt-career-id'] = b;
  write(careerFile, { version: 1, id: b, seed: second.seed, clock, store });
  write(resumeFile, { version: 1, id: b, ...slots.summarize(store['bdt-v1']), savedAt: '2026-12-03T00:00:00.000Z' });
  bridge = createBridge(options);
}
function check(name, run) {
  try { run(); console.log('OK ' + name); }
  catch (error) { failures++; console.error('ÉCHEC ' + name + ' — ' + error.message); }
}

try {
  const setup = monde.ouvrir(options);
  bridge = setup.bridge;
  const initial = monde.creer(setup, 102);
  dateA = initial.meta.calendarToday;
  setup.call('save');
  original = json(profile);
  backup = fs.existsSync(previous) ? fs.readFileSync(previous) : fs.readFileSync(profile);
  dateB = setup.call('advance_day', { fromDate: dateA }).meta.calendarToday;
  assert.ok(dateB > dateA, 'les carrières d’un même club ont deux progressions distinctes');
  setup.call('save');
  second = json(profile);

  check('horloge invalide : A reste active et B reste rangée', () => {
    prepare(null);
    const r = slot('open', { id: b });
    assert.equal(r.ok, false);
    assert.equal(fs.existsSync(careerFile), true);
    assert.equal(request('snapshot').model.meta.recoveryRequired, false);
    assert.equal(json(profile).store['bdt-v1'], original.store['bdt-v1']);
  });
  check('résumé illisible : récupération et signalement', () => {
    prepare();
    fs.writeFileSync(resumeFile, '{');
    const r = slot('list');
    assert.deepEqual(r.careerSlots.saved.map(({ id, club }) => [id, club]), [[b, slots.summarize(second.store['bdt-v1']).club]]);
    fs.writeFileSync(careerFile, '{');
    assert.equal(slot('list').careerSlots.saved.find(row => row.id === b)?.unavailable, true);
  });
  check('secours de B refusé : données et moteur restent sur A', () => {
    prepare();
    fs.writeFileSync(path.join(archive, sideName), 'secours B');
    let injected = false;
    const rename = fs.renameSync;
    fs.renameSync = (src, dest) => {
      if (dest === path.join(dir, sideName)) { injected = true; throw Error('secours bloqué (recette)'); }
      return rename(src, dest);
    };
    let r;
    try { r = slot('open', { id: b }); } finally { fs.renameSync = rename; }
    assert.equal(injected, true);
    assert.equal(r.ok, false);
    assert.equal(fs.readFileSync(path.join(archive, sideName), 'utf8'), 'secours B');
    assert.equal(fs.existsSync(path.join(dir, sideName)), false);
    assert.notEqual(json(profile).store['bdt-career-id'], b);
    const active = request('snapshot').model.meta;
    assert.equal(active.recoveryRequired, false);
    assert.notEqual(active.careerId, b);
    assert.equal(active.calendarToday, dateA);
  });
  check('aucune ouverture concurrente et identité de B persistante', () => {
    prepare();
    const rename = fs.renameSync;
    let intervalle = false;
    fs.renameSync = (src, dest) => {
      if (!fs.existsSync(lock)) intervalle = true;
      return rename(src, dest);
    };
    let r;
    try { r = slot('open', { id: b }); } finally { fs.renameSync = rename; }
    assert.equal(intervalle, false);
    assert.equal(r.ok, true, r.error);
    assert.equal(r.model.meta.careerId, b);
    assert.equal(r.model.meta.calendarToday, dateB);
    assert.equal(r.careerSlots.saved.length, 1);
    bridge.close();
    bridge = createBridge(options);
    const restored = request('snapshot').model.meta;
    assert.equal(restored.careerId, b);
    assert.equal(restored.calendarToday, dateB);
    const deletion = slot('delete', { id: r.careerSlots.saved[0].id, confirmed: true });
    assert.equal(deletion.ok, true, deletion.error);
    assert.deepEqual(deletion.careerSlots.saved, []);
    assert.equal(deletion.model.meta.careerId, b);
    assert.equal(deletion.model.meta.calendarToday, dateB);
  });
  check('publication interrompue : A et B retrouvées au redémarrage', () => {
    prepare();
    const identityA = request('snapshot').model.meta.careerId;
    const rename = fs.renameSync;
    fs.renameSync = (src, dest) => {
      if (path.basename(src) === '.changement-carriere' || path.basename(src).startsWith('reprise-')) throw Error('interruption de la publication (recette)');
      return rename(src, dest);
    };
    let response;
    try { response = slot('open', { id: b }); } finally { fs.renameSync = rename; }
    assert.equal(response.ok, false);
    assert.equal(json(profile).store['bdt-career-id'], b, 'interruption après la publication de B');
    assert.equal(request('save').ok, false, 'la session de A ne peut plus écrire dans le profil transitoire');
    bridge.close();
    bridge = createBridge(options);
    assert.equal(request('snapshot').model.meta.careerId, identityA);
    assert.equal(json(careerFile).store['bdt-career-id'], b);
    assert.deepEqual(slot('list').careerSlots.saved.map(row => row.id), [b]);
  });
  check('marqueurs Monde contradictoires : profil et secours préservés', () => {
    prepare();
    bridge.close();
    const state = JSON.parse(original.store['bdt-v1']);
    state.commonDatabase.version++;
    const corrupted = { ...original, store: { ...original.store, 'bdt-v1': JSON.stringify(state) } };
    write(profile, corrupted);
    bridge = createBridge(options);
    assert.equal(request('snapshot').model.meta.recoveryRequired, true);
    assert.equal(json(profile).store['bdt-v1'], corrupted.store['bdt-v1']);
    assert.deepEqual(fs.readFileSync(previous), backup);
  });
  check('récupération puis import : dernier secours valide intact', () => {
    prepare();
    const exported = request('export');
    assert.equal(exported.ok, true, exported.error);
    bridge.close();
    fs.writeFileSync(profile, '{');
    bridge = createBridge(options);
    const recovered = request('recover_profile', { confirmed: true });
    assert.equal(recovered.ok, true, recovered.error);
    assert.equal(fs.readFileSync(recovered.model.meta.recoveryBackup, 'utf8'), '{');
    const imported = request('import', { text: exported.model.meta.exportText });
    assert.equal(imported.ok, true, imported.error);
    assert.equal(fs.readFileSync(previous, 'utf8') === backup.toString('utf8'), true, 'le secours ne doit pas recevoir le profil tronqué');
  });
  if (failures) process.exitCode = 1;
  console.log(`entree-carrieres-robustesse : ${7 - failures}/7`);
} finally {
  bridge?.close();
  fs.rmSync(temp, { recursive: true, force: true });
}
