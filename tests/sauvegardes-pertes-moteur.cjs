'use strict';
// Sauvegardes, derniers cas de perte (P1-11, 25/12/2026), vrai moteur Monde : fichier tenu par un autre programme, disque
// plein, coupure entre deux écritures. Fichiers seuls : tests/sauvegardes-pertes.cjs.
const assert = require('node:assert/strict');
const { createHash } = require('node:crypto');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test, before, after } = require('node:test');
const { ouvrir } = require('./helpers/carriere-monde.cjs');
const { createBridge } = require('../native/engine/worker.cjs');
const { LIMITS } = require('../native/engine/profile-safety.cjs');
const secours = require('../native/engine/profil-secours.cjs');

const PRINCIPAL = 'donnees.json', PRECEDENTE = 'donnees-precedentes.json', JOURNAL = 'journal-actions.jsonl';
const sha = octets => createHash('sha256').update(octets).digest('hex');
let racine, modele, numero = 0, autre, p1, journalP1;
// Carrière 102 : sauvegardée (p1), une décision notée au journal, puis sauvegardée de nouveau.
const jouer = (dataDir, options = {}) => ouvrir({ dataDir, hebdomadaire: true, journal: true, savePolicy: 'mois', ...options });
before(() => {
  racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-pertes-moteur-'));
  modele = path.join(racine, 'modele');
  const jeu = jouer(modele, { seed: 11 }), dir = path.join(modele, 'PrototypeGodot');
  try {
    let model = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102 }));
    model = jeu.call('save');
    autre = model.tactics.attacks.find(o => o.id !== model.tactics.attack).id;
    p1 = fs.readFileSync(path.join(dir, PRINCIPAL));
    jeu.call('set_tactics', { attack: autre, defense: model.tactics.defense });
    journalP1 = fs.readFileSync(path.join(dir, JOURNAL), 'utf8');
    jeu.call('save');
    assert.equal(sha(fs.readFileSync(path.join(dir, PRECEDENTE))), sha(p1));
  } finally { jeu.bridge.close(); }
});
after(() => { if (racine) fs.rmSync(racine, { recursive: true, force: true }); });
function copie() {
  const dataDir = path.join(racine, 'copie-' + (++numero)), dir = path.join(dataDir, 'PrototypeGodot');
  fs.cpSync(modele, dataDir, { recursive: true });
  return { dataDir, dir, file: nom => path.join(dir, nom) };
}
const presents = dir => fs.readdirSync(dir).filter(nom => fs.statSync(path.join(dir, nom)).isFile()).map(nom => sha(fs.readFileSync(path.join(dir, nom))));
function panne(code, methode, quand, geste) {
  const original = fs[methode];
  fs[methode] = (...args) => { if (quand(...args.map(String))) throw Object.assign(Error(code + ': panne'), { code, syscall: methode }); return original(...args); };
  try { return geste(); } finally { fs[methode] = original; }
}
const tenu = (nom, geste) => panne('EBUSY', 'openSync', (file, mode) => path.basename(file) === nom, geste);
const reprendre = (c, jeu) => {
  const host = { bridge: jeu.bridge, options: { dataDir: c.dataDir, seed: 4242, now: 1794315600000, dailyCalendar: false, mandatoryPress: false, internationalCareer: false, matchHighlights: 'dynamique', journal: true, savePolicy: 'mois' }, create: createBridge };
  return { host, reponse: secours.command({ id: 900, command: 'restore_previous', payload: {} }, host) };
};

