'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

test('Devis Monde : le cran de prime est chiffré, évalué et contrôlé pour chaque durée', () => {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true });
  try {
    creer(jeu);
    const vm = jeu.bridge.vm;
    const { playerId, primeBase, crans, disponible } = JSON.parse(vm.run(`JSON.stringify((() => {
      const p = S.market.find(p => p.age <= 28 && careerContractYears(p) >= 3);
      const demander = askingWage;
      askingWage = (joueur, kind) => joueur.id === p.id && kind === 'recruit' ? 10000 : demander(joueur, kind);
      const { primeBase, crans } = clausesOffre(p, 'recruit');
      club().cash = 30e6;
      Object.assign(S.budgetTransferts, { enveloppe: primeBase + 70000, depense: 0, report: 0, rallonge: 0, reconstitue: 0 });
      return { playerId: p.id, primeBase, crans, disponible: budgetTransfertsVue().disponible };
    })())`));
    jeu.call('save');
    assert.equal(disponible, primeBase + 70000);
    assert.deepEqual([1, 2, 3].map(duree => crans[duree][1]), [26000, 52000, 78000]);
    const prime = duree => primeBase + crans[duree][1];
    const devisAuPrix = duree => jeu.call('affaire_devis_contrat', { playerId, prime: prime(duree) }).meta.devis;
    const references = [1, 2, 3].map(devisAuPrix);
    const choix = jeu.brut('affaire_devis_contrat', { playerId, cran: 1 });
    // L'écran d'origine utilisait le devis au prix de trois ans pour ouvrir toutes ses cases.
    const devis = choix.ok ? choix.model.meta.devis : references[2];
    const salaire = devis.paliers.findLast(p => !p.a2r).salaire;
    const tropCher = jeu.brut('affaire_contrat', { playerId, salaire, saisons: 3, prime: prime(3) });
    assert.equal(tropCher.ok, false);
    assert.match(tropCher.error, /budget de transferts/i);
    const court = jeu.call('affaire_contrat', { playerId, salaire, saisons: 1, prime: prime(1) });
    assert.equal(court.meta.affaire.propositions.n, 1);

    assert.deepEqual(devis.refus, [], 'la grille doit laisser proposer le contrat d’un an finançable');
    assert.equal(choix.ok, true, choix.error);
    assert.notDeepEqual(references[0].paliers.map(p => p.accueil[1]), references[2].paliers.map(p => p.accueil[1]),
      'la prime de trois ans fausserait effectivement l’accueil estimé pour un an');
    for (const [i, reference] of references.entries()) {
      const duree = i + 1;
      assert.equal(devis.durees[duree].prime, prime(duree));
      assert.deepEqual(devis.durees[duree].refus, reference.refus);
      assert.deepEqual(devis.paliers.map(p => p.accueil[duree]), reference.paliers.map(p => p.accueil[duree]));
    }
  } finally { jeu.fermer(); }
});
