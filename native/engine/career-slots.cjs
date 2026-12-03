'use strict';
// Plusieurs carrières enregistrées (19/11/2026).
// La carrière ouverte reste dans `donnees.json` (inchangé pour tout le reste du moteur, des outils et des tests) :
// une ancienne sauvegarde unique devient donc d'elle-même la première carrière, sans aucune conversion.
// Les autres carrières sont rangées, moteur fermé, dans `Carrieres/<uuid>/` :
//   carriere.json   {version:1, id, seed, clock, store:{clés de carrière}}  (aléatoire et horloge de cette carrière)
//   resume.json     {version:1, id, club, season, round, savedAt}           (liste sans relire la carrière)
//   donnees-precedentes.json, journal-*.jsonl                              (secours de cette carrière, s'il y en a)
// La reprise avant le match suit la carrière : le moteur enregistre d'abord (pendant un match, l'état d'avant le coup
// d'envoi), puis la carrière part avec ses propres clés (dont `bdt-matchday-pending`).
// Exemple : `stash(dir)` range la carrière ouverte, `restore(dir, id)` la rouvre, `list(dir)` les décrit.
const fs = require('node:fs');
const path = require('node:path');
const { createHash, randomUUID } = require('node:crypto');
const { checkProfileSize } = require('./profile-safety.cjs');
const { FILE: ACTION_JOURNAL } = require('./action-journal.cjs');

const CAREER_ID = 'bdt-career-id';
const CAREER_KEYS = ['bdt-v1', 'bdt-backup-v1', 'bdt-before-import', 'bdt-recovery-invalid', 'bdt-backup-development', 'bdt-backup-economy', 'bdt-matchday-pending', 'bdt-exported-at', CAREER_ID];
const ID = /^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/;
const PROFILE = 'donnees.json';
const SIDE_FILE = name => name === 'donnees-precedentes.json' || /^journal-[^/\\]*\.jsonl$/.test(name);
const PROFILE_FILE = name => name === PROFILE || SIDE_FILE(name);
const refusal = message => { throw Error('Carrières : ' + message); };

