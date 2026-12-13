'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

test('Pré-contrat annulé à la bascule : remboursement unique en caisse et dans la nouvelle enveloppe', () => {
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
    const avant = lire('({ cash: club().cash, engage: S.budgetTransferts.depense })');
    const { premium } = lire(`preContratProposer(${JSON.stringify(offre)}).preContract`);
    assert.ok(premium > 0);
    assert.deepEqual(lire('({ cash: club().cash, engage: S.budgetTransferts.depense })'),
      { cash: avant.cash - premium, engage: avant.engage + premium });
    vm.run(`S.clubs[${offre.sellerId}].players.find(p => p.id === ${JSON.stringify(offre.playerId)}).contractEnd++`);
    vm.run('settleContracts()');
    assert.equal(lire('S.calendrierMutations.preContrats[0].etat'), 'tombe');
    const remboursements = () => lire("S.ledger.filter(l => l.title.startsWith('Prime de pré-contrat remboursée : ')).map(l => l.amount)");
    assert.deepEqual(remboursements(), [premium]);
    const nouvelleEnveloppe = lire('(() => { S.season++; return budgetTransfertsNeuf(); })()');
    assert.equal(nouvelleEnveloppe.reconstitue, premium, 'la prime revient dans le budget de la nouvelle saison');
    assert.equal(nouvelleEnveloppe.depense, 0);
    vm.run('S.season--; settleContracts()');
    assert.deepEqual(remboursements(), [premium], 'une seconde exécution ne rembourse pas deux fois');
    assert.equal(lire('S.budgetTransferts.aNouvelleSaison'), premium);
  } finally { jeu.fermer(); }
});
