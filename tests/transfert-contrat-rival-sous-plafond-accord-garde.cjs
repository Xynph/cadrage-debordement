'use strict';
const assert = require('node:assert/strict');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

// NO-GO du dernier vérificateur (04/12) sur 32202bc09 : un accord conclu SOUS la règle à 140 000 € garde son montant.
// Le plafond tombe ensuite à 137 800 € et un rival se présente au stade du contrat à 137 800 € (sous le plafond) :
// le dossier reste à l'étape 3 à 140 000 €, avec son rival en lice, sans être rouvert à l'étape 2 (comme sur 8613a91a0).
// Rouge attendu sur 6f68660e7 (`reouvrir = montant < prix` vise aussi le duel au contrat d'un accord sous la règle).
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
      if (dv.releaseReason || dv.plafond !== 144560 || dv.plancher > 140000 || !marche.rivauxDetail(dv).length) { p.salary = salaire; p.contractEnd = fin; continue; }
      for (let suivant = 1; suivant <= 3000; suivant++) {
        const f = { ...args, clubId: c.clubId, id: 'a' + suivant };
        if (affaires.surpriseTirage(f, 'club') !== null || affaires.surpriseTirage(f, 'contrat') === null) continue;
        S.affairesTransferts = { version: 1, suivant, affaires: {} };
        const a = affaires.execute('affaire_offre', { ...args, fee: 140000 }).affaire;
        if (a.etape !== 3) break;
        const devis = affaires.execute('affaire_devis_contrat', { id: a.id }).devis;
        const b = affaires.execute('affaire_contrat', { id: a.id, salaire: devis.paliers.at(-1).salaire, saisons: devis.saisons[0] }).affaire;
        if (b.rival?.statut !== 'en_lice') break;
        const brut = S.affairesTransferts.affaires[a.id];
        p.salary = 2650;
        brut.rival.transfert.fee = 137800;
        const vue = affaires.project().affaires.find(x => x.id === a.id);
        return { plafond: calIndemnite(p, 1e9), acheteurId: brut.acheteurId === S.club,
          vue: { etape: vue.etape, statut: vue.statut, indemnite: vue.indemnite, rival: vue.rival?.statut ?? null, demandeMin: vue.club.demandeMin } };
      }
      p.salary = salaire; p.contractEnd = fin;
    }
    throw Error('aucun duel au stade du contrat');
  })())`));
  assert.equal(r.plafond, 137800, 'le plafond est tombé à 137 800 €');
  assert.equal(r.acheteurId, true, 'dossier ouvert sous la règle');
  assert.deepEqual(r.vue, { etape: 3, statut: 'a_traiter', indemnite: 140000, rival: 'en_lice', demandeMin: null },
    'accord conclu sous la règle gardé à l’étape 3 à 140 000 €, rival sous le plafond toujours en lice');
  console.log('Accord sous la règle gardé à 140 000 € face à un rival au contrat à 137 800 €.');
} finally { jeu.fermer(); }
