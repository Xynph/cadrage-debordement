'use strict';
// Fil de « Continuer » : une séance faite dit ce qu'elle a donné (bilan-seance.cjs, décision de Léo du 30/12/2026), à la place
// de « Séance terminée ». Vraie carrière Monde menée jusqu'à une semaine où un joueur a progressé.
// Captures (affichage graphique) : CD_BILAN_CAPTURES=<dossier>.
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const godot = process.env.CD_GODOT_EXECUTABLE;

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
