'use strict';

// Format de sauvegarde avant le plafond. À l'étape 2, le prix offert figure
// dans le duel et dans les échanges. L'indemnité n'est fixée qu'à l'étape 3.
function preparerDuel(jeu) {
  return JSON.parse(jeu.bridge.vm.run(`JSON.stringify((() => {
    club().cash = 30e6;
    S.budgetTransferts.enveloppe = 8e6;
    const marche = nativeSystems.domain('interclubMarket');
    const c = marche.project().candidates.find(c => c.available && !c.clause && c.age <= 25);
    const p = S.clubs[c.clubId].players.find(p => p.id === c.id);
    p.salary = 4500;
    p.contractEnd = S.season + 1;
    const devis = marche.devisVendeur(p.id, c.clubId);
    const rival = S.clubs.find(x => x.id !== S.club && x.id !== c.clubId && x.cash >= 2e6 && calIAPeutAcheter(x, devis.salary));
    const jour = venteJour(), notre = 535600, offre = 590458;
    const ancien = { id: 'a1', sens: 'achat', playerId: p.id, clubId: c.clubId,
      etape: 2, statut: 'a_traiter', ouverteJour: jour, echeanceJour: null, reponseJour: null,
      propositions: { n: 1, max: 3 }, reaction: null, club: { demandeMin: null }, agent: { demande: null },
      accord: null, indemnite: null, contrat: null, nom: p.name, poste: p.pos, age: p.age,
      echanges: [{ jour, de: 'nous', kind: 'offre', montant: notre, unite: 'eur', verdict: 'ok' },
        { jour, de: 'club', kind: 'rival', montant: notre, unite: 'eur', verdict: null }],
      surprises: 1, rival: { clubId: rival.id, nom: rival.name, etape: 'club', statut: 'en_lice', notre,
        offre, transfert: { fee: offre, salary: devis.salary } } };
    S.affairesTransferts = { version: 1, suivant: 2, affaires: { a1: ancien } };
    return { playerId: p.id, sellerId: c.clubId, buyerId: rival.id, plafond: calIndemnite(p, 1e9), plancher: devis.plancher };
  })())`));
}

module.exports = { preparerDuel };
