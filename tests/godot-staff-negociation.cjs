'use strict';
// Contrat du staff « fil de discussion » dans le vrai jeu. Captures en affichage graphique :
// CD_STAFF_NEGO_GRAPHICS=1 CD_STAFF_NEGO_OUTPUT=<dossier>.
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const racine = path.resolve(__dirname, '..');

test('Contrat du staff : offre contre offre, accord, prolongation et rupture dans le vrai jeu', { skip: !godot && 'SDK Godot requis', timeout: 1200000 }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-staff-nego-ecran-'));
  try {
    const jeu = M.ouvrir({ dataDir: profil, mandatoryPress: false, testVm: true });
    let embauche, prolonge;
    try {
      const model = M.creer(jeu, 29);
      const v = model.clubLife.staffNegociation;
      assert.equal(v.available, true);
      // Un exigeant d'un métier à plusieurs candidats : sa première réponse est une contre-offre.
      const libres = model.clubLife.staffCareer.candidates.filter(p => v.membres[p.id]?.demande);
      const memeMetier = p => libres.filter(q => q.role === p.role).length;
      const choisis = libres.filter(p => v.membres[p.id].temperament === 'exigeant').sort((a, b) => memeMetier(b) - memeMetier(a) || v.membres[b.id].rivaux - v.membres[a.id].rivaux || (a.id < b.id ? -1 : 1));
      assert.ok(choisis.length, 'un candidat exigeant');
      embauche = choisis[0].id;
      const equipe = model.clubLife.staffCareer.teams.find(t => t.id === model.club.id).members.filter(p => v.membres[p.id]?.renew);
      prolonge = (equipe.find(p => v.membres[p.id].temperament === 'exigeant') || equipe[0]).id;
      jeu.call('save');
    } finally { jeu.fermer(); }
    const sortie = process.env.CD_STAFF_NEGO_OUTPUT || fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-staff-nego-captures-'));
    fs.mkdirSync(sortie, { recursive: true });
    const graphique = process.env.CD_STAFF_NEGO_GRAPHICS === '1';
    const fenetre = process.platform === 'win32' ? ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--display-driver', 'x11', '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'];
    const args = [...(graphique ? fenetre : ['--headless']), '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-staff-negociation.gd')];
    const commande = graphique && process.platform !== 'win32' && !process.env.DISPLAY ? 'xvfb-run' : godot;
    const complet = commande === 'xvfb-run' ? ['-a', '-s', '-screen 0 2560x1440x24', godot, ...args] : args;
    // Sortie dans un fichier : elle reste lisible si le jeu se fige.
    const trace = path.join(profil, 'godot.log');
    const flux = fs.openSync(process.env.CD_STAFF_NEGO_TRACE || trace, 'w');
    const r = spawnSync(commande, complet, { cwd: racine, stdio: ['ignore', flux, flux], windowsHide: true, timeout: 600000,
      env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil,
        CD_STAFF_NEGO_OUTPUT: sortie, CD_STAFF_NEGO_EMBAUCHE: embauche, CD_STAFF_NEGO_PROLONGE: prolonge } });
    fs.closeSync(flux);
    const journal = fs.readFileSync(process.env.CD_STAFF_NEGO_TRACE || trace, 'utf8');
    if (r.error) throw Error(r.error.message + ' : ' + journal.slice(-3000));
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-4000));
    const ligne = journal.split('\n').find(l => l.startsWith('STAFF_NEGO '));
    assert.ok(ligne, 'rapport Godot : ' + journal.slice(-3000));
    const rapport = JSON.parse(ligne.slice('STAFF_NEGO '.length));
    console.log('Contrat du staff (Godot) : ' + rapport.controls + ' contrôles');
    assert.deepEqual(rapport.failures.slice(0, 40), []);
    assert.equal(r.status, 0, journal.slice(-3000));
    console.log('Captures : ' + sortie);
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
