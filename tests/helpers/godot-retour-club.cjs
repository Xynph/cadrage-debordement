'use strict';
// Retour en club du sélectionneur seul : Godot réel + moteur réel (captures « retour-club »). La saison du club est jouée vite par le
// moteur (reprise rapide), la carrière exportée, importée dans Godot ; « Sélection seule », écran Carrière, candidature, offre acceptée.
// Deux tranches (tests/godot-retour-club-1.cjs, -2.cjs) jouent ensemble tous les contrôles de l'ancien tests/godot-retour-club.cjs (une seule
// suite de ~660 s en local, coupée à sa limite de 900 s sur un runner lent, run 50107113779) ; chacune relance le jeu sur la même carrière :
//   tranche 1 : écran Carrière (postes de club) en 1920×1080 et 1280×720 ;
//   tranche 2 : candidature, offre, fenêtre « Prise de poste », offre acceptée.
// Fin de saison du club : celle des essais selection-retour-club* (club 102, graine 4242, même séquence), lue dans le cache de
// tests/helpers/fin-de-saison-retour-club.cjs (CD_RETOUR_CLUB_DIR ; en CI, cache GitHub restauré dans le job Godot) ; absente du cache,
// la saison est jouée ici comme avant (~8 min), sans rien relâcher.
// Sortie : CD_RETOUR_CLUB_OUTPUT=<dossier> ; CD_RETOUR_CLUB_SAVE=<export déjà en « sélection seule »> (sinon générée ici).
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const racine = path.resolve(__dirname, '../..');
const TITRES = {
  1: 'Retour en club (1/2) : écran Carrière du sélectionneur seul, postes de club en 1080p et 720p',
  2: 'Retour en club (2/2) : candidature, offre et prise de poste du sélectionneur seul',
};

// Fin de la saison du club (export) : cache partagé avec les essais selection-retour-club*, sinon saison jouée ici.
function finDeSaisonClub() {
  try { return require('./fin-de-saison-retour-club.cjs').lire('club'); } catch { /* absente du cache : saison jouée ci-dessous */ }
  const { ouvrirSaison, jouerSaison } = require('./carriere-reprise.cjs');
  const rapide = ouvrirSaison({ graine: 4242, saison: 1, carriere: { mode: 'world-champ', club: 102, start: 'premiers-clubs' } });
  try { jouerSaison(rapide.jeu, rapide.model); return rapide.jeu.call('export').meta.exportText; } finally { rapide.jeu.fermer(); }
}

function lancer(numero, godot) {
  assert.ok(TITRES[numero], 'tranche inconnue : ' + numero);
  test(TITRES[numero], { skip: !godot ? 'SDK Godot requis' : false, timeout: 3600000 }, () => {
    const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-retour-club-'));
    try {
      let sauvegarde = process.env.CD_RETOUR_CLUB_SAVE;
      if (!sauvegarde) {
        const texte = finDeSaisonClub();
        // Départ de club : poste libre pris par le moteur d'essai (l'écran ne le propose que sur offre reçue), carrière exportée dans cet état.
        const M = require('./carriere-monde.cjs');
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
      const r = spawnSync(godot, [...affichage, '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, '../godot-retour-club.gd')], {
        cwd: racine, encoding: 'utf8', timeout: 1800000,
        env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil, CD_RETOUR_CLUB_SAVE: path.resolve(sauvegarde), CD_RETOUR_CLUB_OUTPUT: sortie ? path.resolve(sortie) : '', CD_RETOUR_CLUB_TRANCHE: String(numero) },
      });
      const journal = (r.stdout || '') + (r.stderr || '');
      if (r.error) throw new Error(r.error.message + '\n' + journal.slice(-4000));
      assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-4000));
      const ligne = journal.split('\n').find(l => l.startsWith('RETOUR_CLUB '));
      assert.ok(ligne, 'rapport Godot\n' + journal.slice(-4000));
      const bilan = JSON.parse(ligne.slice('RETOUR_CLUB '.length));
      console.log('RETOUR_CLUB_CONTROLES tranche=' + numero + ' controles=' + bilan.checks);
      assert.deepEqual(bilan.failures, [], journal.slice(-3000));
      assert.equal(r.status, 0, journal.slice(-3000));
    } finally { fs.rmSync(profil, { recursive: true, force: true }); }
  });
}
module.exports = { lancer };
