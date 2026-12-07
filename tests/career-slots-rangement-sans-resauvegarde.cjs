'use strict';
// « Nouvelle carrière » depuis une carrière ouverte : la sauvegarde complète avant rangement est sautée quand le profil sur
// disque est déjà exactement la carrière en mémoire (consultation seulement : aperçus de clubs, défis, banc d'essai), et
// elle a lieu dès qu'une décision, une écriture en attente ou un profil modifié sur disque l'exige. Dans les deux cas la
// carrière rangée est complète et unique. On compte les sauvegardes demandées au moteur (aucun seuil de temps).
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { createBridge } = require('../native/engine/worker.cjs');
const slots = require('../native/engine/career-slots.cjs');

const temp = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-rangement-sans-resauvegarde-'));
const dataDir = path.join(temp, 'PrototypeGodot');
const options = { dataDir, partieJoueur: true, dailyCalendar: true, mandatoryPress: true, internationalCareer: true,
  deferredCommits: true, journal: true, lightErrors: true };
const lireProfil = () => JSON.parse(fs.readFileSync(path.join(dataDir, 'donnees.json'), 'utf8'));
const carriere = store => Object.fromEntries(Object.entries(store).filter(([k]) => slots.CAREER_KEYS.includes(k)));
let host = null, id = 0, sauvegardes = 0;
// Le moteur courant, avec le compte des sauvegardes complètes qu'on lui demande.
function brancher(bridge) {
  const handle = bridge.handle;
  const compte = request => { if (request.command === 'save') sauvegardes++; return handle(request); };
  Object.assign(compte, handle);
  compte.publieIntact = (...args) => handle.publieIntact(...args);
  bridge.handle = compte;
  return bridge;
}
const create = opts => brancher(createBridge(opts));
function ask(command, payload = {}) {
  const r = host.bridge.handle({ id: ++id, command, payload });
  while (!host.bridge.handle.flushStep());
  return r;
}
function ranger() {
  const avant = sauvegardes;
  const r = slots.command({ id: ++id, payload: { action: 'new' } }, host);
  assert.equal(r.ok, true, r.error);
  return { r, sauvegardes: sauvegardes - avant };
}
function ouvrir(slot) {
  const r = slots.command({ id: ++id, payload: { action: 'open', id: slot } }, host);
  assert.equal(r.ok, true, r.error);
  assert.ok(r.model?.club, 'carrière rouverte');
}
// Une décision du manager (entrée de journal) : le rendez-vous du club en attente, sinon la séance de la semaine.
function decider() {
  const scene = ask('snapshot').model?.clubLife?.clubMeetings?.scene;
  const r = scene && !scene.completed && scene.ackAllowed ? ask('club_meeting_ack', { meetingId: scene.id })
    : scene?.completed ? ask('club_meeting_continue', { meetingId: scene.id }) : ask('train', { mode: 'normal' });
  assert.equal(r.ok, true, r.error);
  assert.equal(host.bridge.handle.publieIntact(), false, 'décision en attente d’enregistrement');
}
const rangee = slot => JSON.parse(fs.readFileSync(path.join(dataDir, 'Carrieres', slot, 'carriere.json'), 'utf8'));

try {
  host = { bridge: create(options), options, create, archivedOnExit: null };
  assert.equal(ask('new_career', { mode: 'world-champ', club: 1 }).ok, true);
  assert.equal(ask('save').ok, true);

  // 1. Consultation seulement : aucune sauvegarde, la carrière rangée est celle du disque, à l'identique.
  const m = ask('snapshot').model;
  ask('start_challenges');
  for (const c of (m.meta.champCatalogue || []).filter(c => c.playable !== false).slice(0, 2)) ask('club_preview', { club: c.id });
  const disque = lireProfil();
  const consultation = ranger();
  assert.equal(consultation.sauvegardes, 0, 'consultation : la carrière n’est pas réenregistrée');
  assert.equal(slots.active(dataDir), null, 'plus de carrière en cours');
  const liste1 = slots.list(dataDir);
  assert.equal(liste1.length, 1, 'une seule carrière rangée');
  const premiere = rangee(liste1[0].id);
  assert.equal(premiere.seed, disque.seed);
  assert.deepEqual(premiere.store, carriere(disque.store), 'carrière rangée identique au profil enregistré');

  // 2. Après une décision (journal non vide) : la sauvegarde complète a lieu et la décision est rangée.
  ouvrir(liste1[0].id);
  assert.equal(slots.list(dataDir).length, 0, 'carrière rouverte, plus rangée');
  const rouverte = lireProfil();
  assert.equal(rouverte.seed, disque.seed);
  assert.deepEqual(carriere(rouverte.store), carriere(disque.store), 'rechargement : la carrière rouverte est celle d’avant le rangement');
  decider();
  const apresDecision = ranger();
  assert.equal(apresDecision.sauvegardes, 1, 'décision prise : la carrière est réenregistrée avant rangement');
  const liste2 = slots.list(dataDir);
  assert.equal(liste2.length, 1, 'toujours une seule carrière rangée');
  assert.notDeepEqual(rangee(liste2[0].id).store['bdt-v1'], premiere.store['bdt-v1'], 'la décision est dans la carrière rangée');

  // 3. Profil modifié sur disque depuis le chargement : sauvegarde complète, jamais le fichier du disque tel quel.
  ouvrir(liste2[0].id);
  const fichier = path.join(dataDir, 'donnees.json');
  fs.utimesSync(fichier, new Date(Date.now() + 60_000), new Date(Date.now() + 60_000));
  const disqueTouche = ranger();
  assert.equal(disqueTouche.sauvegardes, 1, 'profil touché sur disque : la carrière est réenregistrée');
  assert.equal(slots.list(dataDir).length, 1);

  // 4. Sauvegarde refusée par le moteur : rien n'est rangé, la carrière reste en cours.
  ouvrir(slots.list(dataDir)[0].id);
  decider();
  const handle = host.bridge.handle;
  host.bridge.handle = Object.assign(request => request.command === 'save' ? { id: request.id, ok: false, error: 'Écriture de sauvegarde impossible : disque plein' } : handle(request), handle);
  const refus = slots.command({ id: ++id, payload: { action: 'new' } }, host);
  host.bridge.handle = handle;
  assert.equal(refus.ok, false);
  assert.ok(slots.active(dataDir)?.club, 'la carrière reste en cours');
  assert.equal(slots.list(dataDir).length, 0, 'rien de rangé');
  console.log('carrières : rangement sans resauvegarde après simple consultation, sauvegarde dès qu’il y a du nouveau');
} finally {
  try { host?.bridge.close(); } catch {}
  fs.rmSync(temp, { recursive: true, force: true });
}
