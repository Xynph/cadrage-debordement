'use strict';
// Secours du profil (23/12/2026) : ce qui sert quand le jeu a été coupé ou que la sauvegarde principale est abîmée.
//  - `proprietaireVivant` : le programme qui porte le numéro noté dans un verrou est-il bien celui qui l'a posé ?
//    Windows redonne les numéros de processus : après une coupure, un autre programme peut porter celui de l'ancien jeu.
//    Un programme démarré APRÈS l'écriture du verrou ne peut pas l'avoir posé.
//  - `precedente` : la sauvegarde d'avant (`donnees-precedentes.json`) est-elle lisible ?
//  - `command` (`restore_previous`) : reprendre cette sauvegarde. Le fichier abîmé est gardé sous un autre nom,
//    rien n'est effacé, et le moteur est relancé pour la charger par le chemin habituel (mêmes contrôles).
const { execFileSync } = require('node:child_process');
const { randomUUID } = require('node:crypto');
const fs = require('node:fs');
const path = require('node:path');
const profileSafetyFactory = require('./profile-safety.cjs');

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

// Sauvegarde précédente lisible : { savedAt } (heure de son écriture), sinon null.
function precedente(dataDir) {
  const file = path.join(dataDir, PRECEDENTE);
  try {
    const stat = fs.lstatSync(file);
    if (!stat.isFile()) return null;
    const saved = JSON.parse(profileSafetyFactory.createStore(dataDir).readProfile(file).toString('utf8'));
    if (saved.protocol !== 1 || !Number.isInteger(saved.seed) || !Number.isFinite(saved.clock) || !saved.store
      || typeof saved.store !== 'object' || Array.isArray(saved.store) || typeof saved.store['bdt-v1'] !== 'string') return null;
    return { savedAt: Math.round(stat.mtimeMs) };
  } catch { return null; }
}

// Commande `restore_previous`, traitée comme `career_slots` : moteur fermé, fichiers échangés, moteur relancé.
function command(request, host) {
  const id = request.id ?? null, dataDir = dossier(host.options.dataDir);
  const snapshot = () => host.bridge.handle({ id, command: 'snapshot', payload: {} });
  try {
    const avant = snapshot();
    if (!avant.ok) return avant;
    if (!avant.model?.meta?.recoveryRequired) throw Error('Aucune sauvegarde à reprendre.');
    if (!precedente(dataDir)) throw Error('Sauvegarde précédente introuvable.');
    const principal = path.join(dataDir, PRINCIPAL), secours = path.join(dataDir, PRECEDENTE);
    const garde = path.join(dataDir, 'donnees-endommagees-' + randomUUID() + '.json');
    host.bridge.close();
    let deplace = false;
    try {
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
    return { id, ok: false, model: null, error: error.message };
  }
}

module.exports = { command, precedente, proprietaireVivant, debutProcessus, MARGE_MS };
