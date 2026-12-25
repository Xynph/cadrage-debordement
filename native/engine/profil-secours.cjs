'use strict';
// Secours du profil (23/12/2026) : ce qui sert quand le jeu a été coupé ou que la sauvegarde principale est abîmée.
//  - `proprietaireVivant` : le programme qui porte le numéro noté dans un verrou est-il bien celui qui l'a posé ?
//    Windows redonne les numéros de processus : après une coupure, un autre programme peut porter celui de l'ancien jeu.
//    Un programme démarré APRÈS l'écriture du verrou ne peut pas l'avoir posé.
//  - `etat` / `precedente` : la sauvegarde d'avant (`donnees-precedentes.json`) est-elle lisible, et de quelle carrière ?
//  - `command` (`restore_previous`) : reprendre cette sauvegarde. Le fichier abîmé est gardé sous un autre nom,
//    rien n'est effacé, et le moteur est relancé pour la charger par le chemin habituel (mêmes contrôles).
//    Carrière ouverte et bloquée (filet-anti-blocage.cjs, 25/12/2026) : même commande avec `confirmed` et le `repere` de la
//    sauvegarde proposée ; la partie en cours est rangée dans « Mes carrières » (career-slots.cjs, `previous`).
const { execFileSync } = require('node:child_process');
const { randomUUID } = require('node:crypto');
const fs = require('node:fs');
const path = require('node:path');
const profileSafetyFactory = require('./profile-safety.cjs');
const { createJournal, sha256 } = require('./action-journal.cjs');

const PRINCIPAL = 'donnees.json', PRECEDENTE = 'donnees-precedentes.json';
// Écart toléré entre l'heure de démarrage lue auprès du système et l'heure d'écriture du verrou.
const MARGE_MS = 2000;

