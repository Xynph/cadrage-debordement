'use strict';
// Carte de reprise de l'Accueil (« où en étais-je ? ») dans le vrai Godot : voir godot-carte-reprise-bureau.gd.
// Vrai moteur : un match joué puis sauvegardé ; Godot rouvre une COPIE de ce profil comme à la reprise, lit la carte, mesure le
// temps de lecture, vérifie que le profil n'a pas changé d'un octet. Phase « neuve » : carrière neuve sans rien à résumer.
// CD_CARTE_CAPTURES=<dossier> : captures sous affichage réel, pour chaque présentation de CD_CARTE_VARIANTES (défaut : lignes).
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');

test('Bande Reprise du Bureau : trois structures, états normal, plein et vide, 720p à 1440p', { skip: !process.env.CD_GODOT_EXECUTABLE && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent' }, () => {
  const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-reprise-'));
  const env = { ...process.env, CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_SEED: process.env.CD_GODOT_SEED || '7', CD_GODOT_SELF_TEST: '0', CD_GODOT_DATA_DIR: profile };
  const { ouvrir, creer, jusquAuMatch, jouerLeMatch } = require('./helpers/carriere-monde.cjs');
  const jeu = ouvrir({ dataDir: profile, mandatoryPress: false, seed: Number(env.CD_GODOT_SEED) });
  try {
    const modele = jouerLeMatch(jeu, jusquAuMatch(jeu, creer(jeu, 29)));
    jeu.call('save');
    const d = jeu.call('snapshot').precedemment.dernier;
    assert.ok(d, 'un match joué : un dernier résultat existe');
    env.CD_REPRISE_ATTENDU = JSON.stringify({ adversaire: d.adversaire, score: d.score, issue: d.issue });
  } finally { jeu.fermer(); }
  const lancer = (phase, variante) => {
    const captures = process.env.CD_CARTE_CAPTURES;
    const argv = ['--audio-driver', 'Dummy', '--max-fps', '120', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'godot-carte-reprise-bureau.gd')];
    if (!captures) argv.unshift('--headless');
    const donnees = phase === 'vide' ? fs.mkdtempSync(path.join(os.tmpdir(), 'cd-bande-vide-')) : fs.mkdtempSync(path.join(os.tmpdir(), 'cd-reprise-copie-'));
    if (phase !== 'vide') for (const f of fs.readdirSync(profile)) fs.cpSync(path.join(profile, f), path.join(donnees, f), { recursive: true });
    const result = spawnSync(process.env.CD_GODOT_EXECUTABLE, argv, { env: { ...env, CD_BANDE_PHASE: phase, CD_GODOT_DATA_DIR: donnees, CD_REPRISE_BANDE: variante, ...(captures ? { CD_CARTE_CAPTURES: captures } : {}) }, encoding: 'utf8', timeout: 600000 });
    const output = (result.stdout || '') + (result.stderr || '');
    console.log(output.trim().split('\n').filter(l => /CARTE-REPRISE|FAIL|ERROR/.test(l)).join('\n'));
    if (result.error) throw result.error;
    assert.equal(result.status, 0, phase + ' : ' + output.slice(-6000));
    assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error|ERROR:/);
    fs.rmSync(donnees, { recursive: true, force: true });
  };
  const variantes = (process.env.CD_BANDE_VARIANTES || 'tuiles,frise,liste').split(',');
  for (const v of variantes) { if (!process.env.CD_BANDE_SANS_NORMAL) lancer('normal', v); lancer('vide', v); }
  fs.rmSync(profile, { recursive: true, force: true });
});
