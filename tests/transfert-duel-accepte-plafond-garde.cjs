'use strict';
const assert = require('node:assert/strict');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

// Duel au club ouvert sous la règle du plafond : le club a accepté notre offre de 140 000 € (« Acceptée »), un rival
// surenchérit au plafond du jour. Le vendeur baisse ensuite ses salaires : le plafond tombe à 137 800 €, l'offre du rival
// n'est plus recevable et aucune surenchère n'est possible. Le prix accepté est tenu jusqu'à la signature.
const jeu = ouvrir({ testVm: true, hebdomadaire: true });
try {
  creer(jeu);
  const r = JSON.parse(jeu.bridge.vm.run(`JSON.stringify((() => {
    const marche = nativeSystems.domain('interclubMarket'), affaires = nativeSystems.domain('affairesTransferts');
    calInterclub = () => ({ ouverte: true, raison: '', note: '' });
    club().cash = 30e6; S.budgetTransferts.enveloppe = 8e6;
    for (const c of marche.project().candidates.filter(c => c.available && !c.clause && c.age <= 25)) {
      const p = S.clubs[c.clubId].players.find(p => p.id === c.id), salaire = p.salary, fin = p.contractEnd;
      p.salary = 2780; p.contractEnd = S.season + 1;
      const dv = marche.devisVendeur(p.id, c.clubId), args = { playerId: p.id, sellerId: c.clubId };
      let suivant = 1;
      if (!dv.releaseReason && dv.plafond === 144560 && dv.plancher <= 140000 && marche.rivauxDetail(dv).length) {
        while (suivant <= 2000 && affaires.surpriseTirage({ ...args, clubId: c.clubId, id: 'a' + suivant }, 'club') === null) suivant++;
        S.affairesTransferts = { version: 1, suivant, affaires: {} };
        const a = affaires.execute('affaire_offre', { ...args, fee: 140000 }).affaire;
        if (a.rival?.statut === 'en_lice') {
          p.salary = 2650;
          const vue = affaires.project().affaires.find(x => x.id === a.id);
          const caisse = club().cash;
          const devis = affaires.execute('affaire_devis_contrat', { id: a.id }).devis;
          affaires.execute('affaire_contrat', { id: a.id, salaire: devis.paliers.at(-1).salaire, saisons: devis.saisons[0] });
          const signe = affaires.execute('affaire_signer', { id: a.id }).affaire;
          return { plafond: calIndemnite(p, 1e9), etape: vue.etape, indemnite: vue.indemnite, demande: vue.club.demandeMin,
            statut: signe.statut, paye: caisse - club().cash, montant: signe.accord.indemnite };
        }
      }
      p.salary = salaire; p.contractEnd = fin;
    }
    throw Error('Aucun duel au club sous la règle');
  })())`));
  assert.equal(r.plafond, 137800, 'le plafond a baissé sous le prix accepté');
  assert.deepEqual({ etape: r.etape, indemnite: r.indemnite, demande: r.demande }, { etape: 3, indemnite: 140000, demande: null },
    'le prix accepté par le club est tenu, sans retour à la réponse du vendeur');
  assert.deepEqual({ statut: r.statut, paye: r.paye, montant: r.montant }, { statut: 'conclu', paye: 140000, montant: 140000 },
    'signé et payé au prix accepté');
  console.log('Duel sous la règle : prix accepté de 140 000 € tenu jusqu’à la signature.');
} finally { jeu.fermer(); }
