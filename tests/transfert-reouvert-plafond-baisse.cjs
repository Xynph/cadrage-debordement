'use strict';
const assert = require('node:assert/strict');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

// Ancien accord (ouvert avant la règle) rouvert au prix autorisé (décision A). Le plafond baisse une seconde fois avant
// le clic : « Accepter sa demande » montre et accepte le nouveau prix autorisé, jamais un montant que le moteur refuse.
const jeu = ouvrir({ testVm: true, hebdomadaire: true });
try {
  creer(jeu);
  const r = JSON.parse(jeu.bridge.vm.run(`JSON.stringify((() => {
    club().cash = 30e6; S.budgetTransferts.enveloppe = 8e6;
    const marche = nativeSystems.domain('interclubMarket'), affaires = nativeSystems.domain('affairesTransferts');
    const cible = marche.project().candidates.find(c => c.available && !c.clause && c.age <= 25);
    const joueur = S.clubs[cible.clubId].players.find(p => p.id === cible.id);
    joueur.salary = 1000; joueur.contractEnd = S.season + 1;
    const plafond = calIndemnite(joueur, 1e9);
    const offre = affaires.execute('affaire_offre', { playerId: joueur.id, sellerId: cible.clubId, fee: plafond }).affaire;
    const contrat = affaires.execute('affaire_devis_contrat', { id: offre.id }).devis;
    affaires.execute('affaire_contrat', { id: offre.id, salaire: contrat.paliers.at(-1).salaire, saisons: contrat.saisons[0] });
    const ancien = S.affairesTransferts.affaires[offre.id];
    delete ancien.acheteurId;
    ancien.accord.indemnite = ancien.indemnite = plafond + 10000;
    // Une commande quelconque écrit la réouverture au plafond dans la carrière.
    try { affaires.execute('affaire_abandonner', { id: 'inconnue' }); } catch (e) { /* refusée, après le constat */ }
    const rouvert = S.affairesTransferts.affaires[offre.id].club.demandeMin;
    joueur.salary = 900;
    const plafond2 = calIndemnite(joueur, 1e9);
    const vue = affaires.project().affaires.find(a => a.id === offre.id);
    const caisse = club().cash;
    let accepte = null, refus = null;
    try { accepte = affaires.execute('affaire_accepter_demande', { id: offre.id }).affaire.indemnite; } catch (e) { refus = e.message; }
    return { plafond, rouvert, plafond2, vue: vue.club.demandeMin, accepte, refus };
  })())`));
  assert.equal(r.rouvert, r.plafond, 'premier retour au prix autorisé');
  assert.ok(r.plafond2 < r.plafond, 'le plafond baisse encore');
  assert.equal(r.vue, r.plafond2, 'la demande affichée suit le nouveau prix autorisé');
  assert.deepEqual({ accepte: r.accepte, refus: r.refus }, { accepte: r.plafond2, refus: null }, 'la demande affichée est acceptée');
  console.log('Ancien accord rouvert : demande au plafond du jour, acceptée.');
} finally { jeu.fermer(); }
