'use strict';
// Sept gênes d'affichage de gestion (nuit du 10/12) : bouton « Bilan de la recrue » hors du récapitulatif d'un joueur
// libre, club entier à côté de l'agent, effets des phases arrêtées en mots entiers, « 0/1 sélection », adversaire
// entier au calendrier d'entraînement, « McCulloch », titres du Suivi des jeunes sans numéro.
// Godot réel + worker réel, carrière Monde jetable. Captures : CD_NUIT10_CAPTURES=<dossier> (1920 et 1280).
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const racine = path.resolve(__dirname, '..');
const captures = process.env.CD_NUIT10_CAPTURES || '';

test('Gestion : sept gênes d’affichage corrigées', { skip: !godot && 'SDK Godot requis' }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-nuit10-gestion-'));
  try {
    // Un joueur libre signé par le vrai moteur : l'écran « Accord conclu » à huit rangées.
    let affaire;
    const jeu = M.ouvrir({ dataDir: profil, mandatoryPress: false, testVm: true });
    try {
      const m = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'veille' }));
      const candidat = m.market.find(p => {
        const rep = jeu.brut('affaire_devis_contrat', { playerId: p.id });
        return rep.ok && !rep.model.meta.devis.refus.length;
      });
      assert.ok(candidat, 'recrue libre du marché');
      const devis = jeu.call('affaire_devis_contrat', { playerId: candidat.id }).meta.devis;
      const offre = jeu.call('affaire_contrat', { playerId: candidat.id, ...devis.agent.demande }).meta.affaire;
      affaire = jeu.call('affaire_signer', { id: offre.id }).meta.affaire;
      jeu.call('save');
    } finally { jeu.fermer(); }
    for (const taille of captures ? ['1920x1080', '1280x720'] : ['1920x1080']) {
      const affichage = captures ? ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', taille] : ['--headless'];
      const r = spawnSync(godot, [...affichage, '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-nuit10-gestion.gd')], {
        cwd: racine, encoding: 'utf8', timeout: 200000, windowsHide: true,
        env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil, CD_NUIT10_TAILLE: taille, CD_NUIT10_AFFAIRE: affaire.id, CD_NUIT10_CAPTURES: captures ? path.resolve(captures) : '' },
      });
      const journal = (r.stdout || '') + (r.stderr || '');
      if (r.error) throw new Error(r.error.message + '\n' + journal.slice(-5000));
      assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-5000));
      const ligne = journal.split('\n').find(l => l.startsWith('NUIT10_GESTION '));
      assert.ok(ligne, 'rapport Godot\n' + journal.slice(-5000));
      const rapport = JSON.parse(ligne.slice('NUIT10_GESTION '.length));
      console.log(taille + ' · ' + ligne.trim());
      assert.deepEqual(rapport.failures, [], journal.slice(-3000));
      assert.equal(r.status, 0, journal.slice(-3000));
    }
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
