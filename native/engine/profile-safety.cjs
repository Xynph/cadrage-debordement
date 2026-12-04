'use strict';
// Durable checkpoints are distinct from the rotating previous-save file.
const fs = require('node:fs');
const path = require('node:path');
const { createHash, randomUUID } = require('node:crypto');
const LIMITS = Object.freeze({ entries: 8, bytes: 256 * 1024 * 1024, profile: 64 * 1024 * 1024, save: 24 * 1024 * 1024 + 512, manifest: 4096, adaptations: 8 });
const ID = /^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/;
const ADAPTATION_ID = /^adaptation-[0-9a-f]{64}$/;
const LEGACY_ADAPTATION = /^donnees-avant-(adaptation-[0-9a-f]{64})\.json$/;
const validId = value => typeof value === 'string' && (ID.test(value) || ADAPTATION_ID.test(value) || value.startsWith('.preparation-') && ID.test(value.slice(13)));
const FILES = ['profil.json', 'carriere.json', 'copie.json'];
const DAMAGED = 'empreinte différente : copie endommagée, profil actuel conservé.';
const digest = bytes => createHash('sha256').update(bytes).digest('hex');
const refusal = message => { throw Error('Copie de sécurité : ' + message); };

function checkProfileSize(file) {
  if (fs.statSync(file).size > LIMITS.profile) {
    throw Error('la carrière est trop volumineuse. La dernière sauvegarde est conservée.');
  }
}

