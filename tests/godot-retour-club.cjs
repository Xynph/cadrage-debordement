'use strict';
// Retour en club du sélectionneur seul : Godot réel + moteur réel (captures « retour-club »). La saison du club est jouée vite par le
// moteur (reprise rapide), la carrière exportée, importée dans Godot ; « Sélection seule », écran Carrière, candidature, offre acceptée.
// Sortie : CD_RETOUR_CLUB_OUTPUT=<dossier> ; CD_RETOUR_CLUB_SAVE=<export> (sinon la saison est jouée ici).
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const racine = path.resolve(__dirname, '..');

test('Retour en club : écran Carrière du sélectionneur seul, candidature et offre', { skip: !godot ? 'SDK Godot requis' : false, timeout: 3600000 }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-retour-club-'));
  try {
    let sauvegarde = process.env.CD_RETOUR_CLUB_SAVE;
    if (!sauvegarde) {
      const { ouvrirSaison, jouerSaison } = require('./helpers/carriere-reprise.cjs');
      const rapide = ouvrirSaison({ graine: 4242, saison: 1, carriere: { mode: 'world-champ', club: 102, start: 'premiers-clubs' } });
      let texte;
      try { jouerSaison(rapide.jeu, rapide.model); texte = rapide.jeu.call('export').meta.exportText; } finally { rapide.jeu.fermer(); }
      // Départ de club : poste libre pris par le moteur d'essai (l'écran ne le propose que sur offre reçue), carrière exportée dans cet état.
      const M = require('./helpers/carriere-monde.cjs');
      const jeu = M.ouvrir({ seed: 4242, testVm: true });
      try {
        const model = jeu.regler(jeu.call('import', { text: texte }));
        const nation = model.international.jobs.find(j => j.status !== 'en_place').nation;
        jeu.call('national_take_job', { role: 'nation', nation, confirmed: true });
        sauvegarde = path.join(profil, 'selection-seule.json');
        fs.writeFileSync(sauvegarde, jeu.call('export').meta.exportText);
      } finally { jeu.fermer(); }
    }
    const sortie = process.env.CD_RETOUR_CLUB_OUTPUT || '';
    const affichage = sortie ? ['--display-driver', process.platform === 'win32' ? 'windows' : 'x11', '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--headless'];
    const r = spawnSync(godot, [...affichage, '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-retour-club.gd')], {
      cwd: racine, encoding: 'utf8', timeout: 1800000,
      env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil, CD_RETOUR_CLUB_SAVE: path.resolve(sauvegarde), CD_RETOUR_CLUB_OUTPUT: sortie ? path.resolve(sortie) : '' },
    });
    const journal = (r.stdout || '') + (r.stderr || '');
    if (r.error) throw new Error(r.error.message + '\n' + journal.slice(-4000));
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-4000));
    const ligne = journal.split('\n').find(l => l.startsWith('RETOUR_CLUB '));
    assert.ok(ligne, 'rapport Godot\n' + journal.slice(-4000));
    assert.deepEqual(JSON.parse(ligne.slice('RETOUR_CLUB '.length)).failures, [], journal.slice(-3000));
    assert.equal(r.status, 0, journal.slice(-3000));
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