const root = dataDir => path.join(dataDir, 'Carrieres');
const transactionDir = dataDir => path.join(dataDir, '.changement-carriere');
function ordinary(file, directory = false) {
  const stat = fs.lstatSync(file);
  if (stat.isSymbolicLink() || !(directory ? stat.isDirectory() : stat.isFile())) refusal('fichier ou dossier de carrière non ordinaire.');
  return stat;
}
function copyDurable(from, to) {
  ordinary(from);
  fs.copyFileSync(from, to, fs.constants.COPYFILE_EXCL);
  const fd = fs.openSync(to, 'r+');
  try { fs.fsyncSync(fd); } finally { fs.closeSync(fd); }
}
function writeAtomic(target, text) {
  const temp = target + '.tmp-' + randomUUID();
  try {
    const fd = fs.openSync(temp, 'wx');
    try { fs.writeFileSync(fd, text); fs.fsyncSync(fd); } finally { fs.closeSync(fd); }
    if (path.basename(target) === PROFILE) checkProfileSize(temp);
    fs.renameSync(temp, target);
  } catch (error) {
    try { fs.unlinkSync(temp); } catch {}
    throw error;
  }
}
function readProfile(dataDir) {
  const file = path.join(dataDir, PROFILE);
  if (!fs.existsSync(file)) return null;
  ordinary(file);
  checkProfileSize(file);
  const saved = JSON.parse(fs.readFileSync(file, 'utf8'));
  if (saved?.protocol !== 1 || !Number.isInteger(saved.seed) || !Number.isFinite(saved.clock) || !validStore(saved.store)) refusal('profil illisible ; rien n’a été déplacé.');
  return saved;
}
const validStore = store => store && typeof store === 'object' && !Array.isArray(store);
// Résumé lisible d'une carrière (club, saison, journée) depuis son texte enregistré.
function summarize(text) {
  try {
    let state = JSON.parse(text);
    if (state && state.state && typeof state.state === 'object') state = state.state;
    const club = state?.clubs?.[state.club]?.name;
    return { club: typeof club === 'string' ? club.slice(0, 160) : 'Carrière', season: Number.isInteger(state?.season) ? state.season : null, round: Number.isInteger(state?.round) ? state.round : null };
  } catch { return { club: 'Carrière', season: null, round: null }; }
}
function readSlot(source, id) {
  const file = path.join(source, 'carriere.json');
  ordinary(file);
  const saved = JSON.parse(fs.readFileSync(file, 'utf8'));
  if (saved?.version !== 1 || saved.id !== id || !Number.isInteger(saved.seed) || !Number.isFinite(saved.clock) || !validStore(saved.store) || typeof saved.store['bdt-v1'] !== 'string') {
    refusal('carrière rangée illisible ; elle est conservée.');
  }
  return saved;
}
function slotDir(dataDir, id) {
  if (typeof id !== 'string' || !ID.test(id)) refusal('identifiant invalide.');
  ordinary(root(dataDir), true);
  const target = path.join(root(dataDir), id);
  const stat = fs.existsSync(target) ? fs.lstatSync(target) : null;
  if (!stat || !stat.isDirectory() || stat.isSymbolicLink()) refusal('carrière introuvable.');
  return target;
}
function hasActive(dataDir) {
  const saved = readProfile(dataDir);
  return !!saved && typeof saved.store['bdt-v1'] === 'string';
}
// Carrière ouverte décrite comme une carrière rangée (null s'il n'y en a pas).
function active(dataDir) {
  const saved = readProfile(dataDir);
  if (!saved || typeof saved.store['bdt-v1'] !== 'string') return null;
  return { ...summarize(saved.store['bdt-v1']), savedAt: fs.statSync(path.join(dataDir, 'donnees.json')).mtime.toISOString() };
}
function list(dataDir) {
  if (!fs.existsSync(root(dataDir))) return [];
  ordinary(root(dataDir), true);
  const entries = [];
  for (const id of fs.readdirSync(root(dataDir))) {
    if (!ID.test(id)) continue;
    try {
      const source = slotDir(dataDir, id);
      const resume = path.join(source, 'resume.json');
      try {
        ordinary(resume);
        const meta = JSON.parse(fs.readFileSync(resume, 'utf8'));
        if (meta?.version !== 1 || meta.id !== id || typeof meta.club !== 'string' || !Number.isFinite(Date.parse(meta.savedAt)) ||
            ![meta.season, meta.round].every(value => value === null || Number.isInteger(value))) throw Error('Résumé illisible.');
        entries.push({ id, club: meta.club, season: meta.season, round: meta.round, savedAt: meta.savedAt });
      } catch {
        const saved = readSlot(source, id);
        const summary = summarize(saved.store['bdt-v1']);
        if (summary.season === null || summary.round === null) refusal('carrière rangée illisible.');
        entries.push({ id, ...summary, savedAt: fs.statSync(path.join(source, 'carriere.json')).mtime.toISOString() });
      }
    } catch { entries.push({ id, club: 'Carrière illisible', season: null, round: null, savedAt: '', unavailable: true }); }
  }
  return entries.sort((a, b) => b.savedAt.localeCompare(a.savedAt) || a.id.localeCompare(b.id));
}
const careerStore = store => Object.fromEntries(CAREER_KEYS.filter(key => Object.hasOwn(store, key)).map(key => [key, store[key]]));

function usefulSideFile(prior, name) {
  if (!SIDE_FILE(name)) return false;
  if (name !== ACTION_JOURNAL) return true;
  const journal = path.join(prior, name);
  const { size } = fs.statSync(journal);
  if (size === 0) return false;
  // Le journal actif fraîchement créé ne contient que son en-tête.
  const emptySize = Buffer.byteLength(JSON.stringify({ journal: 1, base: '0'.repeat(64) }) + '\n');
  return size !== emptySize || !/^\{"journal":1,"base":"[0-9a-f]{64}"\}\n$/u.test(fs.readFileSync(journal, 'utf8'));
}

