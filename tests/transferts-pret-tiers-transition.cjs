'use strict';
const assert = require('node:assert/strict');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const jeu = ouvrir({ testVm: true, hebdomadaire: true, rapide: true });
try {
  creer(jeu);
  const { run } = jeu.bridge.vm;
  const lire = source => JSON.parse(run('JSON.stringify(' + source + ')'));
  const ids = lire(`(() => {
    club().cash = 30e6;
    budgetTransfertsEtat(true).enveloppe = 8e6;
    const marche = nativeSystems.domain('interclubMarket'), affaires = nativeSystems.domain('affairesTransferts');
    return marche.project().candidates.filter(p => p.available && !p.clause && p.age <= 21).slice(0, 3).map(p =>
      affaires.execute('affaire_offre', { playerId: p.id, sellerId: p.clubId, fee: p.fee }).affaire.id);
  })()`);
  assert.equal(ids.length, 3);
  const [pret, depart, temoin] = ids;
  const etats = () => lire('nativeSystems.domain("affairesTransferts").project().affaires')
    .filter(a => ids.includes(a.id)).map(a => [a.id, a.statut, a.rival?.statut]).sort();
  assert.ok(etats().every(([, statut]) => statut === 'a_traiter'));
  run(`(() => {
    const dossiers = S.affairesTransferts.affaires;
    const tiers = S.clubs.find(c => c.id !== S.club && !Object.values(dossiers).some(a => a.clubId === c.id));
    for (const id of ${JSON.stringify([pret, depart])}) {
      const a = dossiers[id], vendeur = S.clubs[a.clubId];
      const index = vendeur.players.findIndex(p => p.id === a.playerId);
      tiers.players.push(...vendeur.players.splice(index, 1));
      if (id === ${JSON.stringify(pret)}) S.clubDirections.loans.push({ playerId: a.playerId, from: vendeur.id, to: tiers.id, until: S.season });
    }
  })()`);
  const perdus = () => lire('affairesTransfertsCourriersPerdus(S).map(m => m.affaire)');
  assert.deepEqual(perdus(), [depart], 'seul le transfert définitif annonce une victoire du rival');
  const verifier = () => {
    const vue = etats();
    assert.equal(vue.find(([id]) => id === pret)[1], 'abandonne');
    assert.equal(vue.find(([id]) => id === depart)[1], 'perdu');
  };
  verifier();
  jeu.call('affaire_abandonner', { id: temoin }); // constate les départs dans l’historique
  verifier();
  assert.equal(run(`S.affairesTransferts.affaires[${JSON.stringify(pret)}].statut`), 'abandonne');
  assert.deepEqual(perdus(), [depart]);
  console.log('Prêt à un tiers et transfert définitif distingués, avant et après clôture du dossier.');
} finally {
  jeu.fermer();
}
