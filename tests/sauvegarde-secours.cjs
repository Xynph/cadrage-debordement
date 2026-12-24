'use strict';
// Secours de la sauvegarde (audit du 23/12/2026, zone « sauvegarde ») :
//  1. après une coupure, un verrou resté sur le disque ne bloque plus l'ouverture du jeu ;
//  2. sauvegarde principale abîmée : la précédente, intacte, est proposée et reprise ;
//  3. après « repartir de zéro », la sauvegarde suivante n'efface pas la précédente restée saine.
const assert = require('node:assert/strict');
const { spawn } = require('node:child_process');
const { createHash } = require('node:crypto');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const test = require('node:test');
const { ouvrir } = require('./helpers/carriere-monde.cjs');
const { createBridge } = require('../native/engine/worker.cjs');
const secours = require('../native/engine/profil-secours.cjs');

const DEJA_OUVERT = /déjà ouvert/;
const sha = file => createHash('sha256').update(fs.readFileSync(file)).digest('hex');
const jetable = nom => fs.mkdtempSync(path.join(process.env.TEMP || os.tmpdir(), 'rl27-secours-' + nom + '-'));
const profil = temp => { const dir = path.join(temp, 'PrototypeGodot'); fs.mkdirSync(dir, { recursive: true }); return dir; };
const ancien = (file, minutes = 60) => { const quand = new Date(Date.now() - minutes * 60000); fs.utimesSync(file, quand, quand); };
// Le jeu s'ouvre puis se referme sans rien laisser derrière lui.
function ouvreEtFerme(temp) {
  const bridge = createBridge({ dataDir: temp });
  bridge.close();
  const restes = fs.readdirSync(path.join(temp, 'PrototypeGodot')).filter(nom => /^profil\./.test(nom));
  assert.deepEqual(restes, [], 'aucun verrou ne reste après la fermeture');
}

test('verrou resté après une coupure, numéro repris par un autre programme : le jeu s’ouvre', () => {
  const temp = jetable('pid');
  try {
    // Le processus de ce test est vivant, mais il a démarré bien après l'écriture du verrou : ce n'est pas l'ancien jeu.
    const lock = path.join(profil(temp), 'profil.lock');
    fs.writeFileSync(lock, JSON.stringify({ pid: process.pid, owner: 'ancien-jeu' }));
    ancien(lock);
    ouvreEtFerme(temp);
    // Ancien format du verrou (numéro seul).
    fs.writeFileSync(lock, String(process.pid));
    ancien(lock);
    ouvreEtFerme(temp);
  } finally { fs.rmSync(temp, { recursive: true, force: true }); }
});

test('jeu vraiment ouvert : la seconde ouverture reste refusée', async () => {
  const temp = jetable('vivant');
  const enfant = spawn(process.execPath, ['-e', 'setInterval(()=>{},1000)'], { stdio: 'ignore', windowsHide: true });
  let premier = null;
  try {
    await new Promise((resolve, reject) => { enfant.once('spawn', resolve); enfant.once('error', reject); });
    // Verrou posé par un autre programme encore vivant, démarré avant l'écriture du verrou.
    const lock = path.join(profil(temp), 'profil.lock');
    fs.writeFileSync(lock, JSON.stringify({ pid: enfant.pid, owner: 'autre-fenetre' }));
    assert.throws(() => createBridge({ dataDir: temp }), DEJA_OUVERT);
    assert.equal(JSON.parse(fs.readFileSync(lock, 'utf8')).owner, 'autre-fenetre', 'verrou du jeu ouvert intact');
    // Garde d'ouverture tenue par ce même programme vivant.
    fs.unlinkSync(lock);
    const gate = path.join(temp, 'PrototypeGodot', 'profil.acquisition');
    fs.mkdirSync(gate);
    fs.writeFileSync(path.join(gate, 'owner'), 'jeton\n' + enfant.pid);
    assert.throws(() => createBridge({ dataDir: temp }), DEJA_OUVERT);
    assert.equal(fs.readFileSync(path.join(gate, 'owner'), 'utf8'), 'jeton\n' + enfant.pid, 'garde du jeu ouvert intacte');
    fs.rmSync(gate, { recursive: true });
    // Deux ouvertures dans le même programme.
    premier = createBridge({ dataDir: temp });
    assert.throws(() => createBridge({ dataDir: temp }), DEJA_OUVERT);
  } finally {
    try { premier?.close(); } catch {}
    enfant.kill();
    fs.rmSync(temp, { recursive: true, force: true });
  }
});

test('garde d’ouverture abandonnée par une coupure : le jeu s’ouvre', () => {
  const cas = {
    // Coupure pendant la pose de la garde, numéro du programme noté : il n'existe plus.
    'programme disparu': gate => fs.writeFileSync(path.join(gate, 'owner'), 'jeton\n2147483646'),
    // Numéro repris par un programme démarré après la garde.
    'numéro repris': gate => { fs.writeFileSync(path.join(gate, 'owner'), 'jeton\n' + process.pid); ancien(path.join(gate, 'owner')); ancien(gate); },
    // Garde d'une version précédente du jeu (sans numéro), ou coupée avant d'être signée : reprise une fois ancienne.
    'sans numéro, ancienne': gate => { fs.writeFileSync(path.join(gate, 'owner'), 'jeton'); ancien(gate, 5); },
    'vide, ancienne': gate => ancien(gate, 5),
  };
  for (const [nom, poser] of Object.entries(cas)) {
    const temp = jetable('garde');
    try {
      const gate = path.join(profil(temp), 'profil.acquisition');
      fs.mkdirSync(gate);
      poser(gate);
      assert.doesNotThrow(() => ouvreEtFerme(temp), nom);
    } finally { fs.rmSync(temp, { recursive: true, force: true }); }
  }
});

