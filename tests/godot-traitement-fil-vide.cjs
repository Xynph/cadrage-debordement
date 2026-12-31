'use strict';
// Fenêtre TRAITEMENT (maquette B) au début d'une carrière Monde : colonne « CE QUI SE PASSE » jamais vide, courriers du
// jour de départ et de l'arrêt dans le fil, amicaux sur les pastilles, rien de coupé (tests/godot-traitement-fil-vide.gd).
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');

const godot = process.env.CD_GODOT_EXECUTABLE;

test('Fenêtre Traitement : fil vide rempli, courriers du départ et de l\'arrêt, amicaux', { skip: !godot && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent', timeout: 600000 }, () => {
  const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-traitement-fil-vide-'));
  try {
    const result = spawnSync(godot, ['--headless', '--audio-driver', 'Dummy', '--max-fps', '120', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'godot-traitement-fil-vide.gd')], {
      env: { ...process.env, CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_DATA_DIR: profile }, encoding: 'utf8', windowsHide: true, timeout: 480000,
    });
    const output = (result.stdout || '') + (result.stderr || '');
    console.log(output.trim().split('\n').filter(l => /contrôles|FAIL|ERROR/.test(l)).join('\n'));
    if (result.error) throw result.error;
    assert.equal(result.status, 0, output.slice(-6000));
    assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error/);
    assert.match(output, /Fil vide Traitement Godot · \d+ contrôles réussis/);
  } finally { fs.rmSync(profile, { recursive: true, force: true }); }
});

// Une séance faite dit ce qu'elle a donné (bilan-seance.cjs, décision de Léo du 30/12/2026), à la place de « Séance terminée ».
// Vraie carrière Monde menée jusqu'à une semaine où un joueur a progressé. Captures : CD_BILAN_CAPTURES=<dossier>.
const M = require('./helpers/carriere-monde.cjs');
test('fil de Continuer : bilan des séances', { skip: !godot && 'SDK Godot requis', timeout: 900000 }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-bilan-'));
  try {
    const jeu = M.ouvrir({ dataDir: profil, mandatoryPress: false, seed: 7 });
    let m = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'veille' }));
    const progres = x => (x.calendarPlanning?.sessions || []).filter(s => s.bilan && Date.parse(x.meta.calendarToday) - Date.parse(s.date) <= 6 * 864e5);
    for (let k = 0; k < 9; k++) {
      m = M.jusquAuMatch(jeu, m);
      if (progres(m).length) break;
      m = M.jusquALaSemaineSuivante(jeu, M.jouerLeMatch(jeu, m));
    }
    const dits = progres(m).map(s => s.date + ' ' + s.label + ' : ' + s.bilan);
    assert.ok(dits.length, 'aucun progrès en neuf matchs');
    console.log('Bilans (moteur) : ' + dits.join(' | '));
    jeu.call('save'); jeu.fermer();
    const sortie = process.env.CD_BILAN_CAPTURES || '', graphique = !!sortie;
    if (graphique) fs.mkdirSync(sortie, { recursive: true });
    const args = [...(graphique ? ['--display-driver', 'x11', '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--headless']), '--audio-driver', 'Dummy', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'godot-bilan-seance.gd')];
    const xvfb = graphique && !process.env.DISPLAY;
    const r = spawnSync(xvfb ? 'xvfb-run' : godot, xvfb ? ['-a', '-s', '-screen 0 2560x1440x24', godot, ...args] : args, { encoding: 'utf8', timeout: 300000, env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil } });
    const journal = (r.stdout || '') + (r.stderr || '');
    if (r.error) throw r.error;
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-3000));
    assert.match(journal, /BILAN-SEANCE \d+ contrôles, 0 échec/, journal.slice(-3000));
    console.log(journal.split('\n').filter(l => l.startsWith('BILAN-SEANCE')).join('\n'));
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
