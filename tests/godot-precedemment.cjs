'use strict';
// Ligne « Précédemment » du Bureau dans le vrai Godot : voir godot-precedemment.gd.
// Vrai moteur : un match joué puis sauvegardé ; le vrai Godot rouvre ce profil (reprise), vérifie la ligne, un snapshot,
// puis qu'elle part dès qu'on avance. Un second processus ouvre une carrière neuve : rien. CD_PREC_CAPTURES=<dossier> : captures sous affichage réel.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');

test('Précédemment : ligne du Bureau, 1280×720, 1920×1080 et 2560×1440', { skip: !process.env.CD_GODOT_EXECUTABLE && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent' }, () => {
  const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-prec-'));
  const env = { ...process.env, CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_SEED: process.env.CD_GODOT_SEED || '7', CD_GODOT_SELF_TEST: '0', CD_GODOT_DATA_DIR: profile };
  const { ouvrir, creer, jusquAuMatch, jouerLeMatch, jusquALaSemaineSuivante } = require('./helpers/carriere-monde.cjs');
  // Vrai moteur, cadence réelle du jeu (journées) : un match joué et SAUVEGARDÉ, la semaine pas close. Le Godot de la phase
  // « recharger » rouvre ce profil comme le ferait le joueur à la reprise.
  const P = require('../native/engine/precedemment.cjs');
  let avant = null;
  const jeu = ouvrir({ dataDir: profile, mandatoryPress: false, seed: Number(env.CD_GODOT_SEED) });
  try {
    let modele = jouerLeMatch(jeu, jusquAuMatch(jeu, creer(jeu, 29)));
    modele = jeu.call('snapshot');
    jeu.call('save');
    // Même contenu que le module lu sur le modèle, aux essais près (le moteur y ajoute ceux du match terminé pas encore classé).
    const sansEssais = c => ({ ...c, dernier: c.dernier && { ...c.dernier, essaisPour: null, essaisContre: null, essaisTexte: null } });
    assert.deepEqual(sansEssais(modele.precedemment), sansEssais(P.contenu(modele)), 'model.precedemment attaché par le moteur à chaque réponse');
    const d = modele.precedemment.dernier;
    assert.ok(d, 'un match joué : le moteur donne le dernier résultat');
    const enCours = modele.calendar.filter(f => f.played && (f.home.id === 29 || f.away.id === 29)).at(-1);
    assert.equal(d.date, enCours.date, 'le dernier résultat est le match réellement joué (calendrier), pas un match de la semaine d\'avant');
    assert.doesNotMatch(JSON.stringify(d), /"(semi|final|league|pool)"/, 'aucun identifiant brut');
    env.CD_PREC_ATTENDU = JSON.stringify({ adversaire: d.adversaire, score: d.score, issue: d.issue, competition: d.competition, date: modele.meta.calendarToday });
    // Un second match joué plus tard : contenu différent (la ligne doit alors disparaître au lieu de se mettre à jour).
    assert.match(d.essaisTexte || '', /^\d+ essais? à \d+$/, 'semaine pas close : les essais du match joué sont déjà là');
    env.CD_PREC_ESSAIS = d.essaisTexte;
    avant = { score: d.score, essais: d.essaisTexte };
  } finally { jeu.fermer(); }
  // Même carrière (même graine), la semaine CLOSE : mêmes essais, même score (avant et après clôture).
  const autre = ouvrir({ mandatoryPress: false, seed: Number(env.CD_GODOT_SEED) });
  try {
    let modele = jouerLeMatch(autre, jusquAuMatch(autre, creer(autre, 29)));
    modele = jusquALaSemaineSuivante(autre, modele);
    const d = modele.precedemment.dernier;
    assert.deepEqual({ score: d.score, essais: d.essaisTexte }, avant, 'avant et après la clôture de la semaine : mêmes essais et même score');
  } finally { autre.fermer(); }
  const lancer = phase => {
    const argv = ['--audio-driver', 'Dummy', '--max-fps', '120', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'godot-precedemment.gd')];
    if (!process.env.CD_PREC_CAPTURES) argv.unshift('--headless');
    const result = spawnSync(process.env.CD_GODOT_EXECUTABLE, argv, { env: { ...env, CD_PREC_PHASE: phase, ...(phase === 'neuve' ? { CD_GODOT_DATA_DIR: fs.mkdtempSync(path.join(os.tmpdir(), 'cd-prec-neuve-')) } : {}) }, encoding: 'utf8', windowsHide: true, timeout: 900000 });
    const output = (result.stdout || '') + (result.stderr || '');
    console.log(output.trim().split('\n').filter(l => /PRECEDEMMENT|FAIL|ERROR/.test(l)).join('\n'));
    if (result.error) throw result.error;
    assert.equal(result.status, 0, phase + ' : ' + output.slice(-6000));
    assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error|ERROR:/);
  };
  lancer('recharger');
  lancer('neuve');
});
