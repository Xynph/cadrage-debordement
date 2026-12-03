'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { replaceStaged } = require('../native/engine/atomic-replace.cjs');
const { FILE } = require('../native/engine/action-journal.cjs');
const monde = require('./helpers/carriere-monde.cjs');

const temp = fs.realpathSync(process.env.TEMP || os.tmpdir());
const root = fs.mkdtempSync(path.join(temp, 'rl27-revue3-emplacements-'));
let failures = 0;
function check(name, run) {
  try { run(); console.log('OK ' + name); }
  catch (error) { failures++; console.error('ÉCHEC ' + name + ' — ' + error.message); }
}

try {
  check('export : noms internes refusés hors du profil actif', () => {
    const active = path.join(root, 'Actif');
    const moved = path.join(root, 'Autre', 'Profil déplacé');
    fs.mkdirSync(active);
    fs.mkdirSync(moved, { recursive: true });
    const staged = path.join(moved, 'export.tmp');
    const portable = '{"mode":"world-champ","export":"A"}';
    const original = '{"protocol":1,"store":{"bdt-v1":"B"}}';
    fs.writeFileSync(staged, portable);
    const basenames = ['donnees.json', 'donnees-precedentes.json', 'carriere.json', 'resume.json',
      'profil.json', 'copie.json', 'operation.json', 'interface.json', 'profil.lock', FILE,
      'donnees-endommagees-test.json', 'profil.acquisition.100.00000000-0000-4000-8000-000000000001'];
    for (const name of basenames) {
      const destination = path.join(moved, name);
      fs.writeFileSync(destination, original);
      assert.equal(replaceStaged(staged, destination, active).code, 'RESERVED_DESTINATION', name);
      assert.equal(fs.readFileSync(destination, 'utf8'), original);
      assert.equal(fs.readFileSync(staged, 'utf8'), portable);
    }
    fs.unlinkSync(path.join(moved, 'donnees.json'));
    const missing = path.join(moved, 'DONNEES.JSON');
    assert.equal(replaceStaged(staged, missing, active).code, 'RESERVED_DESTINATION');
    assert.equal(fs.existsSync(missing), false);
    const allowed = path.join(moved, 'reprise-carriere-monde.json');
    assert.deepEqual(replaceStaged(staged, allowed, active), { ok: true });
    assert.equal(fs.readFileSync(allowed, 'utf8'), portable);
  });

  const game = monde.ouvrir({ dataDir: root, testVm: true, leanModel: true, journal: true });
  try {
    const first = monde.creer(game, 102).meta;
    const profile = path.join(root, 'PrototypeGodot');
    const hidden = () => fs.readdirSync(profile).filter(name => name.startsWith('.carriere-nettoyage-'));
    const change = (action, payload = {}) => {
      const response = game.brut('career_slots', { action, ...payload });
      assert.equal(response.ok, true, response.error);
      return response;
    };
    function stash() {
      const { careerSlots } = change('new');
      assert.equal(careerSlots.active, null);
      assert.equal(careerSlots.saved.length, 1);
      return careerSlots.saved[0].id;
    }
    function open(id) {
      const { model, careerSlots } = change('open', { id });
      assert.deepEqual(careerSlots.saved, []);
      assert.equal(model.meta.careerId, first.careerId);
      assert.equal(model.meta.calendarToday, first.calendarToday);
    }
    check('rangement puis reprise : aucun doublon caché après deux allers-retours', () => {
      open(stash());
      open(stash());
      assert.deepEqual(hidden(), []);
    });
    check('rangement puis reprise : journal utile conservé sans doubler la carrière ouverte', () => {
      const id = stash();
      const journal = path.join(profile, FILE);
      const useful = fs.readFileSync(journal, 'utf8') + '{"c":"set_tactics","p":{},"k":1,"s":1,"e":1}\n';
      const before = hidden();
      fs.writeFileSync(journal, useful);
      open(id);
      const kept = hidden().filter(name => !before.includes(name));
      assert.equal(kept.length, 1);
      assert.equal(fs.readFileSync(path.join(profile, kept[0], 'avant', FILE), 'utf8'), useful);
      assert.equal(fs.existsSync(path.join(profile, kept[0], 'ouverte')), false);
    });
  } finally { game.fermer(); }
} finally {
  assert.equal(path.dirname(fs.realpathSync(root)), temp);
  fs.rmSync(root, { recursive: true, force: true });
}
if (failures) process.exitCode = 1;
console.log(`entree-revue3-export-emplacements : ${3 - failures}/3`);
