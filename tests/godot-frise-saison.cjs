'use strict';
// Frise de la saison (bandeau du Bureau) dans le vrai Godot : voir godot-frise-saison.gd.
// CD_FRISE_CAPTURES=<dossier> : captures (sous affichage réel) et, en plus, un modèle de mi-saison joué par le moteur Node.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');

test('Frise de la saison : bandeau du Bureau, 1280×720 et 1920×1080', { skip: !process.env.CD_GODOT_EXECUTABLE && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent' }, () => {
  const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-frise-'));
  const env = { ...process.env, CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_SEED: process.env.CD_GODOT_SEED || '7', CD_GODOT_SELF_TEST: '0', CD_GODOT_DATA_DIR: profile };
  if (process.env.CD_FRISE_CAPTURES) {
    const { ouvrir, creer, jouer } = require('./helpers/carriere-monde.cjs');
    const jeu = ouvrir({ testVm: true, hebdomadaire: true, rapide: true, seed: Number(env.CD_GODOT_SEED) });
    try {
      const modele = jouer(jeu, creer(jeu, 0), 14);
      env.CD_FRISE_MODELE = path.join(profile, 'mi-saison.json');
      fs.writeFileSync(env.CD_FRISE_MODELE, JSON.stringify(modele));
    } finally { jeu.fermer(); }
    // Semaine de coupe d'Europe (Toulouse, club 0) : on joue jusqu'à ce que le prochain match soit celui de la coupe.
    const coupe = ouvrir({ testVm: true, hebdomadaire: true, rapide: true, seed: Number(env.CD_GODOT_SEED) });
    try {
      let modele = creer(coupe, 0);
      for (let k = 0; k < 14 && modele.frise.prochain?.enLigue !== false; k++) modele = jouer(coupe, modele, 1);
      assert.equal(modele.frise.prochain?.enLigue, false, 'prochain match de coupe atteint');
      env.CD_FRISE_MODELE_COUPE = path.join(profile, 'coupe.json');
      fs.writeFileSync(env.CD_FRISE_MODELE_COUPE, JSON.stringify(modele));
    } finally { coupe.fermer(); }
    // Ligue à 30 journées (club 29), 22 jouées, un nul : la frise est reconstruite par le même module sur un calendrier
    // dont un match joué est ramené à l'égalité (la pastille N n'a pas toujours un nul réel à montrer).
    const tard = ouvrir({ testVm: true, hebdomadaire: true, rapide: true, seed: Number(env.CD_GODOT_SEED) });
    try {
      const modele = jouer(tard, creer(tard, 29), 22);
      const own = modele.club.id;
      const joue = modele.calendar.filter(f => f.played && (f.home.id === own || f.away.id === own)).sort((a, b) => a.date < b.date ? -1 : 1)[3];
      joue.score = [joue.score[0], joue.score[0]];
      modele.frise = require('../native/engine/frise-saison.cjs').build(modele);
      assert.ok(modele.frise.journees.some(j => j.etat === 'N'), 'un nul dans la frise');
      env.CD_FRISE_MODELE_TARD = path.join(profile, 'fin-de-saison.json');
      fs.writeFileSync(env.CD_FRISE_MODELE_TARD, JSON.stringify(modele));
    } finally { tard.fermer(); }
  }
  const argv = ['--audio-driver', 'Dummy', '--max-fps', '120', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'godot-frise-saison.gd')];
  if (!process.env.CD_FRISE_CAPTURES) argv.unshift('--headless');
  const result = spawnSync(process.env.CD_GODOT_EXECUTABLE, argv, { env, encoding: 'utf8', windowsHide: true, timeout: 900000 });
  const output = (result.stdout || '') + (result.stderr || '');
  fs.writeFileSync(path.join(profile, 'godot.log'), output);
  console.log(output.trim().split('\n').filter(l => /FRISE|FAIL|ERROR/.test(l)).join('\n'));
  if (result.error) throw result.error;
  assert.equal(result.status, 0, output.slice(-6000));
  assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error|ERROR:/);
});