// Tant que le dossier de transaction existe, le démarrage doit pouvoir revenir à A.
// Son renommage est le seul point de validation de la bascule. Le nettoyage vient ensuite.
function retire(dataDir, keep = false) {
  const target = path.join(dataDir, `.carriere-nettoyage-${randomUUID()}`);
  fs.renameSync(transactionDir(dataDir), target);
  try { fs.rmSync(keep ? path.join(target, 'ouverte') : target, { recursive: true, force: true }); } catch {}
}
function recoverChange(dataDir) {
  const transaction = transactionDir(dataDir);
  if (!fs.existsSync(transaction)) return;
  ordinary(transaction, true);
  const manifest = path.join(transaction, 'operation.json');
  if (fs.existsSync(manifest)) {
    ordinary(manifest);
    const { opening, stashed, originals, incoming } = JSON.parse(fs.readFileSync(manifest, 'utf8'));
    if (![opening, stashed].every(id => id === null || typeof id === 'string' && ID.test(id)) || opening && opening === stashed ||
        ![originals, incoming].every(names => Array.isArray(names) && names.every(name => typeof name === 'string' && PROFILE_FILE(name)))) refusal('bascule interrompue ; descriptif illisible.');
    const prior = path.join(transaction, 'avant');
    ordinary(prior, true);
    if (opening || stashed) ordinary(root(dataDir), true);
    for (const name of originals) ordinary(path.join(prior, name));
    for (const name of incoming) if (!originals.includes(name) && fs.existsSync(path.join(dataDir, name))) fs.unlinkSync(path.join(dataDir, name));
    for (const name of originals) {
      const saved = path.join(prior, name);
      const destination = path.join(dataDir, name);
      if (fs.existsSync(destination) && ordinary(destination) && fs.readFileSync(destination).equals(fs.readFileSync(saved))) continue;
      const replacement = path.join(transaction, 'reprise-' + randomUUID());
      copyDurable(saved, replacement);
      fs.renameSync(replacement, destination);
    }
    const opened = path.join(transaction, 'ouverte');
    if (opening && fs.existsSync(opened)) fs.renameSync(opened, path.join(root(dataDir), opening));
    if (stashed && fs.existsSync(path.join(root(dataDir), stashed))) fs.renameSync(path.join(root(dataDir), stashed), path.join(transaction, 'rangee'));
  }
  retire(dataDir);
}

function change(dataDir, opening, slot, prepare) {
  const saved = readProfile(dataDir);
  const stashed = typeof saved?.store['bdt-v1'] === 'string' ? randomUUID() : null;
  if (!stashed && !opening) return { stashed };
  fs.mkdirSync(root(dataDir), { recursive: true });
  ordinary(root(dataDir), true);
  const transaction = transactionDir(dataDir);
  fs.mkdirSync(transaction);
  try {
    const stage = path.join(transaction, 'apres');
    fs.mkdirSync(stage);
    const store = { ...saved?.store };
    for (const key of CAREER_KEYS) delete store[key];
    if (slot) {
      Object.assign(store, careerStore(slot.store));
      if (prepare && !ID.test(store[CAREER_ID] ?? '')) store[CAREER_ID] = opening;
    }
    const seed = slot ? slot.seed : saved.seed;
    const clock = slot ? slot.clock : saved.clock;
    writeAtomic(path.join(stage, PROFILE), JSON.stringify({ ...saved, protocol: 1, seed, clock, store }));
    if (opening) {
      const source = slotDir(dataDir, opening);
      for (const name of fs.readdirSync(source).filter(SIDE_FILE)) copyDurable(path.join(source, name), path.join(stage, name));
    }
    // Le même chargeur et la même validation qu'au démarrage, sur des fichiers de travail.
    const candidate = prepare?.(stage);
    const prior = path.join(transaction, 'avant');
    fs.mkdirSync(prior);
    const originals = fs.readdirSync(dataDir).filter(PROFILE_FILE);
    for (const name of originals) copyDurable(path.join(dataDir, name), path.join(prior, name));
    const keep = !stashed && originals.some(name => usefulSideFile(prior, name));
    if (stashed) {
      const archive = path.join(transaction, 'rangee');
      const career = careerStore(saved.store);
      const profileSha = createHash('sha256').update(fs.readFileSync(path.join(prior, PROFILE))).digest('hex');
      fs.mkdirSync(archive);
      writeAtomic(path.join(archive, 'carriere.json'), JSON.stringify({ version: 1, id: stashed, seed: saved.seed, clock: saved.clock, profileSha, store: career }));
      writeAtomic(path.join(archive, 'resume.json'), JSON.stringify({ version: 1, id: stashed, ...summarize(career['bdt-v1']), savedAt: fs.statSync(path.join(dataDir, PROFILE)).mtime.toISOString() }));
      for (const name of originals.filter(SIDE_FILE)) copyDurable(path.join(prior, name), path.join(archive, name));
    }
    const incoming = fs.readdirSync(stage).filter(PROFILE_FILE);
    writeAtomic(path.join(transaction, 'operation.json'), JSON.stringify({ opening, stashed, originals, incoming }));
    for (const name of originals.filter(SIDE_FILE)) if (!incoming.includes(name)) fs.unlinkSync(path.join(dataDir, name));
    for (const name of [...incoming.filter(SIDE_FILE), PROFILE]) fs.renameSync(path.join(stage, name), path.join(dataDir, name));
    if (stashed) fs.renameSync(path.join(transaction, 'rangee'), path.join(root(dataDir), stashed));
    if (opening) fs.renameSync(slotDir(dataDir, opening), path.join(transaction, 'ouverte'));
    const careerSlots = { active: active(dataDir), saved: list(dataDir) };
    retire(dataDir, keep);
    return { stashed, candidate, careerSlots };
  } catch (error) {
    try { recoverChange(dataDir); }
    catch (restore) { error.recoveryFailed = true; error.message += ' Reprise du profil nécessaire : ' + restore.message; }
    throw error;
  }
}

