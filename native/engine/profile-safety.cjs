'use strict';
// Durable checkpoints are distinct from the rotating previous-save file.
const fs = require('node:fs');
const path = require('node:path');
const { createHash, randomUUID } = require('node:crypto');
const { compressChampBeforeImport } = require('./save-compression.cjs');
const LIMITS = Object.freeze({ entries: 8, bytes: 256 * 1024 * 1024, profile: 64 * 1024 * 1024, save: 24 * 1024 * 1024 + 512, manifest: 4096 });
const ID = /^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/;
const validId = value => typeof value === 'string' && (ID.test(value) || value.startsWith('.preparation-') && ID.test(value.slice(13)));
const FILES = ['profil.json', 'carriere.json', 'copie.json'];
const digest = bytes => createHash('sha256').update(bytes).digest('hex');
const refusal = message => { throw Error('Copie de sécurité : ' + message); };

function checkProfileSize(file, errorPrefix = '') {
  if (fs.statSync(file).size > LIMITS.profile) {
    throw Error(errorPrefix + 'la carrière est trop volumineuse. La dernière sauvegarde est conservée.');
  }
}

// Repère la valeur de store["bdt-before-import"] dans les octets JSON en ignorant
// les chaînes et les objets imbriqués. Le JSON compact sera ensuite validé en entier.
function legacyBackupOffset(bytes, afterBackup = false) {
  let depth = afterBackup ? 2 : 0, inStore = afterBackup;
  const skipSpace = at => {
    while (at < bytes.length && [9, 10, 13, 32].includes(bytes[at])) at++;
    return at;
  };
  for (let i = 0; i < bytes.length;) {
    const start = i, byte = bytes[i++];
    if (byte === 123 || byte === 91) depth++;
    if (byte === 125 || byte === 93) depth--;
    if (byte !== 34) continue;
    while (i < bytes.length) {
      const current = bytes[i++];
      if (current === 34) break;
      if (current === 92) i++;
    }
    if (depth !== 1 && !(depth === 2 && inStore)) continue;
    const colon = skipSpace(i);
    if (bytes[colon] !== 58) continue;
    // Même entièrement écrit en échappements Unicode, aucun des deux noms n'est plus long.
    const key = i - start <= 2 + 6 * 'bdt-before-import'.length
      ? JSON.parse(bytes.toString('utf8', start, i)) : '';
    const value = skipSpace(colon + 1);
    if (depth === 1) {
      if (afterBackup && key === 'store') return value;
      inStore = key === 'store' && bytes[value] === 123;
    } else if (key === 'bdt-before-import') {
      return value;
    }
  }
  return -1;
}

// Noms des champs du profil (profondeur 1) et du niveau en dessous (profondeur 2), doublons compris.
function jsonKeys(bytes) {
  const keys = { top: [], store: [] };
  let depth = 0;
  for (let i = 0; i < bytes.length;) {
    const start = i, byte = bytes[i++];
    if (byte === 123 || byte === 91) depth++;
    if (byte === 125 || byte === 93) depth--;
    if (byte !== 34) continue;
    while (i < bytes.length) {
      const current = bytes[i++];
      if (current === 34) break;
      if (current === 92) i++;
    }
    if (depth !== 1 && depth !== 2) continue;
    let colon = i;
    while (colon < bytes.length && [9, 10, 13, 32].includes(bytes[colon])) colon++;
    if (bytes[colon] !== 58) continue;
    (depth === 1 ? keys.top : keys.store).push(JSON.parse(bytes.toString('utf8', start, i)));
  }
  return keys;
}