test('point 3 : fichier principal absent, secours tenu un instant : rien n’est perdu en repartant de zéro', () => {
  const c = copie();
  fs.unlinkSync(c.file(PRINCIPAL));
  let jeu = tenu(PRECEDENTE, () => jouer(c.dataDir, { seed: 22 }));
  try {
    const { meta } = tenu(PRECEDENTE, () => jeu.call('snapshot'));
    assert.equal(meta.recoveryRequired, true, 'pas d’accueil vide');
    assert.equal(meta.recoveryCause, 'disparue');
    assert.equal(meta.previousSave, null);
    assert.equal(tenu(PRECEDENTE, () => jeu.brut('new_career', { mode: 'world-champ', club: 103 })).ok, false);
    // De nouveau lisible : proposée avant toute récupération.
    const refus = jeu.brut('recover_profile', { confirmed: true });
    assert.equal(refus.ok, false);
    assert.match(refus.error, /se lit de nouveau/);
    assert.ok(refus.model.meta.previousSave, 'reprise proposée');
    // Le joueur repart quand même de zéro, et le fichier est encore tenu à ce moment-là.
    panne('EBUSY', 'renameSync', de => path.basename(de) === PRECEDENTE, () => jeu.call('recover_profile', { confirmed: true }));
    jeu.call('new_career', { mode: 'world-champ', club: 103 });
    for (let i = 0; i < 3; i++) { jeu.call('save'); assert.ok(presents(c.dir).includes(sha(p1)), 'secours de la première carrière, sauvegarde ' + (i + 1)); }
    assert.equal(fs.readdirSync(c.dir).filter(n => n.startsWith('donnees-precedentes-conservees-')).length, 1, 'une seule copie gardée');
  } finally { jeu.bridge.close(); }
});

test('point 7 : principal sans carrière, club 102 dans le secours : proposé, puis gardé si l’on crée le club 103', () => {
  const c = copie();
  fs.writeFileSync(c.file(PRINCIPAL), JSON.stringify({ protocol: 1, seed: 1, clock: 1794315600000, store: {} }));
  fs.unlinkSync(c.file(JOURNAL));
  let jeu = jouer(c.dataDir, { seed: 22 });
  try {
    const { meta } = jeu.call('snapshot');
    assert.ok(meta.recoveryRequired && meta.previousSave, 'la sauvegarde du club 102 est proposée');
    assert.equal(meta.recoveryCause, 'sans-carriere');
    panne('EBUSY', 'renameSync', de => path.basename(de) === PRECEDENTE, () => jeu.call('recover_profile', { confirmed: true }));
    jeu.call('new_career', { mode: 'world-champ', club: 103 });
    jeu.call('save');
  } finally { jeu.bridge.close(); }
  // Le jeu relancé entre-temps ne l'oublie pas.
  jeu = jouer(c.dataDir);
  try { jeu.call('save'); } finally { jeu.bridge.close(); }
  assert.ok(presents(c.dir).includes(sha(p1)));
});

test('même carrière : les sauvegardes suivantes ne laissent aucune copie en plus', () => {
  const c = copie(), jeu = jouer(c.dataDir);
  try { for (let i = 0; i < 3; i++) jeu.call('save'); } finally { jeu.bridge.close(); }
  assert.deepEqual(fs.readdirSync(c.dir).filter(n => /conservees|tmp|rollback/.test(n)), []);
});

test('point 4 : sauvegarde abîmée, le journal rend les décisions prises depuis la précédente', () => {
  const c = copie(), entier = fs.readFileSync(c.file(PRINCIPAL));
  // Coupure juste après la publication : le journal suit encore la sauvegarde d'avant. Une ligne la suit (remise à zéro ratée).
  const decision = JSON.parse(journalP1.trim().split('\n').at(-1));
  fs.writeFileSync(c.file(JOURNAL), journalP1 + JSON.stringify({ publication: sha(entier) }) + '\n' + JSON.stringify({ ...decision, p: { ...decision.p, attack: 'apres-un-match' } }) + '\n');
  fs.writeFileSync(c.file(PRINCIPAL), entier.subarray(0, entier.length >> 1));
  const jeu = jouer(c.dataDir);
  let host = null;
  try {
    const { meta } = jeu.call('snapshot');
    assert.ok(meta.previousSave);
    assert.equal(meta.recoveryCause, undefined, 'fichier abîmé : pas d’autre cause');
    const r = reprendre(c, jeu);
    host = r.host;
    assert.equal(r.reponse.ok, true, r.reponse.error);
    assert.equal(r.reponse.model.tactics.attack, autre, 'la dernière décision est là');
    assert.equal(r.reponse.model.meta.autosave.notice.alert, false);
    assert.equal(r.reponse.model.meta.autosave.notice.replayed, 1);
    assert.equal(fs.readdirSync(c.dir).filter(n => n.startsWith('journal-avant-reprise-')).length, 1, 'journal entier gardé à part');
  } finally { (host || jeu).bridge.close(); }
});

