'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

// Bascule d'un journal écrit avant le lot (ancienne clôture) : un pré-contrat d'arrivée tombe, la prime est remboursée en
// caisse comme l'ancien moteur, mais l'enveloppe des transferts n'est pas touchée (l'ancien moteur ne la créditait pas).
test('Monde : rejeu d’une ancienne bascule, prime de pré-contrat tombé remboursée sans toucher l’enveloppe', () => {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true });
  try {
    creer(jeu);
    const vm = jeu.bridge.vm;
    const lire = source => JSON.parse(vm.run('JSON.stringify(' + source + ')'));
    // Le joueur visé refuserait ce club (vedettes-petits-clubs.cjs) ; hors sujet, neutralisé.
    vm.run("vedetteRefus = () => ''");
    const offre = lire(`(() => {
      club().cash = 10e6;
      budgetTransfertsEtat(true).enveloppe = 5e6;
      S.round += 25;
      const vendeur = S.clubs.find(c => c.id !== S.club && c.players.some(p => p.contractEnd === S.season && careerContractYears(p) >= 2));
      const joueur = vendeur.players.find(p => p.contractEnd === S.season && careerContractYears(p) >= 2);
      const devis = calPreContratDevis(vendeur, joueur);
      if (!devis.available) throw Error(devis.reason);
      return { playerId: joueur.id, sellerId: vendeur.id, salary: devis.salary, years: 1, confirmed: true };
    })()`);
    const { premium } = lire(`preContratProposer(${JSON.stringify(offre)}).preContract`);
    assert.ok(premium > 0);
    vm.run(`S.clubs[${offre.sellerId}].players.find(p => p.id === ${JSON.stringify(offre.playerId)}).contractEnd++`);
    const enveloppe = lire('S.budgetTransferts');
    vm.run('globalThis.nativeRejeuAncienneCloture = true');
    try { vm.run('settleContracts()'); } finally { vm.run('globalThis.nativeRejeuAncienneCloture = false'); }
    assert.equal(lire('S.calendrierMutations.preContrats[0].etat'), 'tombe');
    assert.deepEqual(lire("S.ledger.filter(l => l.title.startsWith('Prime de pré-contrat remboursée : ')).map(l => l.amount)"), [premium]);
    assert.deepEqual(lire('S.budgetTransferts'), enveloppe, 'ancienne clôture : l’enveloppe reste celle de l’ancien moteur');
  } finally { jeu.fermer(); }
});
