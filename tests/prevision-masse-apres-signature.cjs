'use strict';
// Recette libres et finances (15/12/2026) : une signature recalcule tout de suite la masse salariale annuelle et la marge
// sous le plafond de la prévision de saison (Finances), pas seulement à la clôture de la semaine.
// Carrière Monde, Castres (club 9, plafond salarial de ligue).
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

test('Signature d’un libre : masse annuelle et marge sous le plafond suivent l’effectif', () => {
  const jeu = ouvrir({ testVm: true, hebdomadaire: true });
  try {
    const avant = creer(jeu, 9);
    const budget = m => m.clubLife.clubStrategy.finance.budget;
    const masse = m => m.squad.reduce((n, p) => n + p.salary, 0);
    assert.equal(budget(avant).masseSalariale, masse(avant) * 52);
    const candidat = avant.market.find(p => { const r = jeu.brut('affaire_devis_contrat', { playerId: p.id }); return r.ok && !r.model.meta.devis.refus.length; });
    assert.ok(candidat, 'recrue libre du marché');
    const demande = jeu.call('affaire_devis_contrat', { playerId: candidat.id }).meta.devis.agent.demande;
    const offre = jeu.call('affaire_contrat', { playerId: candidat.id, ...demande }).meta.affaire;
    const apres = jeu.call('affaire_signer', { id: offre.id });
    assert.equal(masse(apres), masse(avant) + demande.salaire);
    assert.equal(budget(apres).masseSalariale, masse(apres) * 52, 'masse annuelle de la prévision');
    assert.equal(budget(apres).margePlafond, Math.round((budget(apres).plafondSalarial - masse(apres) * 52) / 100) * 100, 'marge sous le plafond');
  } finally { jeu.fermer(); }
});