// Dans les profils natifs, chaque valeur du store est déjà une chaîne JSON échappée.
// Isoler la copie brute permet d'appliquer le plafond habituel au profil avant tout JSON.parse
// du profil entier. La consultation laisse le fichier et l'empreinte du journal intacts.
function readLegacyProfile(fd, size, hash) {
  const tooLarge = () => refusal('fichier non ordinaire ou trop volumineux.');
  function readAt(start, length) {
    const bytes = Buffer.allocUnsafe(length);
    for (let n = 0; n < length;) {
      const count = fs.readSync(fd, bytes, n, length - n, start + n);
      if (!count) tooLarge();
      n += count;
    }
    return bytes;
  }
  // Le littéral à isoler et le reste du profil doivent chacun tenir dans un tampon borné.
  if (size > 2 * LIMITS.profile) tooLarge();
  const prefix = readAt(0, LIMITS.profile);
  const start = legacyBackupOffset(prefix);
  if (start < 0 || prefix[start] !== 34) tooLarge();
  const literal = readAt(start, Math.min(size - start, LIMITS.profile));
  let end = 1;
  for (; end < literal.length; end++) {
    if (literal[end] === 34) break; // guillemet fermant
    if (literal[end] === 92) end++; // caractère échappé
  }
  if (end >= literal.length) tooLarge();
  const quoted = literal.subarray(0, end + 1);
  const suffixLength = size - start - quoted.length;
  if (start + suffixLength >= LIMITS.profile) tooLarge();
  const utf8 = new TextDecoder('utf-8', { fatal: true });
  const raw = JSON.parse(utf8.decode(quoted));
  const packed = compressChampBeforeImport(raw);
  if (packed === raw) tooLarge();
  const replacement = Buffer.from(JSON.stringify(packed));
  if (start + replacement.length + suffixLength > LIMITS.profile) tooLarge();
  const before = prefix.subarray(0, start);
  const after = readAt(start + quoted.length, suffixLength);
  // Un deuxième store ou une deuxième copie pourrait masquer le champ compacté.
  if (legacyBackupOffset(after, true) >= 0) tooLarge();
  const compact = Buffer.concat([before, replacement, after]);
  // Compacté sous le plafond : un JSON coupé ou invalide rend la sauvegarde illisible, la taille n'y est pour rien.
  let saved;
  try { saved = JSON.parse(utf8.decode(compact)); } catch (error) { throw Object.assign(error, { unreadable: true }); }
  if (saved.store?.['bdt-before-import'] !== packed || fs.fstatSync(fd).size !== size) tooLarge();
  // Les sauvegardes suivantes ne réécrivent que protocol, seed, clock et store (chaînes) : tout autre champ, ou une
  // clé en double, serait perdu. Le profil est alors refusé comme avant, sans rien modifier.
  const keys = jsonKeys(compact);
  if (keys.top.length !== 4 || ['protocol', 'seed', 'clock', 'store'].some(key => !keys.top.includes(key))
    || new Set(keys.store).size !== keys.store.length || keys.store.length !== Object.keys(saved.store).length
    || saved.protocol !== 1 || typeof saved.seed !== 'number' || typeof saved.clock !== 'number'
    || Object.values(saved.store).some(value => typeof value !== 'string')) tooLarge();
  if (hash) hash.update(before).update(quoted).update(after);
  return compact;
}

