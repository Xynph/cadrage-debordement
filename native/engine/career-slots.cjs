'use strict';
// Plusieurs carrières enregistrées (19/11/2026).
// La carrière ouverte reste dans `donnees.json` (inchangé pour tout le reste du moteur, des outils et des tests) :
// une ancienne sauvegarde unique devient donc d'elle-même la première carrière, sans aucune conversion.
// Les autres carrières sont rangées, moteur fermé, dans `Carrieres/<uuid>/` :
//   carriere.json   {version:1, id, seed, clock, store:{clés de carrière}}  (aléatoire et horloge de cette carrière)
//   resume.json     {version:1, id, club, season, round, savedAt, apercu?}  (liste sans relire la carrière)
//                   apercu (07/12/2026, écran « Reprendre ») : {club:{name,abbr,slug,color,color2}, league, rank, teams,
//                   last:[pour,contre], trust, jour (date du jeu, AAAA-MM-JJ)}, joint par l'interface au rangement ; absent des carrières rangées avant.
//   donnees-precedentes.json, journal-*.jsonl                              (secours de cette carrière, s'il y en a)
// La reprise avant le match suit la carrière : le moteur enregistre d'abord (pendant un match, l'état d'avant le coup
// d'envoi), puis la carrière part avec ses propres clés (dont `bdt-matchday-pending`).
// « Sauvegarder sous » (24/12/2026) : une sauvegarde nommée est une carrière rangée comme les autres, qui porte en plus un
// `nom` (carriere.json et resume.json). Elle se crée carrière ouverte (`sauverSous`) et reste en place quand on la rouvre :
// c'est une copie qui devient la carrière ouverte. La remplacer ou la supprimer demande `confirmed: true`.
// `avantRetour: true` (27/12/2026, carriere.json et resume.json) : partie mise de côté par un retour à la sauvegarde précédente ;
// la liste l'appelle « Avant retour ». Repère d'affichage seul : elle se rouvre et se range comme une carrière sans nom.
// Dossiers cachés : `.preparation-<id>` (écriture en cours), `.remplacee-<id>` (ancienne version pendant l'échange, remise
// en place par `list` si le jeu a été coupé entre les deux), `.supprimee-<id>` (suppression confirmée, en cours),
// `.rangement-<id>` (rangement ou réouverture en cours : la carrière est encore, ou déjà, dans `donnees.json` ; fini au
// lancement suivant par `finirRangements`), `.doublon-<id>` (copie exacte de la carrière ouverte laissée par une coupure :
// hors de la liste, jamais effacée).
// Exemple : `stash(dir)` range la carrière ouverte, `restore(dir, id)` la rouvre, `list(dir)` les décrit.
const fs = require('node:fs');
const path = require('node:path');
const { createHash, randomUUID } = require('node:crypto');
const { checkProfileSize, createStore } = require('./profile-safety.cjs');
const { materialize, TEXTS } = require('./model-delta.cjs');
const { causeClaire, etat, identite, nomConserve, precedenteDe } = require('./profil-secours.cjs');

