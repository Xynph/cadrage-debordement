'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

test('Monde, S4 à S6 : les crans et le salaire négocié comptent 52 semaines par saison', () => {
  const jeu = ouvrir({ seed: 4242, testVm: true, hebdomadaire: true, rapide: true });
  try {
    creer(jeu);
    const offre = JSON.parse(jeu.bridge.vm.run(`JSON.stringify((()=>{
      S.season = 4;
      // Un profil de l'effectif, avec une demande et un identifiant fixés pour le scénario.
      const p = club().players
        .map(j => ({ ...j, id: 'prime-signature-0', age: 26, salary: 10000,
          satisfaction: { ...j.satisfaction, score: 65 } }))
        .find(j => askingWage(j, 'renew') === 10000);
      if (!p) throw Error('Aucun cadre ne correspond à la demande du scénario.');
      const years = 3;
      const options = clausesOffre(p, 'renew');
      const demande = askingWage(p, 'renew');
      const sansPrime = reservationWage(p, 'renew', years);
      clausesPreparer(p, 'renew', { years, prime: options.primeBase + 138000 });
      try {
        return { demande, sansPrime, avecPrime: reservationWage(p, 'renew', years),
          semaines: options.semaines, crans: options.crans[years] };
      } finally { clausesFin(); }
    })())`));

    assert.equal(offre.demande, 10000);
    assert.equal(offre.sansPrime, 8900);
    assert.equal(offre.avecPrime, 8000, 'minimum pour 138 000 € de prime en plus');
    assert.equal(offre.semaines, 52);
    assert.deepEqual(offre.crans, [0, 78000, 156000, 234000]);
  } finally {
    jeu.fermer();
  }
});
