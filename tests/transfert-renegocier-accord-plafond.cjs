'use strict';
const assert = require('node:assert/strict');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const jeu = ouvrir({ testVm: true, hebdomadaire: true });
try {
  creer(jeu);
  const run = jeu.bridge.vm.run;
  const donnees = JSON.parse(run(`JSON.stringify((()=>{
    club().cash = 30e6;
    S.budgetTransferts.enveloppe = 8e6;
    const marche = nativeSystems.domain('interclubMarket'), affaires = nativeSystems.domain('affairesTransferts');
    const cible = marche.project().candidates.find(c => c.available && !c.clause && c.age <= 25);
    const joueur = S.clubs[cible.clubId].players.find(p => p.id === cible.id);
    joueur.salary = 1000;
    joueur.contractEnd = S.season + 1;
    const plafond = calIndemnite(joueur, 1e9);
    const offre = affaires.execute('affaire_offre', {playerId: joueur.id, sellerId: cible.clubId, fee: plafond}).affaire;
    const contrat = affaires.execute('affaire_devis_contrat', {id: offre.id}).devis;
    affaires.execute('affaire_contrat', {id: offre.id, salaire: contrat.paliers.at(-1).salaire, saisons: contrat.saisons[0]});
    const ancien = S.affairesTransferts.affaires[offre.id];
    if (ancien.etape !== 4) throw Error('Accord de principe attendu');
    // Dossier ouvert avant la règle (aucun acheteur noté) : décision A, retour au prix autorisé.
    delete ancien.acheteurId;
    ancien.accord.indemnite = ancien.indemnite = plafond + 10000;
    const vue = affaires.project().affaires.find(a => a.id === ancien.id);
    return {id: ancien.id, etape: vue.etape, demande: vue.club.demandeMin, raison: vue.club.raison,
      accord: vue.accord, plafond, caisse: club().cash};
  })())`));
  assert.equal(donnees.etape, 2, 'le manager retrouve la réponse du vendeur');
  assert.equal(donnees.demande, donnees.plafond);
  assert.equal(donnees.accord, null);
  assert.match(donnees.raison, /plafond.*indemnit/iu);
  jeu.call('save');
  const id = { id: donnees.id };
  assert.equal(jeu.call('affaire_accepter_demande', id).meta.affaire.indemnite, donnees.plafond);
  const contrat = jeu.call('affaire_devis_contrat', id).meta.devis;
  assert.equal(jeu.call('affaire_contrat', { ...id, salaire: contrat.paliers.at(-1).salaire, saisons: contrat.saisons[0] }).meta.affaire.etape, 4);
  assert.equal(jeu.call('affaire_signer', id).meta.affaire.statut, 'conclu');
  assert.equal(run('club().cash'), donnees.caisse - donnees.plafond);
  console.log('Accord excessif rouvert et signé au plafond, un seul débit.');
} finally { jeu.fermer(); }
