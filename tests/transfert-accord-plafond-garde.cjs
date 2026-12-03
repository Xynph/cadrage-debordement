'use strict';
const assert = require('node:assert/strict');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

// Accord d'achat conclu sous la règle du plafond : le montant accordé tient jusqu'à la signature, même si le vendeur
// baisse ensuite le salaire du joueur (le plafond se calcule au moment de l'accord).
const jeu = ouvrir({ testVm: true, hebdomadaire: true });
try {
  creer(jeu);
  const run = jeu.bridge.vm.run;
  const cible = JSON.parse(run(`JSON.stringify((() => {
    club().cash = 30e6;
    S.budgetTransferts.enveloppe = 8e6;
    const c = nativeSystems.domain('interclubMarket').project().candidates.find(c => c.available && !c.clause && c.age <= 25);
    const p = S.clubs[c.clubId].players.find(p => p.id === c.id);
    p.salary = 2780;
    p.contractEnd = S.season + 1;
    return { playerId: p.id, sellerId: c.clubId, plafond: calIndemnite(p, 1e9) };
  })())`));
  assert.equal(cible.plafond, 144560);
  const offre = jeu.call('affaire_offre', { playerId: cible.playerId, sellerId: cible.sellerId, fee: cible.plafond }).meta.affaire;
  const id = { id: offre.id };
  const devis = jeu.call('affaire_devis_contrat', id).meta.devis;
  const accord = jeu.call('affaire_contrat', { ...id, salaire: devis.paliers.at(-1).salaire, saisons: devis.saisons[0] }).meta.affaire;
  assert.equal(accord.etape, 4, 'accord de principe trouvé');
  assert.equal(accord.indemnite, 144560);
  // Le vendeur ajuste ses salaires : le plafond d'un nouvel accord tomberait à 137 800 €.
  run(`S.clubs[${cible.sellerId}].players.find(p => p.id === ${JSON.stringify(cible.playerId)}).salary = 2650`);
  assert.equal(run(`calIndemnite(S.clubs[${cible.sellerId}].players.find(p => p.id === ${JSON.stringify(cible.playerId)}), 1e9)`), 137800);
  const vue = jeu.call('snapshot') && JSON.parse(run(`JSON.stringify(nativeSystems.domain('affairesTransferts').project().affaires.find(a => a.id === ${JSON.stringify(offre.id)}))`));
  assert.equal(vue.etape, 4, 'aucune renégociation imposée');
  assert.equal(vue.indemnite, 144560);
  assert.equal(vue.accord?.indemnite, 144560);
  assert.equal(vue.club.raison, undefined);
  const caisse = run('club().cash');
  const signe = jeu.call('affaire_signer', id).meta.affaire;
  assert.equal(signe.statut, 'conclu');
  assert.equal(signe.accord.indemnite, 144560);
  assert.equal(run('club().cash'), caisse - 144560, 'payé au montant accordé');
  console.log('Accord sous le plafond signé au montant accordé : 144 560 €.');
} finally { jeu.fermer(); }
