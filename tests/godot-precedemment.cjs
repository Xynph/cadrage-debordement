'use strict';
// Ligne « Précédemment » du Bureau dans le vrai Godot : voir godot-precedemment.gd.
// Deux processus sur le même profil : 1) carrière neuve (rien) puis modèles joués posés sur l'interface ; 2) rechargement
// du profil existant (la ligne est armée au chargement). CD_PREC_CAPTURES=<dossier> : captures sous affichage réel.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');

test('Précédemment : ligne du Bureau, 1280×720, 1920×1080 et 2560×1440', { skip: !process.env.CD_GODOT_EXECUTABLE && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent' }, () => {
  const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-prec-'));
  const env = { ...process.env, CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_SEED: process.env.CD_GODOT_SEED || '7', CD_GODOT_SELF_TEST: '0', CD_GODOT_DATA_DIR: profile };
  const { ouvrir, creer, jouer } = require('./helpers/carriere-monde.cjs');
  const jeu = ouvrir({ testVm: true, hebdomadaire: true, rapide: true, seed: Number(env.CD_GODOT_SEED) });
  try {
    const modele = jouer(jeu, creer(jeu, 29), 1);
    const P = require('../native/engine/precedemment.cjs');
    // Le moteur attache la ligne à ses réponses (worker.cjs) : même contenu que le module appelé directement.
    assert.deepEqual(modele.precedemment, P.contenu(modele), 'model.precedemment attaché par le moteur');
    assert.equal(modele.precedemment.afficher, true, 'un match joué : le moteur donne une ligne');
    env.CD_PREC_MODELE = path.join(profile, 'joue.json');
    fs.writeFileSync(env.CD_PREC_MODELE, JSON.stringify(modele));
  } finally { jeu.fermer(); }
  const lancer = phase => {
    const argv = ['--audio-driver', 'Dummy', '--max-fps', '120', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'godot-precedemment.gd')];
    if (!process.env.CD_PREC_CAPTURES) argv.unshift('--headless');
    const result = spawnSync(process.env.CD_GODOT_EXECUTABLE, argv, { env: { ...env, CD_PREC_PHASE: phase }, encoding: 'utf8', windowsHide: true, timeout: 900000 });
    const output = (result.stdout || '') + (result.stderr || '');
    console.log(output.trim().split('\n').filter(l => /PRECEDEMMENT|FAIL|ERROR/.test(l)).join('\n'));
    if (result.error) throw result.error;
    assert.equal(result.status, 0, phase + ' : ' + output.slice(-6000));
    assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error|ERROR:/);
  };
  lancer('creer');
  lancer('recharger');
});