function createStore(dataDir) {
  const root = path.join(dataDir, 'Copies-securite');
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
  // legacyProfile : profil natif dont seule la copie d'avant import peut dépasser le plafond (lecture compactée).
  function read(file, max, legacyProfile = false, hash = null) {
    const initial = fs.lstatSync(file);
    if (!initial.isFile() || initial.isSymbolicLink() || (!legacyProfile && initial.size > max)) refusal('fichier non ordinaire ou trop volumineux.');
    const fd = fs.openSync(file, fs.constants.O_RDONLY | (fs.constants.O_NOFOLLOW || 0));
    try {
      const actual = fs.fstatSync(fd);
      if (!actual.isFile() || actual.size !== initial.size || actual.dev !== initial.dev || actual.ino !== initial.ino) refusal('fichier remplacé pendant sa lecture.');
      // overCap marque (tooLarge) un refus dû au seul plafond (le menu des carrières dit « Sauvegarde trop volumineuse »).
      const overCap = error => Object.assign(error instanceof Error ? error : Error(String(error)), { tooLarge: true });
      if (actual.size > max) { try { return readLegacyProfile(fd, actual.size, hash); } catch (error) { throw error?.unreadable ? error : overCap(error); } }
      const bytes = fs.readFileSync(fd);
      if (bytes.length > max) { try { refusal('fichier non ordinaire ou trop volumineux.'); } catch (error) { throw overCap(error); } }
      if (hash) hash.update(bytes);
      return bytes;
    } finally { fs.closeSync(fd); }
  }
  function scan() {
    if (!ensure()) return { entries: [], usedBytes: 0 };
    const names = fs.readdirSync(root);
    if (names.length > 32) refusal('trop de dossiers dans les copies de sécurité.');
    const entries = []; let usedBytes = 0;
    for (const id of names) {
      if (!validId(id)) refusal('dossier inattendu ; vérifie les copies avant de continuer.');
      const target = location(id);
      const files = fs.readdirSync(target);
      if (files.some(name => !FILES.includes(name))) refusal('fichier inattendu dans une copie.');
      let bytes = 0;
      for (const name of files) {
        const stat = fs.lstatSync(path.join(target, name));
        if (!stat.isFile() || stat.isSymbolicLink()) refusal('fichier non ordinaire dans une copie.');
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
        entries.push({ ...meta, bytes, available: true, error: '' });
      } catch (error) { entries.push({ id, bytes, available: false, error: 'Descriptif illisible ou incompatible.' }); }
    }
    entries.sort((a, b) => String(b.createdAt || '').localeCompare(String(a.createdAt || '')) || a.id.localeCompare(b.id));
    return { entries, usedBytes };
  }
  function project() {
    try { return { ...scan(), maxEntries: LIMITS.entries, maxBytes: LIMITS.bytes, error: '' }; }
    catch (error) { return { entries: [], usedBytes: 0, maxEntries: LIMITS.entries, maxBytes: LIMITS.bytes, error: error.message }; }
  }
  function load(id) {
    const entry = scan().entries.find(item => item.id === id);
    if (!entry || !entry.available) refusal('copie indisponible ; le profil actuel est conservé.');
    const target = location(id);
    const profile = read(path.join(target, 'profil.json'), LIMITS.profile);
    const save = read(path.join(target, 'carriere.json'), LIMITS.save);
    if (digest(profile) !== entry.profileHash || digest(save) !== entry.saveHash) refusal('empreinte différente : copie endommagée, profil actuel conservé.');
    const parsed = JSON.parse(profile);
    if (parsed.protocol !== 1 || !Number.isInteger(parsed.seed) || !Number.isFinite(parsed.clock)) refusal('profil de copie incompatible.');
    const document=JSON.parse(save.toString('utf8'));
    if(document.nativeReplay?.seed!==entry.seed||document.nativeReplay?.clock!==entry.clock)refusal('état de reprise incompatible.');
    delete document.nativeReplay;
    return { ...entry, text: JSON.stringify(document) };
  }
  function checkpoint({ profile, text, reason, club, season, round, replaySeed, replayClock }) {
    if (!Buffer.isBuffer(profile)) refusal('profil original requis.');
    if (profile.length > LIMITS.profile || Buffer.byteLength(text,'utf8') > LIMITS.save-512) refusal('la copie dépasserait sa taille maximale ; remplacement annulé.');
    const parsed = JSON.parse(profile);
    if (parsed.protocol !== 1 || !Number.isInteger(parsed.seed) || !Number.isFinite(parsed.clock)) refusal('profil original incompatible.');
    const seed=replaySeed??parsed.seed, clock=replayClock??parsed.clock;
    if(!Number.isInteger(seed)||!Number.isFinite(clock))refusal('horloge ou aléatoire de reprise invalide.');
    const document=JSON.parse(text);if(Object.hasOwn(document,'exportedAt'))document.exportedAt=new Date(clock).toISOString();document.nativeReplay={seed,clock};
    const save=Buffer.from(JSON.stringify(document),'utf8');
    if(save.length>LIMITS.save)refusal('état de reprise trop volumineux.');
    const profileHash = digest(profile), saveHash = digest(save);
    const state = scan();
    // A failed replacement can be retried without accumulating the same backup.
    const existing = state.entries.find(entry => entry.available && entry.profileHash === profileHash && entry.saveHash === saveHash && entry.reason === reason);
    if (existing) { load(existing.id); return existing; }
    const id = randomUUID();
    const meta = { version: 1, id, createdAt: new Date().toISOString(), reason, club, season, round,
      seed, clock, profileHash, saveHash };
    const manifest = Buffer.from(JSON.stringify(meta), 'utf8');
    const bytes = profile.length + save.length + manifest.length;
    if (state.entries.length >= LIMITS.entries || state.usedBytes + bytes > LIMITS.bytes)
      refusal('limite atteinte (8 copies ou 256 Mio). Supprime explicitement une copie dans « Copies de sécurité », puis réessaie.');
    if (manifest.length > LIMITS.manifest) refusal('descriptif trop volumineux.');
    ensure(true);
    const temporary = path.join(root, '.preparation-' + id), target = path.join(root, id);
    fs.mkdirSync(temporary);
    try {
      for (const [name, content] of [['profil.json', profile], ['carriere.json', save], ['copie.json', manifest]]) {
        const fd = fs.openSync(path.join(temporary, name), 'wx');
        try { fs.writeFileSync(fd, content); fs.fsyncSync(fd); } finally { fs.closeSync(fd); }
      }
      fs.renameSync(temporary, target);
    } catch (error) {
      try { fs.rmSync(temporary, { recursive: true, force: true }); } catch {}
      refusal('écriture impossible ; remplacement annulé. ' + error.message);
    }
    return { ...meta, bytes, available: true, error: '' };
  }
  function remove(id, confirmed) {
    if (confirmed !== true) refusal('confirmation explicite requise pour supprimer une copie.');
    const target = location(id);
    const names = fs.readdirSync(target);
    if (names.some(name => !FILES.includes(name))) refusal('contenu inattendu ; suppression automatique refusée.');
    for (const name of names) {
      const stat = fs.lstatSync(path.join(target, name));
      if (!stat.isFile() || stat.isSymbolicLink()) refusal('fichier non ordinaire ; suppression refusée.');
    }
    // Retire only the explicitly selected UUID, never a client-supplied path.
    fs.rmSync(target, { recursive: true });
    return { command: 'remove_checkpoint', id };
  }
  // Mode unique Monde : retire les copies dont la carrière vient d'un ancien mode (tests seulement).
  // Seules les copies publiées et lisibles sont examinées ; une copie illisible reste en place.
  // Le profil de la copie doit lui aussi ne porter que des carrières d'anciens modes (obsoleteStore).
  function purge(obsolete, obsoleteStore) {
    const removed = [];
    for (const entry of scan().entries) {
      if (!entry.available) continue;
      try {
        const target = location(entry.id);
        const save = read(path.join(target, 'carriere.json'), LIMITS.save);
        if (!obsolete(JSON.parse(save).state) || digest(save) !== entry.saveHash) continue;
        const profile = read(path.join(target, 'profil.json'), LIMITS.profile);
        if (digest(profile) !== entry.profileHash || !obsoleteStore(JSON.parse(profile).store)) continue;
      } catch { continue; }
      remove(entry.id, true);
      removed.push(entry.id);
    }
    return removed;
  }
  return { project, load, checkpoint, remove, purge, readProfile: (file, hash) => read(file, LIMITS.profile, true, hash) };
}
module.exports = { createStore, LIMITS, checkProfileSize };