// Carrière Monde sauvegardée deux fois (principale + précédente), puis sauvegarde principale coupée à moitié.
function carriereAbimee() {
  const jeu = ouvrir({ hebdomadaire: true, journal: true });
  const dir = jeu.call('new_career', { mode: 'world-champ', club: 102 }).meta.dataDir;
  const club = jeu.call('save').club.name;
  jeu.bridge.close();
  const principal = path.join(dir, 'donnees.json'), precedent = path.join(dir, 'donnees-precedentes.json');
  assert.ok(fs.existsSync(precedent), 'sauvegarde précédente écrite');
  const entier = fs.readFileSync(principal);
  fs.writeFileSync(principal, entier.subarray(0, entier.length >> 1));
  return { jeu, dir, club, principal, precedent, saine: sha(precedent), abimee: sha(principal) };
}
const copies = dir => fs.readdirSync(dir).filter(nom => fs.statSync(path.join(dir, nom)).isFile()).map(nom => sha(path.join(dir, nom)));

test('sauvegarde principale abîmée : la précédente est proposée puis reprise', () => {
  const c = carriereAbimee();
  let reprise = null, host = null;
  try {
    reprise = ouvrir({ dataDir: c.jeu.dataDir, hebdomadaire: true, journal: true });
    const { meta, club } = reprise.call('snapshot');
    assert.equal(club, null);
    assert.equal(meta.recoveryRequired, true);
    assert.ok(meta.previousSave && Number.isFinite(meta.previousSave.savedAt), 'la sauvegarde précédente est proposée');
    host = { bridge: reprise.bridge, options: { dataDir: c.jeu.dataDir, seed: 4242, now: 1794315600000, dailyCalendar: false, mandatoryPress: false, internationalCareer: false, matchHighlights: 'dynamique', journal: true }, create: createBridge };
    const reponse = secours.command({ id: 9, command: 'restore_previous', payload: {} }, host);
    assert.equal(reponse.ok, true, reponse.error);
    assert.equal(reponse.reopened, true);
    assert.equal(reponse.model.club?.name, c.club, 'la carrière est de retour');
    assert.equal(reponse.model.meta.recoveryRequired, false);
    assert.equal(reponse.model.meta.previousSave, null);
    assert.equal(sha(c.principal), c.saine, 'la sauvegarde reprise est la précédente, octet pour octet');
    assert.ok(copies(c.dir).includes(c.abimee), 'le fichier abîmé est gardé à côté');
    // La carrière reprise se sauvegarde et se rouvre normalement.
    const sauve = host.bridge.handle({ id: 10, command: 'save', payload: {} });
    assert.equal(sauve.ok, true, sauve.error);
    host.bridge.close();
    host.bridge = createBridge(host.options);
    const relu = host.bridge.handle({ id: 11, command: 'snapshot', payload: {} });
    assert.equal(relu.model.club?.name, c.club);
    assert.equal(relu.model.meta.recoveryRequired, false);
  } finally {
    try { host ? host.bridge.close() : reprise?.bridge.close(); } catch {}
    fs.rmSync(c.jeu.dataDir, { recursive: true, force: true });
  }
});

test('repartir de zéro puis sauvegarder : la sauvegarde précédente saine existe toujours', () => {
  const c = carriereAbimee();
  let reprise = null;
  try {
    reprise = ouvrir({ dataDir: c.jeu.dataDir, hebdomadaire: true, journal: true });
    const { meta } = reprise.call('recover_profile', { confirmed: true });
    assert.equal(meta.recoveryRequired, false);
    assert.equal(sha(meta.recoveryBackup), c.abimee, 'le fichier abîmé est gardé');
    assert.ok(copies(c.dir).includes(c.saine), 'sauvegarde saine présente après la récupération');
    reprise.call('new_career', { mode: 'world-champ', club: 103 });
    assert.ok(copies(c.dir).includes(c.saine), 'sauvegarde saine présente après la première sauvegarde');
    reprise.call('save');
    reprise.call('save');
    assert.ok(copies(c.dir).includes(c.saine), 'sauvegarde saine présente après les sauvegardes suivantes');
    // La nouvelle carrière a bien ses deux fichiers à elle.
    for (const nom of ['donnees.json', 'donnees-precedentes.json']) assert.doesNotThrow(() => JSON.parse(fs.readFileSync(path.join(c.dir, nom), 'utf8')), nom);
  } finally {
    try { reprise?.bridge.close(); } catch {}
    fs.rmSync(c.jeu.dataDir, { recursive: true, force: true });
  }
});