test('point 4 : profil tenu un instant au lancement : au lancement suivant, la dernière décision est là', () => {
  const c = copie();
  fs.writeFileSync(c.file(PRINCIPAL), p1);
  fs.writeFileSync(c.file(JOURNAL), journalP1);
  let jeu = tenu(PRINCIPAL, () => jouer(c.dataDir));
  try { assert.equal(jeu.call('snapshot').meta.recoveryRequired, true); } finally { jeu.bridge.close(); }
  jeu = jouer(c.dataDir);
  try { assert.equal(jeu.call('snapshot').tactics.attack, autre); } finally { jeu.bridge.close(); }
  // Repartir de zéro met ce journal à l'abri.
  fs.writeFileSync(c.file(PRINCIPAL), '{');
  fs.writeFileSync(c.file(JOURNAL), journalP1);
  jeu = jouer(c.dataDir);
  try { jeu.call('recover_profile', { confirmed: true }); } finally { jeu.bridge.close(); }
  assert.ok(presents(c.dir).includes(sha(journalP1)));
});

test('point 5 : disque plein pendant la reprise du journal, au second lancement rien ne manque', () => {
  const plein = geste => panne('ENOSPC', 'openSync', (file, mode) => mode === 'wx' && path.basename(file).startsWith('journal-actions.tmp-'), geste);
  const c = copie();
  fs.writeFileSync(c.file(PRINCIPAL), p1);
  // Seconde ligne impossible à rejouer : le journal d'origine est mis à part, les décisions d'avant sont reprises.
  const decision = JSON.parse(journalP1.trim().split('\n').at(-1));
  fs.writeFileSync(c.file(JOURNAL), journalP1 + JSON.stringify({ ...decision, e: decision.e + 1 }) + '\n');
  for (let i = 0; i < 2; i++) assert.throws(() => plein(() => jouer(c.dataDir)), error => /disque est plein/.test(error.message) && !/ENOSPC/.test(error.message));
  let jeu = jouer(c.dataDir);
  try {
    const model = jeu.call('snapshot');
    assert.equal(model.tactics.attack, autre, 'décision reprise');
    assert.equal(model.meta.autosave.notice.alert, true, 'et le joueur est prévenu pour la suite');
  } finally { jeu.bridge.close(); }
  // Journal d'un autre état : même disque plein, l'avertissement n'est pas perdu.
  const d = copie();
  fs.writeFileSync(d.file(JOURNAL), journalP1);
  assert.throws(() => plein(() => jouer(d.dataDir)));
  jeu = jouer(d.dataDir);
  try { assert.match(jeu.call('snapshot').meta.autosave.notice.text, /non repris/); } finally { jeu.bridge.close(); }
});

test('point 8 : toute première sauvegarde trop grosse, aucune sauvegarde n’est annoncée', () => {
  const dataDir = path.join(racine, 'premiere'), jeu = jouer(dataDir);
  const stat = fs.statSync;
  fs.statSync = (file, ...options) => { const r = stat(file, ...options); if (/^donnees\.tmp-/.test(path.basename(String(file)))) r.size = LIMITS.profile + 1; return r; };
  try {
    const refus = jeu.brut('new_career', { mode: 'world-champ', club: 102 });
    assert.equal(refus.ok, false);
    assert.match(refus.error, /trop volumineuse/);
    assert.doesNotMatch(refus.error, /conservée/);
  } finally { fs.statSync = stat; jeu.bridge.close(); }
});