function createStore(dataDir) {
  const root = path.join(dataDir, 'Copies-securite');
  const legacyCache = new Map();
  const legacyFile = id => path.join(dataDir, 'donnees-avant-' + id + '.json');
  function directory(location) {
    const stat = fs.lstatSync(location);
    if (!stat.isDirectory() || stat.isSymbolicLink()) refusal('dossier non ordinaire ; opération refusée.');
    return stat;
  }
  function ensure(create = false) {
    directory(dataDir);
    if (!fs.existsSync(root)) {
      if (!create) return false;
      fs.mkdirSync(root);
    }
    directory(root);
    if (path.dirname(fs.realpathSync(root)) !== fs.realpathSync(dataDir)) refusal('dossier hors du profil.');
    return true;
  }
  function location(id) {
    if (!validId(id)) refusal('identifiant invalide.');
    if (!ensure()) refusal('copie introuvable.');
    const target = path.join(root, id);
    directory(target);
    return target;
  }
  function read(file, max) {
    const initial = fs.lstatSync(file);
    if (!initial.isFile() || initial.isSymbolicLink() || initial.size > max) refusal('fichier non ordinaire ou trop volumineux.');
    const fd = fs.openSync(file, fs.constants.O_RDONLY | (fs.constants.O_NOFOLLOW || 0));
    try {
      const actual = fs.fstatSync(fd);
      if (!actual.isFile() || actual.size > max || actual.dev !== initial.dev || actual.ino !== initial.ino) refusal('fichier remplacé pendant sa lecture.');
      return fs.readFileSync(fd);
    } finally { fs.closeSync(fd); }
  }
  function write(file, content) {
    const fd = fs.openSync(file, 'wx');
    try { fs.writeFileSync(fd, content); fs.fsyncSync(fd); } finally { fs.closeSync(fd); }
  }
  function readLegacy(id) {
    const bytes = read(legacyFile(id), LIMITS.profile);
    if ('adaptation-' + digest(bytes) !== id) refusal(DAMAGED);
    const profile = JSON.parse(bytes);
    if (profile.protocol !== 1 || !Number.isInteger(profile.seed) || !Number.isFinite(profile.clock))
      refusal('profil de copie incompatible.');
    const stateText = profile.store?.['bdt-v1'];
    const state = JSON.parse(stateText);
    const club = state.clubs?.[state.club]?.name;
    if (typeof club !== 'string' || !Number.isInteger(state.season)) refusal('profil de copie incompatible.');
    return { club, season: state.season, round: state.round ?? 0, seed: profile.seed, clock: profile.clock, stateText };
  }
  function legacyEntry(id, stat) {
    const version = [stat.dev, stat.ino, stat.size, stat.ctimeMs, stat.mtimeMs].join(':');
    const cached = legacyCache.get(id);
    if (cached?.version === version) return cached.entry;
    const base = { id, reason: 'adaptation-reprise', bytes: stat.size, legacy: true, createdAt: new Date(stat.birthtimeMs).toISOString() };
    let entry;
    try {
      const { stateText, ...details } = readLegacy(id);
      entry = { ...base, ...details, available: true, error: '' };
    } catch { entry = { ...base, available: false, error: DAMAGED }; }
    legacyCache.set(id, { version, entry });
    return entry;
  }
  function scan() {
    const names = ensure() ? fs.readdirSync(root) : [];
    if (names.length > 32) refusal('trop de dossiers dans les copies de sécurité.');
    const entries = []; let usedBytes = 0;
    for (const id of names) {
      if (!validId(id)) refusal('dossier inattendu ; vérifie les copies avant de continuer.');
      const target = location(id);
      const files = fs.readdirSync(target);
      if (files.some(name => !FILES.includes(name))) refusal('fichier inattendu dans une copie.');
      const sizes = {};
      let bytes = 0;
      for (const name of files) {
        const stat = fs.lstatSync(path.join(target, name));
        if (!stat.isFile() || stat.isSymbolicLink()) refusal('fichier non ordinaire dans une copie.');
        sizes[name] = stat.size;
        bytes += stat.size;
      }
      usedBytes += bytes;
      if(id.startsWith('.preparation-')) { entries.push({id,bytes,available:false,interrupted:true,createdAt:new Date(fs.statSync(target).birthtimeMs).toISOString(),error:'Préparation interrompue : copie non publiée. Tu peux la supprimer explicitement.'}); continue; }
      try {
        const meta = JSON.parse(read(path.join(target, 'copie.json'), LIMITS.manifest));
        if (meta.version !== 1 || meta.id !== id || !Number.isFinite(Date.parse(meta.createdAt)) ||
            !['import', 'nouvelle-carriere', 'restauration', 'adaptation-reprise'].includes(meta.reason) ||
            !Number.isInteger(meta.seed) || !Number.isFinite(meta.clock) ||
            typeof meta.club !== 'string' || meta.club.length > 160 ||
            !Number.isInteger(meta.season) || !Number.isInteger(meta.round) ||
            !/^[a-f0-9]{64}$/.test(meta.profileHash) || !/^[a-f0-9]{64}$/.test(meta.saveHash) ||
            !FILES.every(name => files.includes(name))) refusal('descriptif incomplet ou incompatible.');
        if (ADAPTATION_ID.test(id) && (meta.reason !== 'adaptation-reprise' || id !== 'adaptation-' + meta.profileHash))
          refusal('descriptif incomplet ou incompatible.');
        const damaged = meta.reason === 'adaptation-reprise' && meta.profileBytes !== undefined &&
          (meta.profileBytes !== sizes['profil.json'] || meta.saveBytes !== sizes['carriere.json']);
        entries.push({ ...meta, bytes, available: !damaged, error: damaged ? DAMAGED : '' });
      } catch (error) {
        entries.push({ id, bytes, available: false, error: 'Descriptif illisible ou incompatible.',
          ...(ADAPTATION_ID.test(id) ? { reason: 'adaptation-reprise' } : {}) });
      }
    }
    // Les secours bruts écrits par la première version ont le même identifiant
    // que leur future copie publiée et restent reprenables depuis la même liste.
    for (const name of fs.readdirSync(dataDir)) {
      const id = LEGACY_ADAPTATION.exec(name)?.[1];
      if (!id) continue;
      const stat = fs.lstatSync(legacyFile(id));
      usedBytes += stat.size;
      const published = entries.find(entry => entry.id === id);
      if (published) published.bytes += stat.size;
      else entries.push(legacyEntry(id, stat));
    }
    entries.sort((a, b) => String(b.createdAt || '').localeCompare(String(a.createdAt || '')) || a.id.localeCompare(b.id));
    // Les secours d'adaptation ont leur propre réserve, bornée : le quota ordinaire (8 copies, 256 Mio)
    // reste celui des imports, nouvelles carrières et restaurations.
    const ordinary = entries.filter(entry => entry.reason !== 'adaptation-reprise');
    const quotaBytes = ordinary.reduce((total, entry) => total + entry.bytes, 0);
    return { entries, usedBytes, quotaEntries: ordinary.length, quotaBytes,
      adaptationEntries: entries.length - ordinary.length, adaptationBytes: usedBytes - quotaBytes };
  }
  function project() {
    try {
      const { adaptationEntries, adaptationBytes, ...state } = scan();
      return { ...state, maxEntries: LIMITS.entries, maxBytes: LIMITS.bytes, error: '' };
    } catch (error) { return { entries: [], usedBytes: 0, quotaEntries: 0, quotaBytes: 0, maxEntries: LIMITS.entries, maxBytes: LIMITS.bytes, error: error.message }; }
  }
  function verifyFiles(entry, target) {
    const profile = read(path.join(target, 'profil.json'), LIMITS.profile);
    const save = read(path.join(target, 'carriere.json'), LIMITS.save);
    if (digest(profile) !== entry.profileHash || digest(save) !== entry.saveHash) refusal(DAMAGED);
    const parsed = JSON.parse(profile);
    if (parsed.protocol !== 1 || !Number.isInteger(parsed.seed) || !Number.isFinite(parsed.clock)) refusal('profil de copie incompatible.');
    const document=JSON.parse(save.toString('utf8'));
    if(document.nativeReplay?.seed!==entry.seed||document.nativeReplay?.clock!==entry.clock)refusal('état de reprise incompatible.');
    delete document.nativeReplay;
    return document;
  }
  function load(id) {
    const entry = scan().entries.find(item => item.id === id);
    if (!entry || !entry.available) refusal('copie indisponible ; le profil actuel est conservé.');
    if (entry.legacy) return { ...entry, ...readLegacy(id) };
    return { ...entry, text: JSON.stringify(verifyFiles(entry, location(id))) };
  }
  function checkpoint({ profile, text, reason, club, season, round, replaySeed, replayClock }) {
    if (!Buffer.isBuffer(profile)) refusal('profil original requis.');
    if (profile.length > LIMITS.profile) refusal('la copie dépasserait sa taille maximale ; remplacement annulé.');
    const parsed = JSON.parse(profile);
    if (parsed.protocol !== 1 || !Number.isInteger(parsed.seed) || !Number.isFinite(parsed.clock)) refusal('profil original incompatible.');
    const seed=replaySeed??parsed.seed, clock=replayClock??parsed.clock;
    if(!Number.isInteger(seed)||!Number.isFinite(clock))refusal('horloge ou aléatoire de reprise invalide.');
    const adaptation = reason === 'adaptation-reprise';
    const profileHash = digest(profile);
    const state = scan();
    const adaptationId = 'adaptation-' + profileHash;
    const previous = adaptation && state.entries.find(entry =>
      entry.id === adaptationId || entry.reason === reason && entry.profileHash === profileHash);
    if (previous?.available && !previous.legacy) {
      try { verifyFiles(previous, location(previous.id)); return previous; }
      catch { /* L'original lisible permet de republier cette même copie. */ }
    }
    // Réserve des secours pleine : la carrière est publiée sans nouveau secours ; les copies existantes restent.
    if (adaptation && !previous && state.adaptationEntries >= LIMITS.adaptations) return null;
    if (adaptation && typeof text === 'function') text = text();
    if (Buffer.byteLength(text,'utf8') > LIMITS.save-512) refusal('la copie dépasserait sa taille maximale ; remplacement annulé.');
    const document=JSON.parse(text);if(Object.hasOwn(document,'exportedAt'))document.exportedAt=new Date(clock).toISOString();document.nativeReplay={seed,clock};
    const save=Buffer.from(JSON.stringify(document),'utf8');
    if(save.length>LIMITS.save)refusal('état de reprise trop volumineux.');
    const saveHash = digest(save);
    // A failed replacement can be retried without accumulating the same backup.
    const existing = !adaptation && state.entries.find(entry => entry.available && entry.profileHash === profileHash && entry.saveHash === saveHash && entry.reason === reason);
    if (existing) { load(existing.id); return existing; }
    const token = randomUUID();
    const id = previous ? previous.id : adaptation ? adaptationId : token;
    const meta = { version: 1, id, createdAt: new Date().toISOString(), reason, club, season, round,
      seed, clock, profileHash, saveHash };
    if (adaptation) Object.assign(meta, { profileBytes: profile.length, saveBytes: save.length });
    const manifest = Buffer.from(JSON.stringify(meta), 'utf8');
    const bytes = profile.length + save.length + manifest.length;
    if (manifest.length > LIMITS.manifest) refusal('descriptif trop volumineux.');
    // L'adaptation d'un original lisible va dans sa réserve, hors du quota ordinaire ;
    // les remplacements ordinaires restent soumis au quota, comme avant les secours.
    if (adaptation && !previous && state.adaptationBytes + bytes > LIMITS.bytes) return null;
    if (!adaptation && (state.quotaEntries >= LIMITS.entries || state.quotaBytes + bytes > LIMITS.bytes))
      refusal('limite atteinte (8 copies ou 256 Mio). Supprime explicitement une copie dans « Copies de sécurité », puis réessaie.');
    ensure(true);
    const temporary = path.join(root, '.preparation-' + token), target = path.join(root, id);
    const displaced = previous && !previous.legacy ? path.join(root, '.preparation-' + randomUUID()) : null;
    let replaced = false;
    fs.mkdirSync(temporary);
    try {
      for (const [name, content] of [['profil.json', profile], ['carriere.json', save], ['copie.json', manifest]])
        write(path.join(temporary, name), content);
      if (adaptation) {
        verifyFiles(meta, temporary);
        if (!read(path.join(temporary, 'copie.json'), LIMITS.manifest).equals(manifest)) refusal(DAMAGED);
      }
      if (displaced) { fs.renameSync(target, displaced); replaced = true; }
      fs.renameSync(temporary, target);
    } catch (error) {
      if (replaced) { try { fs.renameSync(displaced, target); } catch {} }
      try { fs.rmSync(temporary, { recursive: true, force: true }); } catch {}
      refusal('écriture impossible ; remplacement annulé. ' + error.message);
    }
    if (replaced) { try { fs.rmSync(displaced, { recursive: true, force: true }); } catch {} }
    if (previous?.legacy) { try { removeLegacy(id); } catch {} }
    return { ...meta, bytes, available: true, error: '' };
  }
  function removeLegacy(id) {
    const file = legacyFile(id);
    const stat = fs.lstatSync(file);
    if (!stat.isFile() || stat.isSymbolicLink()) refusal('fichier non ordinaire ; suppression refusée.');
    fs.unlinkSync(file);
    legacyCache.delete(id);
  }
  function remove(id, confirmed) {
    if (confirmed !== true) refusal('confirmation explicite requise pour supprimer une copie.');
    const old = typeof id === 'string' && ADAPTATION_ID.test(id) && fs.existsSync(legacyFile(id));
    if (old && (!ensure() || !fs.existsSync(path.join(root, id)))) {
      removeLegacy(id);
      return { command: 'remove_checkpoint', id };
    }
    const target = location(id);
    const names = fs.readdirSync(target);
    if (names.some(name => !FILES.includes(name))) refusal('contenu inattendu ; suppression automatique refusée.');
    for (const name of names) {
      const stat = fs.lstatSync(path.join(target, name));
      if (!stat.isFile() || stat.isSymbolicLink()) refusal('fichier non ordinaire ; suppression refusée.');
    }
    // Retire only an explicitly selected copy identifier, never a client-supplied path.
    if (old) removeLegacy(id);
    fs.rmSync(target, { recursive: true });
    return { command: 'remove_checkpoint', id };
  }
  // Mode unique Monde : retire les copies dont la carrière vient d'un ancien mode (tests seulement).
  // Seules les copies publiées et lisibles sont examinées ; une copie illisible reste en place.
  function purge(obsolete) {
    const removed = [];
    for (const entry of scan().entries) {
      if (!entry.available) continue;
      let state;
      try {
        state = entry.legacy ? JSON.parse(readLegacy(entry.id).stateText)
          : JSON.parse(read(path.join(location(entry.id), 'carriere.json'), LIMITS.save).toString('utf8')).state;
      } catch { continue; }
      if (obsolete(state)) { remove(entry.id, true); removed.push(entry.id); }
    }
    return removed;
  }
  return { project, load, checkpoint, remove, purge, readProfile: file => read(file, LIMITS.profile) };
}
module.exports = { createStore, LIMITS, checkProfileSize };
