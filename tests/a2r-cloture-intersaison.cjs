'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const { avancerCalendrier } = require('./helpers/fin-saison-monde.cjs');
const { reponseActionnaire } = require('../native/engine/a2r.cjs');

test('Monde : le passage S5 → S6 tranche les demandes A2R avant clôture, avec la clé S5', () => {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true, leanModel: true });
  const { run } = jeu.bridge.vm;
  const lire = source => JSON.parse(run(`JSON.stringify(${source})`));
  try {
    creer(jeu, 102);
    for (let saison = 1; saison < 5; saison++) {
      avancerCalendrier(run, 46);
      run(`
        S.season++;
        calendrierFixtureMonde.newSeason(S);
        S.history = [];
        calendrierFixtureMonde.sync(S);
        CDStaffCareer.advance(S, S.season - 1);
        nativeSystems.domain('clubStrategy').presidentObjective();
      `);
    }
    avancerCalendrier(run, 46);
    run(`
      budgetOuvrir(false);
      S.clubBudget.semaines = S.round;
      const dossierA2R = a2rEtat();
      Object.assign(dossierA2R, { saison: 5, date: '2031-06-14' });
      for (const id of [17, 18]) {
        Object.assign(S.clubBudget.clubs[id], {
          type: 'mecene', enveloppe: 2500000, recettes: 40000000, depart: 5000000, reserve: 1000000,
          charges: 53000000,
        });
        S.clubs[id].cash = -8000000;
        dossierA2R.decisions[id] = {
          niveau: 3, initial: 3, montant: 4600000, part: 0.115, dette: 0,
          saison: 5, date: '2031-06-14', echeance: '2031-06-30', encadrement: budgetMasse(S.clubs[id]),
          etat: 'actif', recidive: false, apport: null, appel: null,
        };
        dossierA2R.historique[id] = 5;
      }
      const avantClotureA2R = budgetCloturer;
      let decisionsALaCloture;
      budgetCloturer = function(seulementGeres) {
        if (seulementGeres) {
          decisionsALaCloture = [17, 18].map(id => ({
            niveau: a2rDecision(id)?.niveau, apport: S.clubBudget.clubs[id].apportExceptionnel ?? 0,
            caisse: S.clubs[id].cash,
          }));
        }
        return avantClotureA2R(seulementGeres);
      };
    `);
    const demande = { type: 'mecene', montant: 4600000, enveloppe: 2500000, recettes: 40000000 };
    assert.equal(reponseActionnaire({ ...demande, cle: 'apport|5|17' }).accepte, false);
    assert.equal(reponseActionnaire({ ...demande, cle: 'apport|6|17' }).accepte, true);
    assert.equal(reponseActionnaire({ ...demande, cle: 'apport|5|18' }).accepte, true);
    assert.deepEqual(lire(`({ phase: S.phase, saison: S.season, archives: S.worldMode.yearbook.length,
      jour: CDWorldCareer.calendarToday(S) })`), { phase: 'ended', saison: 5, archives: 4, jour: '2031-06-30' });
    jeu.call('save');
    const model = jeu.call('next_season', { confirmed: true });
    assert.equal(model.meta.season, 6);
    assert.deepEqual(lire(`({
      enS6: [17, 18].map(id => ({ niveau: a2rDecision(id).niveau, apport: a2rDecision(id).apport })),
      cloture: decisionsALaCloture,
    })`), {
      enS6: [{ niveau: 4, apport: 'refuse' }, { niveau: 1, apport: 'verse' }],
      cloture: [{ niveau: 4, apport: 0, caisse: -8000000 }, { niveau: 1, apport: 4600000, caisse: -3400000 }],
    });
    assert.equal(lire('S.worldMode.yearbook.at(-1).season'), 5);
  } finally {
    jeu.fermer();
  }
});
