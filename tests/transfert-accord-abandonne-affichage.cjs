'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

// Lit la garde des lignes du vrai récapitulatif. Le rendu des contrôles reste à tester dans Godot.
const ecran = fs.readFileSync(path.join(__dirname, '../native/godot/ui/immersive08/transfert_accord.gd'), 'utf8');
const construire = ecran.split('static func construire(')[1].split('\nstatic func ')[0];
function projections(statut) {
  const lignes = construire.split(/\r?\n/);
  return ['_arrivee', '_budget', '_masse', '_effectif'].filter(nom => {
    const index = lignes.findIndex(l => l.trimStart().startsWith(nom + '('));
    assert.ok(index >= 0, 'ligne du récapitulatif présente : ' + nom);
    if (!lignes[index].startsWith('\t\t')) return true;
    const garde = lignes.slice(0, index).reverse().find(l => /^\t[^\t]/.test(l));
    assert.match(garde, /^\tif (.+):$/);
    const condition = garde.match(/^\tif (.+):$/)[1];
    assert.equal(condition, 'conclu or statut == "a_traiter"');
    return statut === 'conclu' || statut === 'a_traiter';
  });
}

test('Un accord de l’ancien club garde ses termes, sans arrivée ni variations pour le nouveau club', () => {
  const jeu = ouvrir({ testVm: true, hebdomadaire: true, rapide: true });
  try {
    creer(jeu);
    const vm = jeu.bridge.vm;
    const [ouvert, ferme] = JSON.parse(vm.run(`JSON.stringify((() => {
      club().cash = 30e6;
      budgetTransfertsEtat(true).enveloppe = 8e6;
      const affaires = nativeSystems.domain('affairesTransferts');
      const cible = nativeSystems.domain('interclubMarket').project().candidates.find(p => p.available && !p.releaseReason && !p.clause && p.salary >= 3000);
      const { id } = affaires.execute('affaire_offre', { playerId: cible.id, sellerId: cible.clubId, fee: cible.fee }).affaire;
      const devis = affaires.execute('affaire_devis_contrat', { id }).devis;
      const offre = affaires.execute('affaire_contrat', { id, salaire: devis.paliers.at(-1).salaire, saisons: devis.saisons[0] }).affaire;
      if (!offre.accord) throw Error('Accord de principe attendu');
      S.club = S.clubs.find(c => c.id !== S.club && c.id !== cible.clubId).id;
      return [offre, affaires.project().affaires.find(a => a.id === id)];
    })())`));
    assert.equal(ouvert.statut, 'a_traiter');
    assert.equal(ferme.statut, 'abandonne');
    assert.deepEqual(projections(ouvert.statut), ['_arrivee', '_budget', '_masse', '_effectif']);
    assert.deepEqual(projections('conclu'), projections(ouvert.statut));
    assert.deepEqual(projections(ferme.statut), [], 'aucune arrivée, dépense ou hausse de l’effectif annoncée');
    assert.match(ecran, /if (?:engage|projection):\s*T\.pastille\([^\n]*"Payée à la signature"/);
  } finally { jeu.fermer(); }
});
