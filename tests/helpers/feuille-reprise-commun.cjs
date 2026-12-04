'use strict';
// Aides communes des suites tests/feuille-reprise-ancienne*.cjs (composition « comme FM », 03/12/2026), découpées pour le délai CI.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const readline = require('node:readline');
const { spawn, spawnSync } = require('node:child_process');
const RACINE = path.resolve(__dirname, '..', '..');
const WORKER = path.join(RACINE, 'native/engine/worker.cjs');
const DRAPEAU = 'CD_HARNAIS_FEUILLE_HISTORIQUE';
const temp = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-feuille-reprise-'));
process.on('exit', () => fs.rmSync(temp, { recursive: true, force: true }));
// Le moteur du jeu : programme lancé avec --data-dir, une requête JSON par ligne. Environnement sans drapeau du harnais.
async function moteur(dossier, requetes, { harnais = false } = {}) {
  const env = { ...process.env };
  if (harnais) env[DRAPEAU] = '1'; else delete env[DRAPEAU];
  const enfant = spawn(process.execPath, ['--max-old-space-size=4096', WORKER, '--data-dir', dossier], { env, stdio: ['pipe', 'pipe', 'inherit'], windowsHide: true });
  const lignes = readline.createInterface({ input: enfant.stdout })[Symbol.asyncIterator]();
  const reponses = [];
  try {
    let id = 0;
    for (const [command, payload] of [...requetes, ['shutdown', {}]]) {
      enfant.stdin.write(JSON.stringify({ id: ++id, command, payload }) + '\n');
      const { value } = await lignes.next();
      reponses.push(JSON.parse(value));
    }
  } finally { enfant.stdin.end(); await new Promise(r => enfant.exitCode !== null ? r() : enfant.once('exit', r)); }
  return reponses.slice(0, -1);
}
// Partie ancienne : créée par le code de la base (tests/helpers/ancienne-partie.cjs), copiée dans un dossier jetable.
function partieAncienne(cas) {
  const dossier = path.join(temp, cas);
  const pretes = process.env.CD_FEUILLE_ANCIENNES;
  if (pretes && fs.existsSync(path.join(pretes, cas + '.json'))) {
    fs.cpSync(path.join(pretes, cas), dossier, { recursive: true });
    return JSON.parse(fs.readFileSync(path.join(pretes, cas + '.json'), 'utf8'));
  }
  const base = process.env.CD_FEUILLE_BASE;
  if (!base) {
    // Parties créées par le harnais de ce dépôt (même forme), préparées une fois par lot (helpers/carrieres-preparees.cjs).
    console.log('Sans CD_FEUILLE_BASE : partie sans réglage créée par le harnais de ce dépôt (même forme), préparée une fois.');
    const prep = require('./carrieres-preparees.cjs').preparer('anciennes');
    fs.cpSync(path.join(prep, cas), dossier, { recursive: true });
    return JSON.parse(fs.readFileSync(path.join(prep, cas + '.json'), 'utf8'));
  }
  fs.mkdirSync(dossier);
  const r = spawnSync(process.execPath, ['--max-old-space-size=4096', path.join(__dirname, 'ancienne-partie.cjs'), base || RACINE, dossier, cas], { encoding: 'utf8', windowsHide: true, maxBuffer: 1 << 26 });
  assert.equal(r.status, 0, r.stderr);
  return JSON.parse(r.stdout.trim().split('\n').pop());
}
const feuilleDe = model => [...model.lineup, ...model.reserves];

module.exports = { assert, fs, os, path, readline, spawn, spawnSync, RACINE, WORKER, DRAPEAU, temp, moteur, partieAncienne, feuilleDe };