const CAREER_KEYS = ['bdt-v1', 'bdt-backup-v1', 'bdt-before-import', 'bdt-recovery-invalid', 'bdt-backup-development', 'bdt-backup-economy', 'bdt-matchday-pending', 'bdt-exported-at'];
const ID = /^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/;
const SIDE_FILE = name => name === 'donnees-precedentes.json' || /^journal-.*\.jsonl$/.test(name);
const NOM_MAX = 60;
const JOURNAL = 'journal-actions.jsonl', PRECEDENTE = 'donnees-precedentes.json';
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
  const jour = typeof vue.jour === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(vue.jour) ? { jour: vue.jour } : {};
  return { club, league: texte(vue.league), rank: nombre(vue.rank), teams: nombre(vue.teams), last, trust: trust == null ? null : Math.round(Math.min(100, Math.max(0, trust))), ...jour };
}
function slotDir(dataDir, id) {
  if (typeof id !== 'string' || !ID.test(id)) refusal('identifiant invalide.');
  finirRangements(dataDir);
  const target = path.join(root(dataDir), id);
  const stat = fs.existsSync(target) ? fs.lstatSync(target) : null;
  if (!stat || !stat.isDirectory() || stat.isSymbolicLink()) refusal('carrière introuvable.');
  return target;
}
function readSlot(source, id) {
  let slot = null;
  try { slot = JSON.parse(fs.readFileSync(path.join(source, 'carriere.json'), 'utf8')); }
  catch (error) { refusal('carrière rangée illisible ; elle est conservée. Cause : ' + causeClaire(error)); }
  if (slot?.version !== 1 || slot.id !== id || typeof slot.store?.['bdt-v1'] !== 'string') refusal('carrière rangée illisible ; elle est conservée.');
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
// Nom choisi par le joueur : espaces et caractères invisibles réduits, 60 caractères au plus.
function nomPropre(value) {
  const nom = typeof value === 'string' ? value.normalize('NFC').replace(/[\p{C}\s]+/gu, ' ').trim() : '';
  if (!nom) throw Error('Donne un nom à ta sauvegarde.');
  if ([...nom].length > NOM_MAX) throw Error('Nom de sauvegarde trop long : ' + NOM_MAX + ' caractères au plus.');
  return nom;
}
const memeNom = (a, b) => a.toLocaleLowerCase('fr') === b.toLocaleLowerCase('fr');
// Description d'une carrière rangée. Fiche absente ou abîmée : refaite depuis la carrière, qui sinon disparaîtrait de la
// liste alors qu'elle est intacte ; null quand la carrière elle-même ne se lit pas (jamais effacée).
function readMeta(source, id) {
  const file = path.join(source, 'resume.json');
  try {
    const meta = JSON.parse(fs.readFileSync(file, 'utf8'));
    if (meta.version === 1 && meta.id === id) return meta;
  } catch { /* refaite ci-dessous */ }
  try {
    const slot = readSlot(source, id);
    const meta = { version: 1, id, ...summarize(slot.store['bdt-v1']), savedAt: fs.statSync(path.join(source, 'carriere.json')).mtime.toISOString(), ...(slot.nom ? { nom: slot.nom, empreinte: empreinte(slot) } : {}), ...(slot.avantRetour === true ? { avantRetour: true } : {}) };
    try { writeAtomic(file, JSON.stringify(meta)); } catch {}
    return meta;
  } catch { return null; }
}
function list(dataDir) {
  if (!fs.existsSync(root(dataDir))) return [];
  const entries = [];
  finirRangements(dataDir);
  // Remplacement coupé entre ses deux renommages : l'ancienne version reprend sa place.
  for (const name of fs.readdirSync(root(dataDir))) {
    const id = name.startsWith('.remplacee-') ? name.slice(11) : '';
    if (ID.test(id) && !fs.existsSync(path.join(root(dataDir), id))) try { fs.renameSync(path.join(root(dataDir), name), path.join(root(dataDir), id)); } catch {}
  }
  for (const id of fs.readdirSync(root(dataDir))) {
    if (!ID.test(id)) continue;
    const meta = readMeta(path.join(root(dataDir), id), id);
    if (!meta) continue;
    entries.push({ id, ...(typeof meta.nom === 'string' && meta.nom ? { nom: meta.nom } : {}), ...(meta.avantRetour === true ? { avantRetour: true } : {}), club: String(meta.club), season: meta.season, round: meta.round, savedAt: String(meta.savedAt), savedAtLocal: heureLocale(String(meta.savedAt)), ...(meta.apercu && typeof meta.apercu === 'object' ? { apercu: meta.apercu } : {}) });
  }
  return entries.sort((a, b) => b.savedAt.localeCompare(a.savedAt) || a.id.localeCompare(b.id));
}
function careerKeys(store) {
  const career = {};
  for (const key of CAREER_KEYS) if (Object.hasOwn(store, key)) career[key] = store[key];
  return career;
}
const empreinte = slot => createHash('sha256').update(JSON.stringify([slot.seed, slot.clock, careerKeys(slot.store)])).digest('hex');
// Écrit une carrière dans un dossier de préparation (complet et sur le disque avant d'être mis en place).
function preparer(dataDir, saved, id, extra, vue, savedAt) {
  const career = careerKeys(saved.store), temporary = path.join(root(dataDir), '.preparation-' + id);
  fs.mkdirSync(root(dataDir), { recursive: true });
  fs.mkdirSync(temporary);
  try {
    writeAtomic(path.join(temporary, 'carriere.json'), JSON.stringify({ version: 1, id, ...(extra.nom ? { nom: extra.nom } : {}), ...(extra.avantRetour ? { avantRetour: true } : {}), seed: saved.seed, clock: saved.clock, store: career }));
    writeAtomic(path.join(temporary, 'resume.json'), JSON.stringify({ version: 1, id, ...extra, ...summarize(career['bdt-v1']), savedAt, ...(vue ? { apercu: vue } : {}) }));
  } catch (error) { jeter(temporary); throw error; }
  return temporary;
}
const jeter = dir => { try { fs.rmSync(dir, { recursive: true, force: true }); } catch {} };
// « Sauvegarder sous » : copie nommée de la carrière ouverte, qui reste ouverte. `remplace` : identifiant de la sauvegarde
// nommée à remplacer (confirmée par le joueur) ; sans lui, un nom déjà pris est refusé.
function sauverSous(dataDir, { nom, remplace = null, confirmed = false, apercu: vue = null } = {}) {
  nom = nomPropre(nom);
  const nommees = list(dataDir).filter(entry => entry.nom), homonyme = nommees.find(entry => memeNom(entry.nom, nom));
  if (remplace !== null) {
    if (!nommees.some(entry => entry.id === remplace)) throw Error('Sauvegarde à remplacer introuvable.');
    if (confirmed !== true) throw Error('Confirmation requise pour remplacer une sauvegarde.');
  }
  if (homonyme && homonyme.id !== remplace) throw Error('Une sauvegarde porte déjà le nom « ' + homonyme.nom + ' ».');
  const saved = readProfile(dataDir);
  if (!saved || typeof saved.store['bdt-v1'] !== 'string') throw Error('Aucune carrière à sauvegarder.');
  const id = remplace ?? randomUUID(), target = path.join(root(dataDir), id), ancienne = path.join(root(dataDir), '.remplacee-' + id);
  jeter(path.join(root(dataDir), '.preparation-' + id));
  const temporary = preparer(dataDir, saved, id, { nom, empreinte: empreinte(saved) }, vue, new Date().toISOString());
  try {
    if (remplace !== null) { jeter(ancienne); fs.renameSync(target, ancienne); }
    try { fs.renameSync(temporary, target); }
    catch (error) { if (remplace !== null) fs.renameSync(ancienne, target); throw error; }
  } catch (error) { jeter(temporary); throw error; }
  if (remplace !== null) jeter(ancienne);
  return id;
}
// Sauvegarde nommée qui contient exactement la carrière ouverte (relue et comparée) : la ranger une seconde fois à chaque
// réouverture remplirait la liste de doublons. null au moindre doute, ou si un journal conservé accompagne la carrière.
function jumelle(dataDir) {
  const nommees = list(dataDir).filter(entry => entry.nom);
  if (!nommees.length || fs.readdirSync(dataDir).some(name => SIDE_FILE(name) && name !== JOURNAL && name !== PRECEDENTE)) return null;
  const saved = readProfile(dataDir);
  if (!saved || typeof saved.store['bdt-v1'] !== 'string') return null;
  const marque = empreinte(saved);
  for (const { id } of nommees) try {
    const source = slotDir(dataDir, id);
    if (readMeta(source, id)?.empreinte === marque && empreinte(readSlot(source, id)) === marque) return id;
  } catch { /* sauvegarde illisible : pas une jumelle */ }
  return null;
}
// La carrière ouverte est tenue mot pour mot par la sauvegarde nommée `id` : sa sauvegarde précédente la rejoint, sauf si elle
// en a déjà une. Échec : le fichier reste où il est.
function confierSecours(dataDir, id) {
  const cible = path.join(root(dataDir), id), file = path.join(dataDir, PRECEDENTE);
  try {
    if (etat(cible).etat === 'absente') fs.renameSync(file, path.join(cible, PRECEDENTE));
    else if (etat(cible).etat === 'lisible') fs.unlinkSync(file);
  } catch { /* absente ou tenue */ }
}
// Profil sans carrière : réglages, packs et préférences gardés.
function vider(dataDir, saved) {
  const store = { ...saved.store };
  for (const key of CAREER_KEYS) delete store[key];
  writeAtomic(path.join(dataDir, 'donnees.json'), JSON.stringify({ ...saved, store }), 'Écriture de sauvegarde impossible : ');
}
// Range la carrière ouverte ; le profil garde réglages, packs et préférences. Renvoie l'identifiant (null : rien à ranger).
function stash(dataDir, vue = null, avantRetour = false) {
  const saved = readProfile(dataDir);
  if (!saved || typeof saved.store['bdt-v1'] !== 'string') return null;
  const id = randomUUID(), target = path.join(root(dataDir), id), encours = path.join(root(dataDir), '.rangement-' + id);
  try {
    const temporary = preparer(dataDir, saved, id, avantRetour ? { avantRetour: true } : {}, vue, fs.statSync(path.join(dataDir, 'donnees.json')).mtime.toISOString());
    try { fs.renameSync(temporary, encours); } catch (error) { jeter(temporary); throw error; }
  } catch (error) {
    refusal('rangement impossible ; la carrière ouverte est conservée. Cause : ' + causeClaire(error));
  }
  // Fichiers de secours d'abord, profil ensuite. Un échec (fichier tenu par un antivirus, profil non réécrit) remet tout en
  // place : la carrière reste ouverte, sa copie rangée est retirée pour ne pas la dédoubler.
  let revenir = null;
  try { revenir = deplacerSecours(dataDir, encours); vider(dataDir, saved); }
  catch (error) { if (revenir?.() !== false && !fs.readdirSync(encours).some(SIDE_FILE)) jeter(encours); throw error; }
  // Rangée. Un dernier renommage refusé (dossier tenu un instant) est refait par la lecture suivante de la liste.
  try { fs.renameSync(encours, target); } catch {}
  return id;
}
// Déplace les fichiers de secours d'un dossier à l'autre : tous, ou aucun (un échec ramène ceux déjà partis). Rend le geste
// inverse, qui répond vrai quand tout est revenu.
function deplacerSecours(de, vers) {
  const faits = [];
  const revenir = () => faits.reduce((tout, name) => { try { fs.renameSync(path.join(vers, name), path.join(de, name)); return tout; } catch { return false; } }, true);
  try { for (const name of fs.readdirSync(de)) if (SIDE_FILE(name)) { fs.renameSync(path.join(de, name), path.join(vers, name)); faits.push(name); } }
  catch (error) { revenir(); throw error; }
  return revenir;
}
// Rangement ou réouverture coupés au milieu (`.rangement-<id>`), appelé avant toute lecture des carrières et au lancement du
// moteur, avant la première décision. Copie exacte de la carrière ouverte : la carrière n'a pas bougé, ses fichiers de
// secours reviennent près d'elle et la copie quitte la liste. Sinon (ou au moindre doute) la carrière reprend sa place dans la
// liste. Rien n'est effacé.
function finirRangements(dataDir) {
  let coupes;
  try { coupes = fs.readdirSync(root(dataDir)).filter(name => name.startsWith('.rangement-') && ID.test(name.slice(11))); } catch { return; }
  for (const name of coupes) try {
    const source = path.join(root(dataDir), name), id = name.slice(11);
    let double = false;
    try {
      const saved = readProfile(dataDir);
      double = typeof saved?.store['bdt-v1'] === 'string' && empreinte(saved) === empreinte(readSlot(source, id));
    } catch { /* doute : reste une carrière de la liste */ }
    if (double) for (const file of fs.readdirSync(source)) if (SIDE_FILE(file) && !fs.existsSync(path.join(dataDir, file))) fs.renameSync(path.join(source, file), path.join(dataDir, file));
    fs.renameSync(source, path.join(root(dataDir), double ? '.doublon-' + id : id));
    if (!double) rendreSecours(dataDir, id);
  } catch { /* refait la fois suivante */ }
}
// Réouverture coupée avant l'ouverture : la sauvegarde précédente, déjà sortie, retourne avec sa carrière.
function rendreSecours(dataDir, id) {
  const target = path.join(root(dataDir), id);
  if (hasActive(dataDir) || etat(target).etat !== 'absente') return;
  const secours = etat(dataDir);
  if (secours.etat === 'lisible' && secours.identite === identite(readSlot(target, id).store['bdt-v1'])) fs.renameSync(path.join(dataDir, PRECEDENTE), path.join(target, PRECEDENTE));
}
// Vrai si le journal ne contient aucune décision (en-tête et marques de sauvegarde seulement).
function journalVide(file) {
  try { return fs.readFileSync(file, 'utf8').split('\n').every(line => { if (!line) return true; const value = JSON.parse(line); return value.journal === 1 || typeof value.publication === 'string'; }); }
  catch { return false; }
}
// Rouvre une carrière rangée ; la carrière ouverte doit avoir été rangée avant. Une sauvegarde nommée reste en place.
function restore(dataDir, id) {
  const source = slotDir(dataDir, id);
  if (hasActive(dataDir)) refusal('une carrière est déjà ouverte.');
  const slot = readSlot(source, id);
  const saved = readProfile(dataDir) || { protocol: 1, seed: slot.seed, clock: slot.clock, store: {} };
  // Restes d'un profil sans carrière : mis de côté d'abord, remis en place si l'ouverture échoue. Un journal conservé reste
  // là (le joueur a été prévenu). Une fois la carrière ouverte, une sauvegarde précédente qui contient une carrière (ou ne
  // se lit pas) et un journal qui contient des décisions sont gardés sous leur nouveau nom, comme après « Repartir de zéro » ; les autres restes sont retirés.
  const garde = !['absente', 'sans-carriere'].includes(etat(dataDir).etat), restes = [];
  let revenir = null;
  const encours = path.join(root(dataDir), '.rangement-' + id);
  if (!slot.nom) fs.renameSync(source, encours);
  try {
    for (const name of [JOURNAL, PRECEDENTE]) {
      const file = path.join(dataDir, name), aside = path.join(dataDir, name.replace(/\.jsonl?$/, '') + '-conservees-' + randomUUID() + path.extname(name));
      if (!fs.existsSync(file)) continue;
      fs.renameSync(file, aside);
      restes.push({ file, aside, garder: name === PRECEDENTE ? garde : !journalVide(aside) });
    }
    // La carrière n'est ouverte (profil écrit) qu'une fois ses fichiers de secours en place : un échec avant ne change rien.
    if (!slot.nom) revenir = deplacerSecours(encours, dataDir);
    writeAtomic(path.join(dataDir, 'donnees.json'),
      JSON.stringify({ ...saved, seed: slot.seed, clock: slot.clock, store: { ...saved.store, ...slot.store } }),
      'Écriture de sauvegarde impossible : ');
  } catch (error) {
    revenir?.();
    for (const { file, aside } of restes) try { if (!fs.existsSync(file)) fs.renameSync(aside, file); } catch {}
    if (!slot.nom) try { fs.renameSync(encours, source); } catch {}
    throw error;
  }
  for (const { aside, garder } of restes) if (!garder) try { fs.unlinkSync(aside); } catch {}
  // Ouverte : si le dossier rangé ne peut pas partir maintenant, il reste sur le disque, hors de la liste (finirRangements).
  if (!slot.nom) try { retirer(dataDir, '.rangement-' + id); } catch {}
  return id;
}
function remove(dataDir, id, confirmed) {
  if (confirmed !== true) refusal('confirmation requise pour supprimer une carrière.');
  leguerSecours(dataDir, id, slotDir(dataDir, id));
  retirer(dataDir, id);
  // Ancienne version d'une sauvegarde remplacée, laissée par une coupure : elle ne doit pas revenir à la place.
  if (fs.existsSync(path.join(root(dataDir), '.remplacee-' + id))) try { retirer(dataDir, '.remplacee-' + id); } catch {}
  return id;
}
// Suppression d'une copie de la carrière ouverte (ancien doublon, sauvegarde nommée) : si la carrière ouverte n'a pas encore sa
// propre sauvegarde précédente, elle reçoit celle de la copie, ou à défaut la copie elle-même. Carrière non ouverte : la
// sauvegarde précédente passe à une autre copie de la liste. Écriture impossible : la suppression est refusée.
function leguerSecours(dataDir, id, source) {
  let slot;
  try { slot = readSlot(source, id); } catch { return; }
  const repere = identite(slot.store['bdt-v1']), offert = etat(source).etat;
  let saved = null;
  try { saved = readProfile(dataDir); } catch { /* profil refusé : rien à protéger près de lui */ }
  if (typeof saved?.store['bdt-v1'] === 'string' && identite(saved.store['bdt-v1']) === repere) {
    const present = etat(dataDir).etat, file = path.join(dataDir, PRECEDENTE);
    if (present === 'lisible' || present === 'verrouillee') return;
    if (present === 'abimee') fs.renameSync(file, path.join(dataDir, nomConserve()));
    if (offert === 'lisible') { fs.renameSync(path.join(source, PRECEDENTE), file); return; }
    const store = { ...saved.store };
    for (const key of CAREER_KEYS) delete store[key];
    writeAtomic(file, JSON.stringify({ protocol: 1, seed: slot.seed, clock: slot.clock, store: { ...store, ...slot.store } }));
    return;
  }
  if (offert === 'absente' || offert === 'sans-carriere') return;
  for (const { id: autre } of list(dataDir)) if (autre !== id) try {
    const cible = slotDir(dataDir, autre);
    if (etat(cible).etat !== 'absente' || identite(readSlot(cible, autre).store['bdt-v1']) !== repere) continue;
    fs.renameSync(path.join(source, PRECEDENTE), path.join(cible, PRECEDENTE));
    return;
  } catch { /* copie illisible : la suivante */ }
}
// Le dossier quitte la liste d'un seul geste, puis s'efface : une coupure ne laisse jamais une carrière à moitié effacée
// dans la liste. Les suppressions déjà confirmées mais coupées sont finies au passage.
function retirer(dataDir, name) {
  fs.renameSync(path.join(root(dataDir), name), path.join(root(dataDir), '.supprimee-' + randomUUID()));
  for (const reste of fs.readdirSync(root(dataDir))) if (reste.startsWith('.supprimee-')) jeter(path.join(root(dataDir), reste));
}
// Retour à la sauvegarde précédente (carrière bloquée, filet-anti-blocage.cjs) : elle devient d'abord une carrière rangée, puis
// s'ouvre comme les autres ; la partie en cours est rangée. Copie écrite avant tout enregistrement : celui-ci remplace la
// sauvegarde précédente. Coupure à n'importe quel moment : les deux parties sont sur le disque et dans la liste.
function sortirPrecedente(dataDir, { confirmed, repere, jour } = {}) {
  if (confirmed !== true) throw Error('Confirmation requise pour revenir à la sauvegarde précédente.');
  const vue = precedenteDe(dataDir, identite(readProfile(dataDir)?.store['bdt-v1']));
  if (!vue || vue.repere !== repere) throw Error('Cette sauvegarde précédente n’est plus disponible. Rien n’a changé.');
  const id = randomUUID(), temporary = preparer(dataDir, vue.saved, id, {}, apercu({ jour }), new Date(vue.savedAt).toISOString());
  try { fs.renameSync(temporary, path.join(root(dataDir), id)); } catch (error) { jeter(temporary); throw error; }
  return id;
}
// Retour manqué : la copie quitte la liste seulement si la sauvegarde précédente est toujours à sa place, mot pour mot.
function rendrePrecedente(dataDir, id) {
  try {
    const slot = readSlot(slotDir(dataDir, id), id), vue = precedenteDe(dataDir, identite(slot.store['bdt-v1']));
    if (vue && empreinte(vue.saved) === empreinte(slot)) retirer(dataDir, id);
  } catch { /* la copie reste dans la liste */ }
}
// Sauvegarde complète de la carrière ouverte avant de fermer le moteur, sautée quand le profil sur disque est déjà
// exactement la carrière en mémoire (worker.cjs, handle.publieIntact : journal vide, rien en attente, même magasin) :
// elle réécrirait le même profil et coûte ≈ 1,2 s sur une grosse carrière.
function enregistrer(host, id) {
  const intact = typeof host.bridge.handle.publieIntact === 'function' && host.bridge.handle.publieIntact();
  return intact ? { id, ok: true, skipped: true } : host.bridge.handle({ id, command: 'save', payload: {} });
}
// Dossier des carrières pour un dossier de données donné (celui de l'interface ou son parent).
const dossierProfil = base => path.resolve(base, path.basename(base) === 'PrototypeGodot' ? '' : 'PrototypeGodot');
// Aucune carrière ouverte mais des carrières rangées (« Nouvelle carrière » puis « ← Accueil », création abandonnée) :
// le modèle porte la plus récente dans `meta.derniereCarriere`, pour que l'Accueil propose toujours de la reprendre.
// Ajout d'affichage seul, rien n'est écrit.
function proposerReprise(base, result) {
  const model = result?.model;
  if (!result?.ok || !model?.meta || model.club) return result;
  let derniere = null;
  try { derniere = list(dossierProfil(base)).find(entry => !entry.avantRetour) ?? null; } catch { /* liste illisible : l'Accueil reste tel quel */ }
  if (derniere) { model.meta.derniereCarriere = derniere; delete model[TEXTS]; }
  return result;
}
// Commande `career_slots` du moteur (worker.cjs, mode stdio) : {action:'list'|'new'|'open'|'delete'|'save_as'|'previous', id?, confirmed?}.
// `previous` {confirmed, repere, jour?, apercu?} : `open` de la sauvegarde précédente (commande `restore_previous`, profil-secours.cjs).
// `save_as` {nom, id? (sauvegarde nommée à remplacer), confirmed?, apercu?} : enregistre puis copie, moteur laissé ouvert.
// `new` et `open` enregistrent la carrière ouverte, ferment le moteur, déplacent les carrières puis relancent le moteur ;
// la réponse porte alors le modèle complet de la carrière ouverte. Toutes les réponses portent `careerSlots`.
function command(request, host) {
  const id = request.id ?? null, payload = request.payload || {}, action = payload.action;
  const dataDir = dossierProfil(host.options.dataDir);
  // Profil refusé (trop volumineux, illisible) : aucune carrière ouverte, la liste répond quand même (pas de boucle à l'Accueil).
  const openCareer = () => { try { return active(dataDir); } catch (error) { if (error.profileRefused) return null; throw error; } };
  const describe = () => ({ active: openCareer(), saved: list(dataDir) });
  // Modèle joint à chaque réponse : l'interface attend un modèle pour terminer la commande.
  const current = () => ({ ...host.bridge.handle({ id, command: 'snapshot', payload: {} }), careerSlots: describe() });
  let sortie = null;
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
    if (action === 'save_as') {
      if (host.bridge.handle.enMatch?.()) throw Error('Pas de sauvegarde pendant un match : termine-le d’abord.');
      const nom = nomPropre(payload.nom), fait = enregistrer(host, id);
      if (!fait.ok) throw Error(fait.error || 'Sauvegarde impossible.');
      sauverSous(dataDir, { nom, remplace: payload.id ?? null, confirmed: payload.confirmed === true, apercu: apercu(payload.apercu) });
      return current();
    }
    if (action !== 'new' && action !== 'open' && action !== 'previous') refusal('action inconnue.');
    if (action === 'previous') {
      if (host.bridge.handle.enMatch?.()) throw Error('Pas de retour en arrière pendant un match : termine-le d’abord.');
      sortie = sortirPrecedente(dataDir, payload);
    }
    const cible = sortie ?? payload.id;
    if (action === 'open') slotDir(dataDir, cible);
    const vue = apercu(payload.apercu);
    const saved = enregistrer(host, id);
    if (!saved.ok && hasActive(dataDir)) {
      // Vraie cause gardée, sans « Carrières : » ni second deux-points (texte du directeur, 04/12).
      const cause = (saved.error || 'erreur inconnue').replace('Écriture de sauvegarde impossible : ', '');
      throw Error('Changement de carrière impossible : ' + cause + (cause.endsWith('.') ? '' : '.'));
    }
    host.bridge.close();
    let stashed = null, double = null;
    try {
      // Carrière ouverte déjà tenue mot pour mot par une sauvegarde nommée : rien à ranger en plus.
      if (action !== 'new') double = jumelle(dataDir);
      if (double) { vider(dataDir, readProfile(dataDir)); confierSecours(dataDir, double); }
      else stashed = stash(dataDir, vue, action === 'previous');
      if (action !== 'new') restore(dataDir, cible);
    } catch (error) {
      if ((stashed || double) && !hasActive(dataDir)) { try { restore(dataDir, stashed || double); } catch {} }
      host.bridge = host.create(host.options);
      throw error;
    }
    host.bridge = host.create(host.options);
    const result = current();
    // Sauvegarde précédente refusée par le moteur : la partie quittée est rouverte, l'autre reste dans la liste.
    if (sortie && (!result.ok || materialize(result).model?.meta?.recoveryRequired)) {
      host.bridge.close();
      try { stash(dataDir); restore(dataDir, stashed || double); } finally { host.bridge = host.create(host.options); }
      throw Error('La sauvegarde précédente ne s’ouvre pas : ta partie est restée où elle en était.');
    }
    if (action === 'new') {
      if (stashed) host.archivedOnExit = stashed;
    } else {
      // Revenir à la carrière qu'on vient de ranger en annulant la création conserve la lecture du Journal.
      if (!stashed && cible === host.archivedOnExit && result.ok && result.model?.club) {
        result.model.meta.careerReloadUnchanged = true;
        delete result.model[TEXTS]; // Le texte de la projection précède l'ajout de cet accusé.
      }
      host.archivedOnExit = null;
    }
    return { ...result, reopened: true };
  } catch (error) {
    if (sortie) rendrePrecedente(dataDir, sortie);
    // Profil refusé (illisible, trop volumineux) : les carrières rangées restent listées.
    const attempt = (read, fallback) => { try { return read(); } catch { return fallback; } };
    return { id, ok: false, model: null, error: error.syscall === undefined ? error.message : 'Opération impossible : ' + causeClaire(error), careerSlots: { active: attempt(() => active(dataDir), null), saved: attempt(() => list(dataDir), []) } };
  }
}
module.exports = { CAREER_KEYS, NOM_MAX, sauverSous, apercu, heureLocale, finirRangements, list, active, stash, restore, remove, summarize, command, archivedCareer, proposerReprise };