// Heure de démarrage (ms depuis 1970) du processus `pid`, ou null si le système ne la donne pas.
function debutProcessus(pid) {
  if (!Number.isSafeInteger(pid) || pid <= 0) return null;
  try {
    if (process.platform === 'win32') {
      const powershell = path.join(process.env.SystemRoot || 'C:\\Windows', 'System32', 'WindowsPowerShell', 'v1.0', 'powershell.exe');
      const script = '$d=$null;try{$d=(Get-Process -Id ' + pid + ' -ErrorAction Stop).StartTime}catch{};'
        + 'if(-not $d){try{$d=(Get-CimInstance Win32_Process -Filter "ProcessId=' + pid + '" -ErrorAction Stop).CreationDate}catch{}};'
        + 'if($d){[DateTimeOffset]::new($d.ToUniversalTime()).ToUnixTimeMilliseconds()}';
      const sortie = execFileSync(powershell, ['-NoProfile', '-NonInteractive', '-Command', script],
        { windowsHide: true, timeout: 20000, encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'] }).trim();
      return /^\d+$/.test(sortie) ? Number(sortie) : null;
    }
    const sortie = execFileSync('ps', ['-o', 'lstart=', '-p', String(pid)],
      { timeout: 20000, encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'], env: { ...process.env, LC_ALL: 'C' } }).trim();
    const date = Date.parse(sortie);
    return Number.isFinite(date) ? date : null;
  } catch { return null; }
}

// Faux seulement quand c'est sûr : processus disparu, ou démarré après l'écriture du verrou (`ecritMs`).
// Dans le doute (heure de démarrage inconnue), le verrou est respecté.
function proprietaireVivant(pid, ecritMs, options = {}) {
  if (!Number.isSafeInteger(pid) || pid <= 0) return true;
  try { process.kill(pid, 0); } catch (probe) { if (probe.code === 'ESRCH') return false; }
  const debut = (options.debut || debutProcessus)(pid);
  return !(debut !== null && Number.isFinite(ecritMs) && debut > ecritMs + MARGE_MS);
}

const dossier = base => path.resolve(base, path.basename(base) === 'PrototypeGodot' ? '' : 'PrototypeGodot');

// Fichier tenu un instant par un autre programme (antivirus, copie en cours) : cinq essais en 0,15 s.
const VERROU = new Set(['EBUSY', 'EPERM', 'EACCES']);
function patienter(geste) {
  for (const pause of [10, 20, 40, 80]) {
    try { return geste(); } catch (error) { if (!VERROU.has(error?.code)) throw error; }
    Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, pause);
  }
  return geste();
}

// Repère d'une carrière dans son texte enregistré : sa graine de création, qui ne change jamais (career-variation.cjs) ; à
// défaut (carrière d'avant), son club. null : pas de carrière.
function identite(text) {
  if (typeof text !== 'string') return null;
  const cle = '"careerVariation":', at = text.indexOf(cle);
  if (at >= 0 && at === text.lastIndexOf(cle)) {
    const graine = /^\{"version":\d+,"seed":(\d+)/.exec(text.slice(at + cle.length, at + cle.length + 80));
    // Number : un morceau de texte garderait toute la carrière (22 Mo) en mémoire.
    if (graine) return 'graine:' + Number(graine[1]);
  }
  try {
    let state = JSON.parse(text);
    if (state?.state && typeof state.state === 'object') state = state.state;
    if (Number.isInteger(state?.careerVariation?.seed)) return 'graine:' + state.careerVariation.seed;
    return 'club:' + (state?.clubs?.[state.club]?.name ?? state?.club ?? '');
  } catch { return 'illisible'; }
}

// Ce que contient un fichier de profil : `etat` vaut 'absente', 'lisible' (une carrière, `identite`, `savedAt`),
// 'sans-carriere' (réglages seuls), 'verrouillee' (illisible pour le moment) ou 'abimee'. Les deux derniers peuvent être la
// seule copie d'une carrière : ils ne valent jamais « absente ».
function etat(dataDir, nom = PRECEDENTE) {
  const file = path.join(dataDir, nom);
  try {
    const stat = patienter(() => fs.lstatSync(file));
    if (!stat.isFile()) return { etat: 'abimee', identite: null };
    const saved = JSON.parse(patienter(() => profileSafetyFactory.createStore(dataDir).readProfile(file)).toString('utf8'));
    if (saved.protocol !== 1 || !Number.isInteger(saved.seed) || !Number.isFinite(saved.clock) || !saved.store
      || typeof saved.store !== 'object' || Array.isArray(saved.store)) return { etat: 'abimee', identite: null };
    if (typeof saved.store['bdt-v1'] !== 'string') return { etat: 'sans-carriere', identite: null };
    const repere = identite(saved.store['bdt-v1']);
    return repere === 'illisible' ? { etat: 'abimee', identite: null } : { etat: 'lisible', identite: repere, savedAt: Math.round(stat.mtimeMs) };
  } catch (error) {
    if (error?.code === 'ENOENT') return { etat: 'absente', identite: null };
    return { etat: typeof error?.code === 'string' ? 'verrouillee' : 'abimee', identite: null };
  }
}

// Sauvegarde précédente lisible : { savedAt } (heure de son écriture), sinon null.
function precedente(dataDir) {
  const vue = etat(dataDir);
  return vue.etat === 'lisible' ? { savedAt: vue.savedAt } : null;
}

// Sauvegarde précédente de la carrière `carriere` (repère rendu par `identite`) : { saved, savedAt, repere }, sinon null (absente,
// illisible, autre carrière). `repere` : ce fichier-là ; une autre sauvegarde l'a remplacé, il change.
function precedenteDe(dataDir, carriere) {
  if (typeof carriere !== 'string' || !/^(graine|club):/.test(carriere)) return null;
  const vue = etat(dataDir);
  if (vue.etat !== 'lisible' || vue.identite !== carriere) return null;
  try {
    const file = path.join(dataDir, PRECEDENTE), s = fs.lstatSync(file, { bigint: true });
    return { saved: JSON.parse(patienter(() => profileSafetyFactory.createStore(dataDir).readProfile(file)).toString('utf8')), savedAt: vue.savedAt, repere: [s.ino, s.size, s.mtimeNs].join('-') };
  } catch { return null; }
}

// Nom sous lequel une sauvegarde précédente est mise à l'abri : plus jamais recouverte par la carrière ouverte.
const nomConserve = () => 'donnees-precedentes-conservees-' + randomUUID() + '.json';

// Cause d'un échec de lecture ou d'écriture, en français clair. Les textes du système et du moteur JavaScript (« ENOSPC: no
// space left on device », « Unexpected end of JSON input ») ne sont jamais montrés ; un message déjà écrit pour le joueur
// est rendu tel quel. Le nom de l'erreur est lu (et non sa classe) : elle peut venir d'un autre contexte (vm).
const CAUSES_FICHIER = {
  ENOSPC: 'le disque est plein.', EDQUOT: 'le disque est plein.', EROFS: 'le disque est en lecture seule.',
  EACCES: 'l’accès au dossier de sauvegarde est refusé.', EPERM: 'l’accès au dossier de sauvegarde est refusé.',
  EBUSY: 'le fichier est utilisé par un autre programme.', ENOENT: 'un fichier de sauvegarde est introuvable.',
};
const ERREURS_TECHNIQUES = new Set(['SyntaxError', 'TypeError', 'RangeError', 'ReferenceError', 'EvalError', 'URIError', 'InternalError']);
function causeClaire(error) {
  if (typeof error?.code === 'string' && error.syscall !== undefined) return CAUSES_FICHIER[error.code] || 'erreur du disque (' + error.code + ').';
  if (!error?.message || ERREURS_TECHNIQUES.has(error.name)) return 'le fichier est abîmé ou incomplet.';
  return String(error.message);
}
const profilIllisible = error => 'Sauvegarde illisible : ' + causeClaire(error);

// Commande `restore_previous`, traitée comme `career_slots` : moteur fermé, fichiers échangés, moteur relancé.
function command(request, host) {
  const id = request.id ?? null, dataDir = dossier(host.options.dataDir);
  const snapshot = () => host.bridge.handle({ id, command: 'snapshot', payload: {} });
  try {
    const avant = snapshot();
    if (!avant.ok) return avant;
    if (!avant.model?.meta?.recoveryRequired) {
      if (request.payload?.confirmed !== true) throw Error('Aucune sauvegarde à reprendre.');
      return require('./career-slots.cjs').command({ id, payload: { ...request.payload, action: 'previous' } }, host);
    }
    if (!precedente(dataDir)) throw Error('Sauvegarde précédente introuvable.');
    const principal = path.join(dataDir, PRINCIPAL), secours = path.join(dataDir, PRECEDENTE);
    const garde = path.join(dataDir, 'donnees-endommagees-' + randomUUID() + '.json');
    host.bridge.close();
    let deplace = false;
    try {
      // Décisions notées après cette sauvegarde : le journal les rend au relancement, jusqu'à la sauvegarde abîmée.
      createJournal(dataDir).jusquaPublication(sha256(fs.readFileSync(secours)));
      if (fs.existsSync(principal)) { fs.renameSync(principal, garde); deplace = true; }
      fs.renameSync(secours, principal);
    } catch (error) {
      if (deplace && !fs.existsSync(principal)) { try { fs.renameSync(garde, principal); } catch {} }
      host.bridge = host.create(host.options);
      throw error;
    }
    host.bridge = host.create(host.options);
    host.archivedOnExit = null;
    const result = snapshot();
    if (result.ok && result.model?.meta) result.model.meta.recoveryBackup = deplace ? garde : null;
    return { ...result, reopened: true };
  } catch (error) {
    return { id, ok: false, model: null, error: error.syscall === undefined ? error.message : 'Reprise impossible : ' + causeClaire(error) };
  }
}

module.exports = { command, causeClaire, profilIllisible, precedente, precedenteDe, etat, identite, patienter, nomConserve, proprietaireVivant, debutProcessus, MARGE_MS };
