'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const { avancerCalendrier } = require('./helpers/fin-saison-monde.cjs');
const { reponseActionnaire } = require('../native/engine/a2r.cjs');

// « Saison suivante » avec des demandes d'apport A2R encore pendantes.
// Club 20 (Pro D2, association, 9e) : 400 000 € en caisse pour 1 M€ au départ et en réserve, 4,6 M€ de recettes.
// Sans la prime de classement (557 100 €), le trou paraît de 600 000 € ; avec elle, il reste 42 900 €, sous la
// tolérance de l'A2R : le verdict doit compter la prime et l'amende avant de trancher, et la prime n'est versée qu'une fois.
// Club 0 (mécène) : l'apport accepté au verdict arrive après le bilan de la saison (classement, réputation), comme avant.
test('Monde : au passage de saison, le verdict A2R compte la prime de classement avant de trancher', () => {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true, leanModel: true });
  const { run } = jeu.bridge.vm;
  const lire = source => JSON.parse(run(`JSON.stringify(${source})`));
  try {
    creer(jeu, 102);
    avancerCalendrier(run, 46);
    assert.equal(reponseActionnaire({ type: 'mecene', montant: 900000, enveloppe: 1000000, recettes: 10000000, cle: 'apport|1|0' }).accepte, true);
    run(`{
      const dossier = a2rEtat();
      const decision = (id, montant) => ({ niveau: 3, initial: 3, montant, part: 0.1, dette: 0, saison: S.season,
        date: '2027-06-14', echeance: '2027-06-30', encadrement: budgetMasse(S.clubs[id]), etat: 'actif',
        recidive: false, apport: null, appel: null });
      Object.assign(S.clubBudget.clubs[20], { type: 'association', enveloppe: 0, reserve: 1000000, depart: 1000000,
        recettes: 4600000, charges: 5200000, masse: 2000000, rang: 9, taille: 16, division: 'accession', rembourse: 0 });
      S.clubs[20].cash = 400000; worldClub(20).debt = 0; delete S.pretsActionnaires?.[20];
      dossier.decisions[20] = decision(20, 600000);
      Object.assign(S.clubBudget.clubs[0], { type: 'mecene', enveloppe: 1000000, reserve: 3000000, depart: 5000000,
        recettes: 10000000, charges: 16000000, rembourse: 0 });
      S.clubs[0].cash = -1000000; worldClub(0).debt = 0; delete S.pretsActionnaires?.[0];
      dossier.decisions[0] = decision(0, 900000);
      const clotureOrigine = budgetCloturer;
      budgetCloturer = function(seulementGeres) {
        const r = clotureOrigine(seulementGeres);
        if (seulementGeres) globalThis.verdictTest = { niveau20: a2rDecision(20)?.niveau ?? null, caisse20: S.clubs[20].cash,
          niveau0: a2rDecision(0)?.niveau ?? null, apport0: S.a2r.decisions[0].apport };
        return r;
      };
    }`);
    const prime = lire(`nativeClubBudget.primeClassement('accession', 9, 16)`);
    const amende = lire(`nativeClubBudget.regles({ division: 'accession', masseAnnuelle: 2000000, recettes: 4600000 + ${prime} }).amende`);
    assert.equal(prime, 557100);
    const model = jeu.call('next_season', { confirmed: true });
    assert.equal(model.meta.season, 2);
    const bilan = lire(`({ ...globalThis.verdictTest,
      bilanSaison0: S.worldManagement.yearbook.at(-1).standings.find(x => x.id === 0).cash })`);
    assert.deepEqual(bilan, {
      niveau20: 1, caisse20: 400000 + prime - amende,
      niveau0: 1, apport0: 'verse',
      bilanSaison0: -1000000,
    });
  } finally {
    jeu.fermer();
  }
});
