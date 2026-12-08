'use strict';
// Plusieurs carrières enregistrées (19/11/2026).
// La carrière ouverte reste dans `donnees.json` (inchangé pour tout le reste du moteur, des outils et des tests) :
// une ancienne sauvegarde unique devient donc d'elle-même la première carrière, sans aucune conversion.
// Les autres carrières sont rangées, moteur fermé, dans `Carrieres/<uuid>/` :
//   carriere.json   {version:1, id, seed, clock, store:{clés de carrière}}  (aléatoire et horloge de cette carrière)
//   resume.json     {version:1, id, club, season, round, savedAt, apercu?}  (liste sans relire la carrière)
//                   apercu (07/12/2026, écran « Reprendre ») : {club:{name,abbr,slug,color,color2}, league, rank, teams,
//                   last:[pour,contre], trust}, joint par l'interface au rangement ; absent des carrières rangées avant.
//   donnees-precedentes.json, journal-*.jsonl                              (secours de cette carrière, s'il y en a)
// La reprise avant le match suit la carrière : le moteur enregistre d'abord (pendant un match, l'état d'avant le coup
// d'envoi), puis la carrière part avec ses propres clés (dont `bdt-matchday-pending`).
// Exemple : `stash(dir)` range la carrière ouverte, `restore(dir, id)` la rouvre, `list(dir)` les décrit.
const fs = require('node:fs');
const path = require('node:path');
const { randomUUID } = require('node:crypto');
const { checkProfileSize, createStore } = require('./profile-safety.cjs');
const { materialize, TEXTS } = require('./model-delta.cjs');

const CAREER_KEYS = ['bdt-v1', 'bdt-backup-v1', 'bdt-before-import', 'bdt-recovery-invalid', 'bdt-backup-development', 'bdt-backup-economy', 'bdt-matchday-pending', 'bdt-exported-at'];
const ID = /^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/;
const SIDE_FILE = name => name === 'donnees-precedentes.json' || /^journal-.*\.jsonl$/.test(name);
const refusal = message => { throw Error('Carrières : ' + message); };

// Profil refusé par le lecteur du moteur : la cause vient du lecteur (tooLarge, profile-safety.cjs), jamais du texte.
const refusedProfile = error => {
  const message = error?.tooLarge ? 'Sauvegarde trop volumineuse : la dernière sauvegarde est conservée.' : 'Sauvegarde illisible : la dernière sauvegarde est conservée.';
  throw Object.assign(Error(message), { profileRefused: true });
};

