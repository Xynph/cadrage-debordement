'use strict';
// « Sauvegarder sous » comme FM (24/12/2026) : plusieurs sauvegardes nommées d'une même carrière, remplacées ou supprimées
// seulement après confirmation ; messages de sauvegarde en français ; petits défauts de la zone sauvegarde.
// Refus pendant un match : tests/sauvegarder-sous-match.cjs.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const test = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const { createBridge } = require('../native/engine/worker.cjs');
const slots = require('../native/engine/career-slots.cjs');

const ANGLAIS = /unexpected|token|JSON|cannot read|undefined|no space|permitted|ENOENT|ENOSPC/i;
const lire = file => JSON.parse(fs.readFileSync(file, 'utf8'));
// Profil de fichiers seuls, sans moteur.
function dossier(t) {
  const temp = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-sous-')), dir = path.join(temp, 'PrototypeGodot');
  fs.mkdirSync(dir);
  t.after(() => fs.rmSync(temp, { recursive: true, force: true }));
  const ecrire = (round, seed = 7) => fs.writeFileSync(path.join(dir, 'donnees.json'), JSON.stringify({ protocol: 1, seed, clock: 1000 + round,
    store: { 'bdt-v1': JSON.stringify({ club: 0, season: 2026, round, clubs: [{ name: 'Club A' }] }), 'bdt-reglages': 'x' } }));
  const ouverte = () => { const p = lire(path.join(dir, 'donnees.json')); return p.store['bdt-v1'] ? JSON.parse(p.store['bdt-v1']).round : null; };
  return { dir, ecrire, ouverte, carrieres: path.join(dir, 'Carrieres') };
}

test('fichiers : plusieurs sauvegardes nommées, remplacement et suppression confirmés', t => {
  const { dir, ecrire, ouverte } = dossier(t);
  ecrire(3);
  const avant = fs.readFileSync(path.join(dir, 'donnees.json'), 'utf8');
  const a = slots.sauverSous(dir, { nom: '  Avant \n la finale ', apercu: slots.apercu({ jour: '2027-05-30' }) });
  assert.equal(fs.readFileSync(path.join(dir, 'donnees.json'), 'utf8'), avant, 'la carrière ouverte ne bouge pas');
  ecrire(4);
  const b = slots.sauverSous(dir, { nom: 'Après la finale' });
  const nommees = () => Object.fromEntries(slots.list(dir).map(e => [e.nom, e.round]));
  assert.deepEqual(nommees(), { 'Avant la finale': 3, 'Après la finale': 4 });
  assert.equal(slots.list(dir).find(e => e.id === a).apercu.jour, '2027-05-30', 'date du jeu');
  // Nom vide, trop long ou déjà pris.
  assert.throws(() => slots.sauverSous(dir, { nom: ' \t ' }), /Donne un nom/);
  assert.throws(() => slots.sauverSous(dir, { nom: 'x'.repeat(61) }), /60 caractères/);
  assert.throws(() => slots.sauverSous(dir, { nom: 'AVANT LA FINALE' }), /porte déjà le nom/);
  // Remplacer : confirmation obligatoire, même identifiant, une seule entrée.
  ecrire(5);
  assert.throws(() => slots.sauverSous(dir, { nom: 'Avant la finale', remplace: a }), /Confirmation requise/);
  assert.throws(() => slots.sauverSous(dir, { nom: 'Après la finale', remplace: a, confirmed: true }), /porte déjà le nom/);
  assert.deepEqual(nommees(), { 'Avant la finale': 3, 'Après la finale': 4 }, 'refus : rien ne bouge');
  assert.equal(slots.sauverSous(dir, { nom: 'Avant la finale', remplace: a, confirmed: true }), a);
  assert.deepEqual(nommees(), { 'Avant la finale': 5, 'Après la finale': 4 });
  // Une carrière rangée sans nom n'est jamais remplacée.
  const rangee = slots.stash(dir);
  slots.restore(dir, b);
  assert.throws(() => slots.sauverSous(dir, { nom: 'Z', remplace: rangee, confirmed: true }), /introuvable/);
  // Rouvrir une sauvegarde nommée la laisse en place.
  assert.equal(ouverte(), 4);
  assert.equal(slots.list(dir).length, 3);
  assert.throws(() => slots.remove(dir, b, false), /confirmation/);
  slots.remove(dir, b, true);
  assert.deepEqual(slots.list(dir).map(e => e.id).sort(), [a, rangee].sort());
  assert.deepEqual(fs.readdirSync(path.join(dir, 'Carrieres')).filter(n => n.startsWith('.')), [], 'aucun dossier de travail laissé');
});

