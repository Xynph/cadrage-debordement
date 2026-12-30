'use strict';
// Été de la montée du club du manager (30/12/2026) dans le vrai jeu : courrier, date de fin au Recrutement et au marché entre clubs,
// offre avec arrivée immédiate, achats confiés au directeur sportif ; 1280×720 et 1920×1080. Captures en affichage graphique :
// CD_PROMU_GRAPHICS=1 CD_PROMU_OUTPUT=<dossier>.
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const { preparerFin } = require('./helpers/fin-de-saison-monde.cjs');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;

test('Fenêtre d’achat du promu : courrier, Recrutement, marché, offre, responsabilités', { skip: !godot && 'SDK Godot requis', timeout: 1200000 }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-fenetre-promu-'));
  try {
    const jeu = M.ouvrir({ dataDir: profil, mandatoryPress: false, testVm: true, internationalCareer: false, achatsPromu: true, mutationsPromus: true, salairesCredibles: true, budgetSalaires: true, reglesOfficielles: true });
    let attendu;
    try {
      jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 14, start: 'premiers-clubs', detailedLeagues: [] }));
      jeu.bridge.vm.run('CDPreseason.open(S);CDReprise.handover(S)');
      preparerFin(jeu, { premierClub: 14 });
      jeu.bridge.vm.run('save()'); jeu.regler(jeu.call('snapshot'));
      jeu.regler(jeu.regler(jeu.call('next_season', { confirmed: true })));
      const m = jeu.regler(jeu.call('save')), w = m.clubLife.interclubMarket, c = w.candidates.filter(x => x.available && x.fee > 50000).sort((a, b) => b.fee - a.fee || (a.id < b.id ? -1 : 1))[0];
      attendu = { date: w.window.promoted.shortLabel, jusqua: w.window.promoted.untilLabel, mail: m.clubLife.clubMail.mails.find(x => x.type === 'fenetre_promu').id, joueur: c.id, vendeur: c.clubId };
    } finally { jeu.fermer(); }
    const sortie = process.env.CD_PROMU_OUTPUT || path.join(profil, 'captures');
    fs.mkdirSync(sortie, { recursive: true });
    const graphique = process.env.CD_PROMU_GRAPHICS === '1', windows = process.platform === 'win32';
    const fenetre = [...(windows ? [] : ['--display-driver', 'x11']), '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'];
    const args = [...(graphique ? fenetre : ['--headless']), '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-fenetre-promu.gd')];
    const xvfb = graphique && !windows && !process.env.DISPLAY;
    const r = spawnSync(xvfb ? 'xvfb-run' : godot, xvfb ? ['-a', '-s', '-screen 0 1920x1080x24', godot, ...args] : args, { cwd: path.resolve(__dirname, '..'), encoding: 'utf8', maxBuffer: 1 << 26, windowsHide: true, timeout: 600000,
      env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil, CD_PROMU_OUTPUT: sortie, CD_PROMU_ATTENDU: JSON.stringify(attendu) } });
    const journal = (r.stdout || '') + (r.stderr || '');
    if (r.error) throw Error(r.error.message + ' : ' + journal.slice(-3000));
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-4000));
    const ligne = journal.split('\n').find(l => l.startsWith('FENETRE_PROMU '));
    assert.ok(ligne, 'rapport Godot : ' + journal.slice(-3000));
    const rapport = JSON.parse(ligne.slice('FENETRE_PROMU '.length));
    console.log('Fenêtre du promu (Godot) : ' + rapport.controls + ' contrôles\n' + rapport.textes.join('\n'));
    assert.deepEqual(rapport.failures, []);
    assert.equal(r.status, 0, journal.slice(-3000));
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
