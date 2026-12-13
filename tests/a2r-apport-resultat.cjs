'use strict';
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

test('Monde S5 : le versement A2R augmente la caisse sans masquer la perte annuelle', () => {
  const jeu = ouvrir({ seed: 4242, hebdomadaire: true, testVm: true, leanModel: true });
  try {
    creer(jeu, 15);
    const bilan = JSON.parse(jeu.bridge.vm.run(`JSON.stringify((()=>{
      const ids = [S.club, 16, 17];
      S.season = S.clubBudget.saison = 5;
      const e = a2rEtat();
      e.saison = 5;
      for (const id of ids) {
        S.clubs[id].cash = -500000;
        Object.assign(S.clubBudget.clubs[id], {
          type: 'mecene', enveloppe: 1000000, reserve: 1000000, depart: 1000000,
          recettes: 10000000, charges: 11500000, masse: 3000000, rang: 9, taille: 16,
        });
      }
      for (const id of ids.slice(0, 2)) {
        e.decisions[id] = { niveau: 3, initial: 3, montant: 900000, etat: 'actif', saison: 5, echeance: '2031-06-30' };
      }
      const demande = a2rAction('apport');
      a2rEcheances('2031-06-30', false);
      const avantSoutien = ids.map(id => {
        const c = S.clubs[id], compte = S.clubBudget.clubs[id];
        const r = nativeClubBudget.cloture({ division: compte.division, compte, tresorerie: c.cash, rang: compte.rang, taille: compte.taille });
        return { division: compte.division, prime: r.prime, apportA2R: e.decisions[id]?.apport ?? null,
          caisse: c.cash + r.prime - r.amende, resultat: r.resultat, soutien: r.apport };
      });
      // Une sauvegarde antérieure garde le versement dans la décision A2R et dans la caisse.
      delete S.clubBudget.clubs[S.club].apportExceptionnel;
      S = JSON.parse(JSON.stringify(S));
      budgetCloturer(false);
      return { demande: demande.ok, avantSoutien, historique: ids.map(id => santeFiche(id).courbe.at(-1)),
        caisses: ids.map(id => S.clubs[id].cash) };
    })())`));
    assert.equal(bilan.demande, true);
    assert.deepEqual(bilan.avantSoutien.map(c => c.division), ['accession', 'accession', 'accession']);
    assert.deepEqual(bilan.avantSoutien.map(c => c.prime), [557100, 557100, 557100]);
    assert.deepEqual(bilan.avantSoutien.map(c => c.apportA2R), ['verse', 'verse', null]);
    assert.deepEqual(bilan.avantSoutien.map(c => c.caisse), [957100, 957100, 57100]);
    assert.deepEqual(bilan.avantSoutien.map(c => c.resultat), [-942900, -942900, -942900]);
    assert.deepEqual(bilan.avantSoutien.map(c => c.soutien), [42900, 42900, 942900]);
    assert.deepEqual(bilan.historique, Array(3).fill({ saison: 5, resultat: -943000 }));
    assert.deepEqual(bilan.caisses, [1000000, 1000000, 1000000]);
  } finally { jeu.fermer(); }
});
