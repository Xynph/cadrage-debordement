'use strict';
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

test('Monde : le club repris par le manager continue de rembourser sa dette de crise', () => {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true, leanModel: true });
  try {
    creer(jeu, 102);
    const bilan = JSON.parse(jeu.bridge.vm.run(`JSON.stringify((()=>{
      const arrivee = 19, c = S.clubs[arrivee];
      // Situation au lendemain de la prise de fonctions : la dette appartient au club.
      // Prise de fonctions par la mobilité du manager (manager-mobility.js).
      const depart = S.club;
      S.club = arrivee;
      S.managerMobility = { ...(S.managerMobility || {}), history: [...(S.managerMobility?.history || []),
        { fromClub: depart, toClub: arrivee, departureSeason: S.season, arrivalSeason: S.season }] };
      c.cash = 900000;
      S.clubBudget.clubs[arrivee].type = 'association';
      worldClub(arrivee).debt = 310000;
      pretsEtat()[arrivee] = { restant: 60000, annuite: 20000, saison: 1, dernier: 60000 };
      S.season++;
      worldNewSeason();
      return { crise: detteDeCrise(arrivee), pret: pretRestant(arrivee), cash: c.cash };
    })())`));
    assert.deepEqual(bilan, { crise: 10000, pret: 60000, cash: 650000 });
  } finally { jeu.fermer(); }
});