function stash(dataDir) { return change(dataDir, null, null).stashed; }
function restore(dataDir, id) {
  if (hasActive(dataDir)) refusal('une carrière est déjà ouverte.');
  change(dataDir, id, readSlot(slotDir(dataDir, id), id));
  return id;
}
function remove(dataDir, id, confirmed) {
  if (confirmed !== true) refusal('confirmation requise pour supprimer une carrière.');
  const target = slotDir(dataDir, id);
  fs.rmSync(target, { recursive: true });
  return id;
}
// Commande `career_slots` du moteur (worker.cjs, mode stdio) : {action:'list'|'new'|'open'|'delete', id?, confirmed?}.
// `new` et `open` gardent le verrou et la session courante jusqu'à la validation complète de la remplaçante.
function command(request, host) {
  const id = request.id ?? null, payload = request.payload || {}, action = payload.action;
  const { dataDir, session } = host;
  const describe = () => ({ active: active(dataDir), saved: list(dataDir) });
  // Modèle joint à chaque réponse : l'interface attend un modèle pour terminer la commande.
  const snapshot = bridge => bridge.handle({ id, command: 'snapshot', payload: {} });
  const current = () => ({ ...snapshot(session), careerSlots: describe() });
  try {
    if (action === 'list') return current();
    if (action === 'delete') { remove(dataDir, payload.id, payload.confirmed); return current(); }
    if (action !== 'new' && action !== 'open') refusal('action inconnue.');
    if (session.handle.recoveryRequired()) refusal('le profil doit d’abord être récupéré.');
    const opening = action === 'open' ? payload.id : null;
    const slot = action === 'open' ? readSlot(slotDir(dataDir, opening), opening) : null;
    if (session.handle.hasCareer()) {
      const saved = session.handle({ id, command: 'save', payload: {} });
      if (!saved.ok || !hasActive(dataDir)) refusal('enregistrement impossible avant de changer de carrière : ' + (saved.error || 'erreur inconnue') + '.');
    }
    if (!slot && !session.handle.hasCareer()) return { ...current(), reopened: true };
    const result = change(dataDir, opening, slot, stage => {
      const bridge = host.prepare(stage, slot?.profileSha);
      if (bridge.handle.recoveryRequired() || bridge.handle.hasCareer() !== !!opening) refusal('carrière rangée illisible ; elle est conservée.');
      const response = snapshot(bridge);
      if (!response.ok || !response.model) refusal(response.error || 'reprise impossible.');
      return { bridge, response };
    });
    host.activate(result.candidate.bridge);
    return { ...result.candidate.response, careerSlots: result.careerSlots, reopened: true };
  } catch (error) {
    const refused = { id, ok: false, model: null, error: error.message };
    if (error.recoveryFailed) {
      host.block();
      return { ...refused, restartRequired: true };
    }
    try { return { ...refused, careerSlots: describe() }; }
    catch { return { ...refused, careerSlots: { active: null, saved: [] } }; }
  }
}
module.exports = { CAREER_ID, CAREER_KEYS, list, active, stash, restore, remove, summarize, command, recoverChange };
