'use strict';
const assert = require('node:assert/strict');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

// Duel au club ouvert AVANT la règle du plafond (dossier sans acheteur noté) : le club a accepté notre offre de 140 000 €,
// un rival a offert davantage.
// Le vendeur baisse ensuite ses salaires : le plafond tombe à 141 960 €, au-dessus de notre prix mais sous l'offre du rival.
// Décision du directeur (04/12, choix 1 = a) : comme sous la règle, le rival qui ne peut plus conclure se retire et le prix
// accepté (140 000 €) est tenu, sans surenchère à 141 960 €.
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
        const sauvegarde = JSON.stringify(S.affairesTransferts ?? null);
        S.affairesTransferts = { version: 1, suivant, affaires: {} };
        const a = affaires.execute('affaire_offre', { ...args, fee: 140000 }).affaire;
        const rival = S.affairesTransferts.affaires[a.id]?.rival;
        if (a.rival?.statut === 'en_lice' && rival.transfert.fee > 141960) {
          delete S.affairesTransferts.affaires[a.id].acheteurId;
          p.salary = 2730;
          const vue = affaires.project().affaires.find(x => x.id === a.id);
          const caisse = club().cash;
          if (vue.etape !== 3) return { plafond: calIndemnite(p, 1e9), offreRival: rival.transfert.fee, etape: vue.etape, indemnite: vue.indemnite,
            rival: vue.rival?.statut, montants: vue.rival?.montants ?? null, statut: null, paye: 0, montant: null };
          const devis = affaires.execute('affaire_devis_contrat', { id: a.id }).devis;
          affaires.execute('affaire_contrat', { id: a.id, salaire: devis.paliers.at(-1).salaire, saisons: devis.saisons[0] });
          const signe = affaires.execute('affaire_signer', { id: a.id }).affaire;
          return { plafond: calIndemnite(p, 1e9), offreRival: rival.transfert.fee, etape: vue.etape, indemnite: vue.indemnite,
            rival: vue.rival?.statut, montants: vue.rival?.montants ?? null, statut: signe.statut, paye: caisse - club().cash, montant: signe.accord.indemnite };
        }
        S.affairesTransferts = JSON.parse(sauvegarde) ?? undefined;
      }
      p.salary = salaire; p.contractEnd = fin;
    }
    throw Error('Aucun duel au club avec un rival au-dessus de 141 960 €');
  })())`));
  assert.equal(r.plafond, 141960, 'le plafond est tombé entre notre prix et l’offre du rival');
  assert.ok(r.offreRival > r.plafond, 'l’offre du rival dépasse le nouveau plafond');
  assert.deepEqual({ etape: r.etape, indemnite: r.indemnite, rival: r.rival, montants: r.montants },
    { etape: 3, indemnite: 140000, rival: 'ecarte', montants: null },
    'le rival hors plafond se retire, le prix accepté est tenu et aucune surenchère n’est proposée');
  assert.deepEqual({ statut: r.statut, paye: r.paye, montant: r.montant }, { statut: 'conclu', paye: 140000, montant: 140000 },
    'signé et payé au prix accepté');
  console.log('Duel ouvert avant la règle, plafond à 141 960 € : rival retiré, prix accepté de 140 000 € tenu.');
} finally { jeu.fermer(); }