test('fichiers : échec ou coupure pendant un remplacement, l’ancienne sauvegarde reste', t => {
  const { dir, ecrire, carrieres } = dossier(t);
  ecrire(1);
  const id = slots.sauverSous(dir, { nom: 'A' });
  ecrire(2);
  const rename = fs.renameSync;
  fs.renameSync = (from, to) => {
    if (path.basename(String(from)).startsWith('.preparation-')) throw Object.assign(Error('ENOSPC: no space left on device'), { code: 'ENOSPC', syscall: 'rename' });
    return rename(from, to);
  };
  try { assert.throws(() => slots.sauverSous(dir, { nom: 'A', remplace: id, confirmed: true })); } finally { fs.renameSync = rename; }
  assert.deepEqual(slots.list(dir).map(e => [e.nom, e.round]), [['A', 1]]);
  // Coupure entre les deux renommages.
  fs.renameSync(path.join(carrieres, id), path.join(carrieres, '.remplacee-' + id));
  assert.deepEqual(slots.list(dir).map(e => [e.id, e.round]), [[id, 1]]);
});

test('fichiers : fiche abîmée, la carrière reste dans la liste ; carrière abîmée, message français', t => {
  const { dir, ecrire, carrieres } = dossier(t);
  ecrire(6);
  const nommee = slots.sauverSous(dir, { nom: 'Mémoire' }), id = slots.stash(dir);
  for (const cible of [nommee, id]) fs.writeFileSync(path.join(carrieres, cible, 'resume.json'), '{"vers');
  assert.deepEqual(slots.list(dir).map(e => [e.id, e.nom, e.club, e.round]).sort(), [[nommee, 'Mémoire', 'Club A', 6], [id, undefined, 'Club A', 6]].sort());
  assert.equal(lire(path.join(carrieres, id, 'resume.json')).club, 'Club A', 'fiche refaite');
  fs.writeFileSync(path.join(carrieres, id, 'carriere.json'), '{"version":1,');
  assert.throws(() => slots.restore(dir, id), error => /illisible/.test(error.message) && !ANGLAIS.test(error.message));
  assert.ok(fs.existsSync(path.join(carrieres, id, 'carriere.json')), 'jamais effacée');
});

test('fichiers : rouvrir une carrière n’efface ni un journal conservé ni la dernière copie d’une carrière perdue', t => {
  const { dir, ecrire } = dossier(t);
  ecrire(1);
  const id = slots.stash(dir);
  // Profil principal disparu : il ne reste que la sauvegarde précédente et un journal mis de côté par le moteur.
  ecrire(9);
  fs.renameSync(path.join(dir, 'donnees.json'), path.join(dir, 'donnees-precedentes.json'));
  fs.writeFileSync(path.join(dir, 'journal-conserve-1.jsonl'), 'décisions');
  slots.restore(dir, id);
  assert.equal(fs.readFileSync(path.join(dir, 'journal-conserve-1.jsonl'), 'utf8'), 'décisions');
  const gardees = fs.readdirSync(dir).filter(n => n.startsWith('donnees-precedentes-conservees-'));
  assert.equal(gardees.length, 1);
  assert.equal(JSON.parse(lire(path.join(dir, gardees[0])).store['bdt-v1']).round, 9);
});

test('fichiers : secours verrouillé pendant un changement de carrière, rien n’est changé à moitié', t => {
  const { dir, ecrire, ouverte } = dossier(t);
  const secours = path.join(dir, 'donnees-precedentes.json'), rename = fs.renameSync;
  // Fichier tenu par un antivirus : tout renommage de la sauvegarde précédente est refusé.
  const verrouille = geste => {
    fs.renameSync = (from, to) => { if (path.basename(String(from)) === 'donnees-precedentes.json') throw Object.assign(Error('EBUSY: resource busy or locked'), { code: 'EBUSY', syscall: 'rename' }); return rename(from, to); };
    try { assert.throws(geste); } finally { fs.renameSync = rename; }
  };
  ecrire(2);
  fs.writeFileSync(secours, 'secours de 2');
  verrouille(() => slots.stash(dir));
  assert.equal(ouverte(), 2, 'la carrière reste ouverte');
  assert.equal(fs.readFileSync(secours, 'utf8'), 'secours de 2');
  assert.deepEqual(slots.list(dir), [], 'aucun doublon');
  const id = slots.stash(dir);
  verrouille(() => slots.restore(dir, id));
  assert.equal(ouverte(), null, 'pas rouverte à moitié');
  assert.deepEqual(slots.list(dir).map(e => e.id), [id]);
  slots.restore(dir, id);
  assert.equal(ouverte(), 2);
  assert.equal(fs.readFileSync(secours, 'utf8'), 'secours de 2');
});

