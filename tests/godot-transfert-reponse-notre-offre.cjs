'use strict';
// « Réponse du club » dans le vrai Godot, carrière Monde : un ancien accord (ouvert avant le plafond d'indemnité), déjà
// négocié avec l'agent, est rouvert au prix autorisé (décision A). Ses échanges gardent notre offre de salaire à l'agent
// (eur_sem) après notre offre d'indemnité : « Notre offre » doit montrer l'indemnité, jamais le salaire hebdomadaire.
// Captures 1920×1080 (ligne « Notre offre ») : CD_NOTRE_OFFRE_CAPTURES=<dossier>.
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const captures = process.env.CD_NOTRE_OFFRE_CAPTURES;
const racine = path.resolve(__dirname, '..');

test('Godot Monde : « Notre offre » d’un ancien accord rouvert montre l’indemnité, pas le salaire', { skip: !godot && 'SDK Godot requis', timeout: 900000 }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-notre-offre-'));
  try {
    const jeu = ouvrir({ dataDir: profil, testVm: true, hebdomadaire: true });
    let attendu;
    try {
      creer(jeu);
      attendu = JSON.parse(jeu.bridge.vm.run(`JSON.stringify((() => {
        club().cash = 30e6; S.budgetTransferts.enveloppe = 8e6;
        const marche = nativeSystems.domain('interclubMarket'), affaires = nativeSystems.domain('affairesTransferts');
        const cible = marche.project().candidates.find(c => c.available && !c.clause && c.age <= 25);
        const joueur = S.clubs[cible.clubId].players.find(p => p.id === cible.id);
        joueur.salary = 1000; joueur.contractEnd = S.season + 1;
        const plafond = calIndemnite(joueur, 1e9);
        const offre = affaires.execute('affaire_offre', { playerId: joueur.id, sellerId: cible.clubId, fee: plafond }).affaire;
        const contrat = affaires.execute('affaire_devis_contrat', { id: offre.id }).devis;
        const salaire = contrat.paliers.at(-1).salaire;
        affaires.execute('affaire_contrat', { id: offre.id, salaire, saisons: contrat.saisons[0] });
        const ancien = S.affairesTransferts.affaires[offre.id];
        delete ancien.acheteurId;
        ancien.accord.indemnite = ancien.indemnite = plafond + 10000;
        // Une commande quelconque écrit la réouverture au plafond dans la carrière.
        try { affaires.execute('affaire_abandonner', { id: 'inconnue' }); } catch (e) { /* refusée, après le constat */ }
        const vue = affaires.project().affaires.find(a => a.id === offre.id);
        const nous = vue.echanges.filter(e => e.de === 'nous' && e.kind === 'offre');
        return { id: offre.id, indemnite: plafond, salaire, demande: vue.club.demandeMin, unites: nous.map(e => e.unite) };
      })())`));
      jeu.call('save');
    } finally { jeu.fermer(); }
    // Le cas visé : la dernière offre de notre côté est le salaire à l'agent, l'indemnité la précède.
    assert.deepEqual(attendu.unites.slice(-2), ['eur', 'eur_sem'], 'échanges : ' + JSON.stringify(attendu));
    assert.equal(attendu.demande, attendu.indemnite, 'ancien accord rouvert au prix autorisé');
    assert.notEqual(attendu.salaire, attendu.indemnite);
    const affichage = captures ? ['--windowed', '--resolution', '1920x1080', '--rendering-method', 'gl_compatibility'] : ['--headless'];
    const r = spawnSync(godot, [...affichage, '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-transfert-reponse-notre-offre.gd')], {
      cwd: racine, encoding: 'utf8', timeout: 240000,
      env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath,
        CD_GODOT_DATA_DIR: profil, CD_NOTRE_OFFRE_ATTENDU: JSON.stringify(attendu) },
    });
    const journal = (r.stdout || '') + (r.stderr || '');
    if (r.error) throw new Error(r.error.message + '\n' + journal.slice(-5000));
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-5000));
    const ligne = journal.split('\n').find(l => l.startsWith('NOTRE OFFRE '));
    assert.ok(ligne, 'rapport Godot : ' + journal.slice(-3000));
    const rapport = JSON.parse(ligne.slice('NOTRE OFFRE '.length));
    console.log('« Notre offre » (Godot) : ' + JSON.stringify(rapport) + ' · moteur : ' + JSON.stringify(attendu));
    assert.equal(rapport.affiche, rapport.indemnite, '« Notre offre » affiche l’indemnité (salaire : ' + rapport.salaire + ')');
    assert.notEqual(rapport.affiche, rapport.salaire);
    assert.deepEqual(rapport.failures, []);
    assert.equal(r.status, 0, journal.slice(-3000));
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
