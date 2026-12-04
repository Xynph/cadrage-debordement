'use strict';
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

// Prêt de 300 000 € (annuité 100 000 €), vente de 100 000 € : la saison prélève encore l'annuité, pas plus.
// Chaque prélèvement de la semaine est débité de la caisse, comme le fait la semaine du jeu.
test('Monde : une vente partielle raccourcit le prêt sans suspendre ses prélèvements ni dépasser l’annuité', () => {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true, leanModel: true });
  try {
    creer(jeu, 19);
    const bilan = JSON.parse(jeu.bridge.vm.run(`JSON.stringify((()=>{
      const c = club(), joueur = c.players[0], acheteur = S.clubs.find(a => a.id !== c.id);
      pretsEtat()[c.id] = { restant: 300000, annuite: 100000, saison: 1, dernier: 300000,
        vente: { joueur: joueur.id, prix: 100000 } };
      worldClub(c.id).debt = 300000;
      S.season = 2;
      S.worldMode.week = 0;
      budgetOuvrir(false);
      const proposition = pretCourrier().proposition;
      const a = venteNouvelAccord({ playerId: joueur.id, joueur: joueur.name, buyer: acheteur.id,
        acheteur: acheteur.name, fee: 100000, date: calArrivee(), imposee: true, pret: true });
      const detteApresVente = pretRestant(c.id), caisseApresVente = c.cash;
      const provision = budgetFinance(0, 0, 0).budget.remboursementPret;
      const semaines = wageForecastWeeks();
      let debits = 0, prelevements = 0, plusGros = 0;
      for (let w = 0; w < semaines; w++) {
        S.worldMode.week = w;
        S.clubBudget.semaines = w;
        const ecritures = budgetSemaine(budgetForces(), budgetRepere(), c, null, 'Semaine');
        for (const e of ecritures) if (e.title.endsWith(nativeClubBudget.LIBELLE_REMBOURSEMENT)) {
          c.cash += e.amount; debits -= e.amount; prelevements++; plusGros = Math.max(plusGros, -e.amount);
        }
      }
      return { paye: a.paye, detteApresVente, provision, debits, caisse: caisseApresVente - c.cash,
        prelevements, plusGros, reste: pretRestant(c.id), dette: worldClub(c.id).debt,
        promesseMarge: proposition.includes('toute ta marge salariale') };
    })())`));
    assert.deepEqual(bilan, { paye: true, detteApresVente: 200000, provision: 200000, debits: 100000, caisse: 100000,
      prelevements: bilan.prelevements, plusGros: 2200, reste: 100000, dette: 100000, promesseMarge: false });
    assert.ok(bilan.prelevements >= 40, 'les prélèvements continuent toute la saison : ' + bilan.prelevements);
  } finally { jeu.fermer(); }
});
