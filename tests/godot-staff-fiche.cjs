'use strict';
// Fiche d'un membre du staff, construite comme la fiche joueur, dans le vrai jeu. Captures en affichage graphique :
// CD_STAFF_FICHE_GRAPHICS=1 CD_STAFF_FICHE_OUTPUT=<dossier>.
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const racine = path.resolve(__dirname, '..');

test('Fiche du staff : mêmes pièces que la fiche joueur, trois tailles sans défilement', { skip: !godot && 'SDK Godot requis', timeout: 900000 }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-staff-fiche-'));
  try {
    const jeu = M.ouvrir({ dataDir: profil, mandatoryPress: false, testVm: true });
    let membre, candidat, mentor, medecin;
    try {
      let model = M.creer(jeu, 29);
      assert.equal(model.clubLife.conversationsStaff.echanges, undefined, 'aucun entretien : clé absente');
      // Un entretien mené jusqu'au bout avec le préparateur : il apparaît dans les échanges de sa fiche.
      const sujet = model.clubLife.conversationsStaff.discussions.find(d => d.role === 'preparateur');
      assert.ok(sujet, 'un préparateur à recevoir');
      membre = sujet.staffId;
      const contexte = () => model.clubLife.conversationsStaff.context;
      model = jeu.call('conversation_staff_ouvrir', { context: contexte(), staffId: membre, sujet: sujet.sujet });
      for (let i = 0; i < 8; i++) {
        const c = model.clubLife.conversationsStaff.courante;
        if (!c || c.fini) break;
        const phrase = c.phrases.find(p => p.conseil) || c.phrases[c.phrases.length - 1];
        model = jeu.call('conversation_staff_dire', { context: contexte(), id: c.id, phrase: phrase.id });
      }
      const echanges = model.clubLife.conversationsStaff.echanges;
      assert.equal(echanges.length, 1, 'un entretien terminé projeté');
      assert.equal(echanges[0].staffId, membre);
      model = jeu.call('staff_mentoring_enable', { confirmed: true, context: model.clubLife.staffMentoring.context });
      candidat = model.clubLife.staffCareer.candidates[0].id;
      mentor = model.clubLife.staffMentoring.mentors[0].id;
      medecin = model.clubLife.conversationsStaff.discussions.find(d => d.role === 'medical').staffId;
      jeu.call('save');
    } finally { jeu.fermer(); }
    const sortie = process.env.CD_STAFF_FICHE_OUTPUT || fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-staff-fiche-captures-'));
    fs.mkdirSync(sortie, { recursive: true });
    const graphique = process.env.CD_STAFF_FICHE_GRAPHICS === '1';
    const fenetre = process.platform === 'win32' ? ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--display-driver', 'x11', '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'];
    const args = [...(graphique ? fenetre : ['--headless']), '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-staff-fiche.gd')];
    const commande = graphique && process.platform !== 'win32' && !process.env.DISPLAY ? 'xvfb-run' : godot;
    const complet = commande === 'xvfb-run' ? ['-a', '-s', '-screen 0 2560x1440x24', godot, ...args] : args;
    const trace = path.join(profil, 'godot.log');
    const flux = fs.openSync(trace, 'w');
    const r = spawnSync(commande, complet, { cwd: racine, stdio: ['ignore', flux, flux], windowsHide: true, timeout: 600000,
      env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil,
        CD_STAFF_FICHE_OUTPUT: sortie, CD_STAFF_FICHE_MEMBRE: membre, CD_STAFF_FICHE_CANDIDAT: candidat, CD_STAFF_FICHE_MENTOR: mentor, CD_STAFF_FICHE_MEDECIN: medecin } });
    fs.closeSync(flux);
    const journal = fs.readFileSync(trace, 'utf8');
    if (r.error) throw Error(r.error.message + ' : ' + journal.slice(-3000));
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-4000));
    const ligne = journal.split('\n').find(l => l.startsWith('STAFF_FICHE '));
    assert.ok(ligne, 'rapport Godot : ' + journal.slice(-3000));
    const rapport = JSON.parse(ligne.slice('STAFF_FICHE '.length));
    console.log('Fiche du staff (Godot) : ' + rapport.controls + ' contrôles');
    assert.deepEqual(rapport.failures.slice(0, 40), []);
    assert.equal(r.status, 0, journal.slice(-3000));
    console.log('Captures : ' + sortie);
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
