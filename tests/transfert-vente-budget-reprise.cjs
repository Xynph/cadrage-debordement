'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

test('La vente rouverte restitue le crédit réel et les soldes au jour de l’accord', () => {
  const dataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-vente-budget-reprise-'));
  const demarrer = () => ouvrir({ dataDir, testVm: true, hebdomadaire: true });
  const accord = m => m.clubLife.affairesTransferts.affaires.find(a => a.id === 'v:budget-reprise').accord;
  let jeu = demarrer();
  try {
    creer(jeu);
    jeu.bridge.vm.run(`(() => {
      const joueur = club().players.find(p => !venteRaisonListe(p) && !venteGarde(p));
      const acheteur = S.clubs.find(c => c.id !== S.club && calIASuivante(c).places > 0);
      acheteur.cash = Math.max(acheteur.cash, 3e6);
      S.budgetTransferts.enveloppe = Math.min(S.budgetTransferts.enveloppe, 500000);
      const fee = calIndemnite(joueur, 50000);
      S.economy.offers.push({ id: 'budget-reprise', playerId: joueur.id, buyer: acheteur.id, fee, expires: S.economy.week + 1 });
    })()`);
    const avant = jeu.call('save').finance.transferBudget.disponible;
    const signe = jeu.call('sale_answer', { offerId: 'budget-reprise', action: 'accept', confirmed: true });
    const rendu = signe.meta.saleAnswer.budgetReturn;
    const apres = signe.finance.transferBudget.disponible;
    assert.ok(rendu > 0, 'la vente crédite réellement l’enveloppe');
    assert.equal(apres - avant, rendu);
    jeu.bridge.vm.run('S.budgetTransferts.depense += 1000');
    jeu.call('save');
    jeu.fermer();
    jeu = demarrer();
    const modele = jeu.call('snapshot');
    assert.equal(modele.finance.transferBudget.disponible, apres - 1000);
    const reprise = accord(modele);
    assert.equal(reprise.budgetRendu, rendu, 'le crédit figure toujours dans l’accord, après redémarrage');
    assert.equal(reprise.budgetAvant, avant);
    assert.equal(reprise.budgetApres, apres);
    // Ancien historique : le crédit existe encore dans le mouvement en attente, le solde d’avant a été perdu.
    jeu.bridge.vm.run("const venteHistorique = S.affairesTransferts.affaires['v:budget-reprise'].accord; delete venteHistorique.budgetRendu; delete venteHistorique.budgetAvant;");
    jeu.call('save');
    jeu.fermer();
    jeu = demarrer();
    const ancienne = accord(jeu.call('snapshot'));
    assert.equal(ancienne.budgetRendu, rendu);
    assert.equal(ancienne.budgetApres, apres);
    assert.equal(ancienne.budgetAvant, undefined);
  } finally {
    jeu.fermer();
    fs.rmSync(dataDir, { recursive: true, force: true });
  }
});