const root = dataDir => path.join(dataDir, 'Carrieres');
function writeAtomic(target, text, sizeErrorPrefix) {
  const temp = target + '.tmp-' + randomUUID();
  try {
    const fd = fs.openSync(temp, 'wx');
    try { fs.writeFileSync(fd, text); fs.fsyncSync(fd); } finally { fs.closeSync(fd); }
    if (path.basename(target) === 'donnees.json') checkProfileSize(temp, sizeErrorPrefix);
    fs.renameSync(temp, target);
  } catch (error) {
    try { fs.unlinkSync(temp); } catch {}
    throw error;
  }
}
function readProfile(dataDir) {
  const file = path.join(dataDir, 'donnees.json');
  if (!fs.existsSync(file)) return null;
  // Même lecteur que le moteur : plafond du profil, ancienne copie d'avant import relue compactée.
  let saved;
  try { saved = JSON.parse(createStore(dataDir).readProfile(file)); } catch (error) { refusedProfile(error); }
  if (saved?.protocol !== 1 || !saved.store || typeof saved.store !== 'object' || Array.isArray(saved.store)) refusedProfile(null);
  return saved;
}
// Résumé lisible d'une carrière (club, saison, journée) depuis son texte enregistré.
function summarize(text) {
  try {
    let state = JSON.parse(text);
    if (state && state.state && typeof state.state === 'object') state = state.state;
    const club = state?.clubs?.[state.club]?.name;
    return { club: typeof club === 'string' ? club.slice(0, 160) : 'Carrière', season: Number.isInteger(state?.season) ? state.season : null, round: Number.isInteger(state?.round) ? state.round : null };
  } catch { return { club: 'Carrière', season: null, round: null }; }
}
// Aperçu affiché par l'écran « Reprendre » (blason, division, rang, dernier score, confiance) : l'interface le lit sur le
// modèle de la carrière ouverte et le joint à « new » / « open » ; il est seulement recopié, borné, dans resume.json.
// La carrière elle-même n'est pas touchée. null si absent ou mal formé.
const nombre = value => typeof value === 'number' && Number.isFinite(value) ? value : null;
const texte = value => typeof value === 'string' ? value.slice(0, 160) : null;
function apercu(vue) {
  if (!vue || typeof vue !== 'object' || Array.isArray(vue)) return null;
  const club = {};
  if (vue.club && typeof vue.club === 'object') for (const key of ['name', 'abbr', 'slug', 'color', 'color2']) if (texte(vue.club[key]) != null) club[key] = texte(vue.club[key]);
  const last = Array.isArray(vue.last) && vue.last.length === 2 && vue.last.every(n => nombre(n) != null) ? vue.last.map(Math.round) : null;
  const trust = nombre(vue.trust);
  return { club, league: texte(vue.league), rank: nombre(vue.rank), teams: nombre(vue.teams), last, trust: trust == null ? null : Math.round(Math.min(100, Math.max(0, trust))) };
}
function slotDir(dataDir, id) {
  if (typeof id !== 'string' || !ID.test(id)) refusal('identifiant invalide.');
  const target = path.join(root(dataDir), id);
  const stat = fs.existsSync(target) ? fs.lstatSync(target) : null;
  if (!stat || !stat.isDirectory() || stat.isSymbolicLink()) refusal('carrière introuvable.');
  return target;
}
function readSlot(source, id) {
  const slot = JSON.parse(fs.readFileSync(path.join(source, 'carriere.json'), 'utf8'));
  if (slot.version !== 1 || slot.id !== id || typeof slot.store?.['bdt-v1'] !== 'string') refusal('carrière rangée illisible ; elle est conservée.');
  return slot;
}
// Un import reste possible si la carrière rangée a été supprimée ou ne peut plus être lue.
function archivedCareer(dataDir, id) {
  if (!id) return null;
  try { const slot = readSlot(slotDir(dataDir, id), id); return { text: slot.store['bdt-v1'], seed: slot.seed }; }
  catch { return null; }
}
function hasActive(dataDir) {
  const saved = readProfile(dataDir);
  return !!saved && typeof saved.store['bdt-v1'] === 'string';
}
// Carrière ouverte décrite comme une carrière rangée (null s'il n'y en a pas).
function active(dataDir) {
  const saved = readProfile(dataDir);
  if (!saved || typeof saved.store['bdt-v1'] !== 'string') return null;
  const savedAt = fs.statSync(path.join(dataDir, 'donnees.json')).mtime.toISOString();
  return { ...summarize(saved.store['bdt-v1']), savedAt, savedAtLocal: heureLocale(savedAt) };
}
// Date d'enregistrement à l'heure du PC À CETTE DATE (heure d'été ou d'hiver du jour de l'enregistrement, pas du jour de
// lecture) : « 2026-12-06T21:08:00 » ; null si illisible.
function heureLocale(iso) {
  const date = new Date(iso);
  if (Number.isNaN(date.getTime())) return null;
  return new Date(date.getTime() - date.getTimezoneOffset() * 60000).toISOString().slice(0, 19);
}
function list(dataDir) {
  if (!fs.existsSync(root(dataDir))) return [];
  const entries = [];
  for (const id of fs.readdirSync(root(dataDir))) {
    if (!ID.test(id)) continue;
    try {
      const meta = JSON.parse(fs.readFileSync(path.join(root(dataDir), id, 'resume.json'), 'utf8'));
      if (meta.version !== 1 || meta.id !== id) continue;
      entries.push({ id, club: String(meta.club), season: meta.season, round: meta.round, savedAt: String(meta.savedAt), savedAtLocal: heureLocale(String(meta.savedAt)), ...(meta.apercu && typeof meta.apercu === 'object' ? { apercu: meta.apercu } : {}) });
    } catch { /* rangement interrompu : ignoré, jamais effacé */ }
  }
  return entries.sort((a, b) => b.savedAt.localeCompare(a.savedAt) || a.id.localeCompare(b.id));
}
// Range la carrière ouverte ; le profil garde réglages, packs et préférences. Renvoie l'identifiant (null : rien à ranger).
function stash(dataDir, vue = null) {
  const saved = readProfile(dataDir);
  if (!saved || typeof saved.store['bdt-v1'] !== 'string') return null;
  const id = randomUUID(), career = {};
  for (const key of CAREER_KEYS) if (Object.hasOwn(saved.store, key)) career[key] = saved.store[key];
  fs.mkdirSync(root(dataDir), { recursive: true });
  const temporary = path.join(root(dataDir), '.preparation-' + id), target = path.join(root(dataDir), id);
  fs.mkdirSync(temporary);
  try {
    writeAtomic(path.join(temporary, 'carriere.json'), JSON.stringify({ version: 1, id, seed: saved.seed, clock: saved.clock, store: career }));
    writeAtomic(path.join(temporary, 'resume.json'), JSON.stringify({ version: 1, id, ...summarize(career['bdt-v1']), savedAt: fs.statSync(path.join(dataDir, 'donnees.json')).mtime.toISOString(), ...(vue ? { apercu: vue } : {}) }));
    fs.renameSync(temporary, target);
  } catch (error) {
    try { fs.rmSync(temporary, { recursive: true, force: true }); } catch {}
    refusal('rangement impossible ; la carrière ouverte est conservée. ' + error.message);
  }
  const store = { ...saved.store };
  for (const key of CAREER_KEYS) delete store[key];
  try {
    writeAtomic(path.join(dataDir, 'donnees.json'), JSON.stringify({ ...saved, store }), 'Écriture de sauvegarde impossible : ');
  } catch (error) {
    // Profil non réécrit : la carrière reste ouverte, sa copie rangée est retirée pour ne pas la dédoubler.
    try { fs.rmSync(target, { recursive: true, force: true }); } catch {}
    throw error;
  }
  for (const name of fs.readdirSync(dataDir)) if (SIDE_FILE(name)) fs.renameSync(path.join(dataDir, name), path.join(target, name));
  return id;
}
// Rouvre une carrière rangée ; la carrière ouverte doit avoir été rangée avant.
function restore(dataDir, id) {
  const source = slotDir(dataDir, id);
  if (hasActive(dataDir)) refusal('une carrière est déjà ouverte.');
  const slot = readSlot(source, id);
  const saved = readProfile(dataDir) || { protocol: 1, seed: slot.seed, clock: slot.clock, store: {} };
  writeAtomic(path.join(dataDir, 'donnees.json'),
    JSON.stringify({ ...saved, seed: slot.seed, clock: slot.clock, store: { ...saved.store, ...slot.store } }),
    'Écriture de sauvegarde impossible : ');
  for (const name of fs.readdirSync(dataDir)) if (SIDE_FILE(name)) fs.unlinkSync(path.join(dataDir, name));
  for (const name of fs.readdirSync(source)) if (SIDE_FILE(name)) fs.renameSync(path.join(source, name), path.join(dataDir, name));
  fs.rmSync(source, { recursive: true });
  return id;
}
function remove(dataDir, id, confirmed) {
  if (confirmed !== true) refusal('confirmation requise pour supprimer une carrière.');
  const target = slotDir(dataDir, id);
  fs.rmSync(target, { recursive: true });
  return id;
}
// Sauvegarde complète de la carrière ouverte avant de fermer le moteur, sautée quand le profil sur disque est déjà
// exactement la carrière en mémoire (worker.cjs, handle.publieIntact : journal vide, rien en attente, même magasin) :
// elle réécrirait le même profil et coûte ≈ 1,2 s sur une grosse carrière.
function enregistrer(host, id) {
  const intact = typeof host.bridge.handle.publieIntact === 'function' && host.bridge.handle.publieIntact();
  return intact ? { id, ok: true, skipped: true } : host.bridge.handle({ id, command: 'save', payload: {} });
}
// Commande `career_slots` du moteur (worker.cjs, mode stdio) : {action:'list'|'new'|'open'|'delete', id?, confirmed?}.
// `new` et `open` enregistrent la carrière ouverte, ferment le moteur, déplacent les carrières puis relancent le moteur ;
// la réponse porte alors le modèle complet de la carrière ouverte. Toutes les réponses portent `careerSlots`.
function command(request, host) {
  const id = request.id ?? null, payload = request.payload || {}, action = payload.action;
  const base = host.options.dataDir;
  const dataDir = path.resolve(base, path.basename(base) === 'PrototypeGodot' ? '' : 'PrototypeGodot');
  // Profil refusé (trop volumineux, illisible) : aucune carrière ouverte, la liste répond quand même (pas de boucle à l'Accueil).
  const openCareer = () => { try { return active(dataDir); } catch (error) { if (error.profileRefused) return null; throw error; } };
  const describe = () => ({ active: openCareer(), saved: list(dataDir) });
  // Modèle joint à chaque réponse : l'interface attend un modèle pour terminer la commande.
  const current = () => ({ ...host.bridge.handle({ id, command: 'snapshot', payload: {} }), careerSlots: describe() });
  try {
    if (action === 'list') {
      // Sans club en mémoire, la liste part sans modèle : l'interface ne redessine pas l'Accueil, dont la page
      // « Mes carrières » redemanderait aussitôt la liste (boucle).
      const snapshot = host.bridge.handle({ id, command: 'snapshot', payload: {} });
      if (!snapshot.ok || materialize(snapshot).model?.club) return { ...snapshot, careerSlots: describe() };
      const reply = {};
      for (const key of Object.keys(snapshot)) reply[key] = snapshot[key];
      return { ...reply, model: null, careerSlots: describe() };
    }
    if (action === 'delete') { remove(dataDir, payload.id, payload.confirmed); return current(); }
    if (action !== 'new' && action !== 'open') refusal('action inconnue.');
    if (action === 'open') slotDir(dataDir, payload.id);
    const vue = apercu(payload.apercu);
    const saved = enregistrer(host, id);
    if (!saved.ok && hasActive(dataDir)) {
      // Vraie cause gardée, sans « Carrières : » ni second deux-points (texte du directeur, 04/12).
      const cause = (saved.error || 'erreur inconnue').replace('Écriture de sauvegarde impossible : ', '');
      throw Error('Changement de carrière impossible : ' + cause + (cause.endsWith('.') ? '' : '.'));
    }
    host.bridge.close();
    let stashed = null;
    try {
      stashed = stash(dataDir, vue);
      if (action === 'open') restore(dataDir, payload.id);
    } catch (error) {
      if (stashed && !hasActive(dataDir)) { try { restore(dataDir, stashed); } catch {} }
      host.bridge = host.create(host.options);
      throw error;
    }
    host.bridge = host.create(host.options);
    const result = current();
    if (action === 'new') {
      if (stashed) host.archivedOnExit = stashed;
    } else {
      // Revenir à la carrière qu'on vient de ranger en annulant la création conserve la lecture du Journal.
      if (!stashed && payload.id === host.archivedOnExit && result.ok && result.model?.club) {
        result.model.meta.careerReloadUnchanged = true;
        delete result.model[TEXTS]; // Le texte de la projection précède l'ajout de cet accusé.
      }
      host.archivedOnExit = null;
    }
    return { ...result, reopened: true };
  } catch (error) {
    // Profil refusé (illisible, trop volumineux) : les carrières rangées restent listées.
    const attempt = (read, fallback) => { try { return read(); } catch { return fallback; } };
    return { id, ok: false, model: null, error: error.message, careerSlots: { active: attempt(() => active(dataDir), null), saved: attempt(() => list(dataDir), []) } };
  }
}
module.exports = { CAREER_KEYS, apercu, heureLocale, list, active, stash, restore, remove, summarize, command, archivedCareer };