test('moteur Monde : sauvegarder sous, continuer, rouvrir ; profil abîmé expliqué en français', t => {
  const jeu = ouvrir({ hebdomadaire: true, journal: true });
  const host = { bridge: jeu.bridge, options: { dataDir: jeu.dataDir, journal: true, dailyCalendar: false, mandatoryPress: false, internationalCareer: false }, create: createBridge };
  t.after(() => { try { host.bridge.close(); } catch {} jeu.fermer(); });
  let requete = 1000;
  const commander = (action, charge = {}) => slots.command({ id: ++requete, payload: { action, ...charge } }, host);
  const envoyer = (command, payload = {}) => host.bridge.handle({ id: ++requete, command, payload });
  const export_ = () => { const r = envoyer('export'); assert.equal(r.ok, true, r.error); const d = JSON.parse(r.model.meta.exportText); return JSON.stringify(d.state ?? d.data); };
  creer(jeu);
  const depart = export_();
  let r = commander('save_as', { nom: 'Départ', apercu: { jour: '2026-07-01' } });
  assert.equal(r.ok, true, r.error);
  assert.ok(r.model?.club && r.careerSlots.active, 'la carrière reste ouverte, modèle joint');
  assert.equal(r.reopened, undefined);
  assert.deepEqual(r.careerSlots.saved.map(e => [e.nom, e.apercu.jour]), [['Départ', '2026-07-01']]);
  const id = r.careerSlots.saved[0].id;
  // Rouvrir sans avoir rien changé : aucun doublon dans la liste.
  r = commander('open', { id });
  assert.equal(r.ok, true, r.error);
  assert.deepEqual(r.careerSlots.saved.map(e => e.id), [id], 'carrière identique à la sauvegarde : pas de doublon');
  assert.equal(export_(), depart, 'même carrière');
  // Une décision, puis retour à la sauvegarde : la partie en cours est rangée, la sauvegarde nommée reste.
  assert.equal(envoyer('train', { mode: 'intense' }).ok, true);
  r = commander('open', { id });
  assert.equal(r.ok, true, r.error);
  assert.equal(r.careerSlots.saved.length, 2);
  assert.equal(r.careerSlots.saved.filter(e => e.id === id && e.nom === 'Départ').length, 1);
  assert.equal(export_(), depart, 'retour exact à la sauvegarde');
  // Refus : rien ne change.
  for (const [charge, attendu] of [[{ nom: '' }, /Donne un nom/], [{ nom: 'départ' }, /porte déjà le nom/], [{ nom: 'Départ', id }, /Confirmation requise/]]) {
    const refus = commander('save_as', charge);
    assert.equal(refus.ok, false);
    assert.match(refus.error, attendu);
    assert.equal(refus.careerSlots.saved.length, 2);
  }
  // Fichier principal disparu : la sauvegarde précédente est proposée, puis reprise.
  assert.equal(envoyer('save').ok, true);
  host.bridge.close();
  const principal = path.join(jeu.dataDir, 'PrototypeGodot', 'donnees.json');
  fs.unlinkSync(principal);
  host.bridge = createBridge(host.options);
  const perdu = envoyer('snapshot').model.meta;
  assert.ok(perdu.recoveryRequired && perdu.previousSave, 'sauvegarde précédente proposée');
  r = require('../native/engine/profil-secours.cjs').command({ id: ++requete }, host);
  assert.ok(r.ok && r.model.club, r.error);
  // Profil coupé au milieu : le joueur lit une phrase française, pas l'erreur du lecteur JSON.
  host.bridge.close();
  const file = path.join(jeu.dataDir, 'PrototypeGodot', 'donnees.json');
  fs.writeFileSync(file, fs.readFileSync(file).subarray(0, 5000));
  host.bridge = createBridge(host.options);
  const refus = envoyer('train', { mode: 'intense' });
  assert.equal(refus.ok, false);
  assert.match(refus.error, /^Sauvegarde illisible : le fichier est abîmé ou incomplet\./);
  assert.doesNotMatch(refus.error, ANGLAIS);
});
