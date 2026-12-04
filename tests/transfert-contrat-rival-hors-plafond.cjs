'use strict';
const assert = require('node:assert/strict');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

// Duel au stade du CONTRAT (décision B3, choix 1 = a du directeur, 04/12) : le club a accepté 140 000 €, l'agent a accepté
// notre salaire mais un rival se présente avec la même indemnité (140 000 €). Le plafond tombe ensuite à 137 800 € (une
// année de contrat de moins, comme au 1er juillet) : le rival ne peut plus conclure (rivalPrend le refuse), il est écarté
// comme au stade du club et l'accord passe à l'étape 4 au salaire déjà accepté. Vaut aussi pour un dossier ouvert avant la
// règle dont le prix tient sous le plafond.
function duel(jeu, avant) {
  return JSON.parse(jeu.bridge.vm.run(`JSON.stringify((() => {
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
        const sal = devis.paliers.at(-1).salaire, sai = devis.saisons[0];
        const b = affaires.execute('affaire_contrat', { id: a.id, salaire: sal, saisons: sai }).affaire;
        if (b.rival?.statut !== 'en_lice') break;
        const brut = S.affairesTransferts.affaires[a.id];
        ${avant ? "delete brut.acheteurId; brut.rival.transfert.fee = 143000;" : ''}
        p.salary = ${avant ? 2730 : 2650};
        const vue = affaires.project().affaires.find(x => x.id === a.id);
        const caisse = club().cash;
        let signe;
        try { signe = affaires.execute('affaire_signer', { id: a.id }).affaire; } catch (e) { signe = { erreur: e.message }; }
        return { plafond: calIndemnite(p, 1e9), rivalFee: brut.rival.transfert.fee, sal, sai,
          vue: { etape: vue.etape, statut: vue.statut, rival: vue.rival?.statut, montants: vue.rival?.montants ?? null, indemnite: vue.indemnite, contrat: vue.contrat },
          signe: signe.erreur ? signe : { statut: signe.statut, indemnite: signe.accord.indemnite, salaire: signe.accord.salaire, saisons: signe.accord.saisons },
          paye: caisse - club().cash };
      }
      p.salary = salaire; p.contractEnd = fin;
    }
    throw Error('aucun duel au stade du contrat');
  })())`));
}

for (const avant of [false, true]) {
  const jeu = ouvrir({ testVm: true, hebdomadaire: true });
  try {
    creer(jeu);
    const r = duel(jeu, avant);
    const nom = avant ? 'dossier ouvert avant la règle' : 'dossier ouvert sous la règle';
    assert.equal(r.plafond, avant ? 141960 : 137800, nom + ' : le plafond est tombé');
    assert.ok(r.rivalFee > r.plafond, nom + ' : l’indemnité du rival dépasse le nouveau plafond');
    assert.deepEqual(r.vue, { etape: 4, statut: 'a_traiter', rival: 'ecarte', montants: null, indemnite: 140000, contrat: { salaire: r.sal, saisons: r.sai } },
      nom + ' : rival écarté, accord à l’étape 4 au salaire déjà accepté, sans surenchère');
    assert.deepEqual(r.signe, { statut: 'conclu', indemnite: 140000, salaire: r.sal, saisons: r.sai }, nom + ' : signé au prix et au salaire acceptés');
    assert.equal(r.paye, 140000, nom + ' : indemnité payée au prix accepté');
    console.log(nom + ' : rival au stade du contrat hors plafond écarté, accord signé à 140 000 € au salaire accepté.');
  } finally { jeu.fermer(); }
}
