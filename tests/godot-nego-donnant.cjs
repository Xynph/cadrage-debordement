'use strict';
// Négociation salariale « donnant-donnant » (maquette B, 10/12/2026) dans le vrai jeu : prolongation (échange, question,
// signature, clauses sur le contrat) et joueur libre (rupture), à 1280, 1920 et 2560. Captures en affichage graphique :
// CD_NEGO_DONNANT_GRAPHICS=1 CD_NEGO_DONNANT_OUTPUT=<dossier>.
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const racine = path.resolve(__dirname, '..');

// Prépare un profil avec le vrai moteur, puis joue le scénario `.gd` dans le jeu.
function jouer(preparer, extra) {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-nego-donnant-ecran-'));
  try {
    const jeu = M.ouvrir({ dataDir: profil, mandatoryPress: false, testVm: true, memoDomains: false });
    let choix;
    try { choix = preparer(jeu); jeu.call('save'); } finally { jeu.fermer(); }
    const sortie = process.env.CD_NEGO_DONNANT_OUTPUT || fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-nego-donnant-captures-'));
    fs.mkdirSync(sortie, { recursive: true });
    const graphique = process.env.CD_NEGO_DONNANT_GRAPHICS === '1';
    const fenetre = process.platform === 'win32' ? ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--display-driver', 'x11', '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'];
    const args = [...(graphique ? fenetre : ['--headless']), '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-nego-donnant.gd')];
    const commande = graphique && process.platform !== 'win32' && !process.env.DISPLAY ? 'xvfb-run' : godot;
    const complet = commande === 'xvfb-run' ? ['-a', '-s', '-screen 0 2560x1440x24', godot, ...args] : args;
    // Sortie dans un fichier : elle reste lisible si le jeu se fige.
    const trace = path.join(profil, 'godot.log');
    const flux = fs.openSync(process.env.CD_NEGO_DONNANT_TRACE || trace, 'w');
    const r = spawnSync(commande, complet, { cwd: racine, stdio: ['ignore', flux, flux], windowsHide: true, timeout: 600000,
      env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil,
        CD_NEGO_DONNANT_OUTPUT: sortie, ...choix, ...extra } });
    fs.closeSync(flux);
    const journal = fs.readFileSync(process.env.CD_NEGO_DONNANT_TRACE || trace, 'utf8');
    if (r.error) throw Error(r.error.message + ' : ' + journal.slice(-3000));
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-4000));
    const ligne = journal.split('\n').find(l => l.startsWith('NEGO_DONNANT '));
    assert.ok(ligne, 'rapport Godot : ' + journal.slice(-3000));
    const rapport = JSON.parse(ligne.slice('NEGO_DONNANT '.length));
    console.log('Négociation donnant-donnant (Godot) : ' + rapport.controls + ' contrôles');
    assert.deepEqual(rapport.failures.slice(0, 40), []);
    assert.equal(r.status, 0, journal.slice(-3000));
    console.log('Captures : ' + sortie);
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
}
const options = { skip: !godot && 'SDK Godot requis', timeout: 1200000 };

test('Négociation donnant-donnant : prolongation signée et joueur libre rompu dans le vrai jeu', options, () => {
  jouer(jeu => {
    const model = M.creer(jeu, 29);
    assert.equal(model.clubLife.negoDonnant.available, true);
    const p = model.squad.filter(x => x.renewal?.available).sort((a, b) => b.salary - a.salary)[0];
    const libre = model.market.filter(x => x.available && x.agent).sort((a, b) => b.salary - a.salary)[0];
    assert.ok(p && libre, 'un cadre à prolonger et un joueur libre');
    // Fiche : une valeur que la vente ne peut pas atteindre, un joueur en fin de contrat.
    const vente = model.squad.filter(x => x.prixVente?.prix > 0).sort((a, b) => b.sale.value - b.prixVente.prix - (a.sale.value - a.prixVente.prix))[0];
    const fini = model.squad.find(x => x.prixVente?.prix === 0 && !x.preContract);
    assert.ok(vente && fini, 'un prix de vente plafonné et un joueur invendable');
    return { CD_NEGO_DONNANT_VENTE: vente.id, CD_NEGO_DONNANT_FINI: fini.id, CD_NEGO_DONNANT_PROLONGE: p.id, CD_NEGO_DONNANT_LIBRE: libre.id };
  }, {});
});
