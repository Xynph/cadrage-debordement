'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { randomUUID } = require('node:crypto');
const monde = require('./helpers/carriere-monde.cjs');
const { refuseSavePublication } = require('./helpers/save-publication-refusal.cjs');

const temp = fs.mkdtempSync(path.join(process.env.TEMP, 'rl27-revue3-profil-'));
const profileDir = path.join(temp, 'PrototypeGodot');
const profile = path.join(profileDir, 'donnees.json');
const previous = path.join(profileDir, 'donnees-precedentes.json');
const journal = path.join(profileDir, 'journal-actions.jsonl');
const lock = path.join(profileDir, 'profil.lock');
const gate = path.join(profileDir, 'profil.acquisition');
const options = { dataDir: temp, testVm: true, leanModel: true, journal: true, savePolicy: 'mois', deferredCommits: true };
let jeu, original, exported, failures = 0;

function close() {
  jeu?.fermer();
  jeu = null;
}

function check(name, run) {
  try { run(); console.log('OK ' + name); }
  catch (error) { failures++; console.error('ÉCHEC ' + name + ' — ' + error.message); }
  finally { close(); }
}

function reset(contents = original) {
  fs.rmSync(profileDir, { recursive: true, force: true });
  fs.mkdirSync(profileDir);
  fs.writeFileSync(profile, contents);
  fs.writeFileSync(previous, original);
}

const quarantine = () => fs.readdirSync(profileDir).filter(name => name.startsWith('donnees-endommagees-'));
const selectBase = () => jeu.call('pack_select', { scope: 'creation', id: 'base', mode: 'world-champ' });

try {
  jeu = monde.ouvrir(options);
  monde.creer(jeu, 102);
  jeu.call('save');
  original = fs.readFileSync(profile);
  exported = jeu.call('export').meta.exportText;
  close();

  for (const [command, payload] of [
    ['new_career', { mode: 'world-champ', club: 102 }],
    ['import', { text: exported }],
  ]) {
    check('secours valide après récupération, pack, relance et ' + command, () => {
      reset('{');
      jeu = monde.ouvrir(options);
      const recovered = jeu.call('recover_profile', { confirmed: true });
      assert.equal(fs.readFileSync(recovered.meta.recoveryBackup, 'utf8'), '{');
      assert.equal(selectBase().meta.hasCareer, false);
      close();
      jeu = monde.ouvrir(options);
      selectBase();
      assert.ok(fs.readFileSync(previous).equals(original), 'un second profil sans carrière ne remplace pas le secours');
      assert.equal(refuseSavePublication(profile, () => jeu.brut(command, payload)).ok, false);
      assert.equal(jeu.call(command, payload).meta.hasCareer, true);
      assert.ok(fs.readFileSync(previous).equals(original), 'le premier profil valide garde le dernier secours valide');
    });
  }

  check('un accès temporairement refusé préserve le profil et son journal', () => {
    reset();
    const journalText = '{"journal":1,"base":"' + 'a'.repeat(64) + '"}\n';
    fs.writeFileSync(journal, journalText);
    const open = fs.openSync;
    fs.openSync = function (file, ...args) {
      if (file === profile) throw Object.assign(Error('accès temporairement refusé (recette)'), { code: 'EACCES' });
      return open.call(this, file, ...args);
    };
    try { jeu = monde.ouvrir(options); } finally { fs.openSync = open; }
    assert.equal(jeu.brut('recover_profile', { confirmed: true }).ok, false);
    assert.ok(fs.readFileSync(profile).equals(original));
    assert.equal(fs.readFileSync(journal, 'utf8'), journalText);
    assert.deepEqual(quarantine(), []);
  });

  check('un profil invalide remplacé par un profil valide est relu avant la quarantaine', () => {
    reset('{');
    jeu = monde.ouvrir(options);
    assert.equal(jeu.call('snapshot').meta.recoveryRequired, true);
    fs.writeFileSync(profile, original);
    assert.equal(jeu.brut('recover_profile', { confirmed: true }).ok, false);
    assert.ok(fs.readFileSync(profile).equals(original));
    assert.deepEqual(quarantine(), []);
  });

  check('la relance reprend le verrou mort après vérification du PID', () => {
    reset();
    const pid = 2147483647;
    fs.mkdirSync(gate);
    fs.writeFileSync(path.join(gate, `${pid}-${randomUUID()}`), '');
    fs.writeFileSync(lock, JSON.stringify({ pid, owner: randomUUID() }));
    const kill = process.kill;
    const probes = [];
    process.kill = function (owner, signal) {
      if (owner !== pid) return kill.call(this, owner, signal);
      probes.push(signal);
      throw Object.assign(Error('propriétaire arrêté (recette)'), { code: 'ESRCH' });
    };
    try { jeu = monde.ouvrir(options); } finally { process.kill = kill; }
    assert.deepEqual(probes, [0, 0], 'les propriétaires du garde et du profil sont vérifiés sans signal');
    assert.equal(jeu.call('snapshot').meta.hasCareer, true);
    assert.throws(() => monde.ouvrir(options), /Profil déjà utilisé ou verrou indisponible/u);
    close();
    assert.equal(fs.existsSync(lock), false);
    assert.equal(fs.existsSync(gate), false);
  });

  check('le verrou d’acquisition d’un processus vivant reste intact', () => {
    reset();
    fs.mkdirSync(gate);
    const owner = `${process.pid}-${randomUUID()}`;
    fs.writeFileSync(path.join(gate, owner), '');
    assert.throws(() => monde.ouvrir(options), /Profil déjà utilisé ou verrou indisponible/u);
    assert.deepEqual(fs.readdirSync(gate), [owner]);
    assert.equal(fs.existsSync(lock), false);
  });

  check('arrêt refusé si la publication échoue, puis réessai écrit et libère le profil', () => {
    reset();
    jeu = monde.ouvrir(options);
    assert.ok(jeu.call('set_collective_focus', { focus: 'conquete' }).meta.autosave.pending > 0);
    const refused = refuseSavePublication(profile, () => jeu.brut('shutdown'));
    assert.equal(refused.ok, false);
    assert.match(refused.error, /Écriture de sauvegarde impossible/u);
    assert.equal(fs.existsSync(lock), true);
    assert.equal(jeu.call('shutdown').meta.hasCareer, true);
    assert.equal(fs.existsSync(lock), false);
    jeu = monde.ouvrir(options);
    assert.equal(jeu.call('snapshot').decisions.training.collective.selected, 'conquete');
  });
} finally {
  close();
  fs.rmSync(temp, { recursive: true, force: true });
}

console.log(`entree-revue3-profil : ${7 - failures}/7`);
if (failures) process.exitCode = 1;
