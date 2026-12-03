'use strict';
const assert = require('node:assert/strict');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const jeu = ouvrir({ testVm: true, hebdomadaire: true, rapide: true });
try {
  creer(jeu);
  const resultat = JSON.parse(jeu.bridge.vm.run(`JSON.stringify((()=>{
    const marche = nativeSystems.domain('interclubMarket'), affaires = nativeSystems.domain('affairesTransferts');
    calInterclub = () => ({ouverte: true, raison: '', note: ''});
    club().cash = 30e6;
    S.budgetTransferts.enveloppe = 8e6;
    const cible = marche.project().candidates.find(c => c.available && !c.clause && c.fee >= 10000
      && calIndemnite(S.clubs[c.clubId].players.find(p => p.id === c.id), 1e9) > Math.ceil(c.fee * 1.1 / 5000) * 5000 * 1.3
      && marche.rivauxDetail(marche.devisVendeur(c.id, c.clubId)).length);
    const dv = marche.devisVendeur(cible.id, cible.clubId), args = {playerId: cible.id, sellerId: cible.clubId};
    // Même tirage favorable au duel dans les trois situations, sans modifier la probabilité.
    let suivant = 1;
    while (suivant <= 1000 && affaires.surpriseTirage({...args, clubId: cible.clubId, id: 'a'+suivant}, 'club') === null) suivant++;
    if (suivant > 1000) throw Error('Un tirage avec rival était attendu');
    function proposer(fee) {
      S.affairesTransferts = {version: 1, suivant, affaires: {}};
      return affaires.execute('affaire_offre', {...args, fee}).affaire;
    }
    const auPlafond = proposer(dv.plafond);
    const budget = S.budgetTransferts.enveloppe;
    S.budgetTransferts.enveloppe = dv.plancher;
    const sansBudget = proposer(dv.plancher);
    S.budgetTransferts.enveloppe = budget;
    const ouvert = proposer(dv.plancher);
    if (ouvert.rival?.statut !== 'en_lice') throw Error('Un duel recevable était attendu');
    const rival = S.affairesTransferts.affaires[ouvert.id].rival;
    rival.offre = rival.transfert.fee = dv.plafond;
    if (dv.plafond < ouvert.rival.montants.leger * 1.3) throw Error('Une offre rivale gagnante était attendue');
    S.clubs[rival.clubId].cash = 0;
    const suite = affaires.execute('affaire_surencherir', {id: ouvert.id, palier: 'leger'}).affaire;
    return {etapes: [auPlafond.etape, sansBudget.etape], actifs: [auPlafond, sansBudget].map(a=>a.rival?.statut === 'en_lice'),
      statut: suite.statut, etape: suite.etape, rival: suite.rival.statut, montant: suite.indemnite,
      offert: ouvert.rival.montants.leger, mouvement: calIAAccord(cible.id), caisseRivale: S.clubs[rival.clubId].cash};
  })())`));
  assert.deepEqual(resultat, {etapes: [3, 3], actifs: [false, false], statut: 'a_traiter', etape: 3,
    rival: 'ecarte', montant: resultat.offert, offert: resultat.offert, mouvement: null, caisseRivale: 0});
  console.log('Duel ouvert uniquement avec hausse recevable, dossier poursuivi si le rival est insolvable.');
} finally { jeu.fermer(); }
