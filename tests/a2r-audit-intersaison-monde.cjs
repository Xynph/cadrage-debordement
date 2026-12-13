'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const { avancerCalendrier } = require('./helpers/fin-saison-monde.cjs');
const { PROBE, READ } = require('../ci/world-finance-flow-audit.cjs');
const { reconcileInterseason } = require('../native/engine/world-finance-flow-audit.cjs');
const { reponseActionnaire } = require('../native/engine/a2r.cjs');

// L'audit d'intersaison rapproche l'apport A2R versé au verdict de la bascule (club 0, mécène, 900 000 €)
// au lieu de le classer comme un flux inconnu.
test('Monde : l’audit d’intersaison rapproche l’apport A2R versé à la bascule', () => {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true, leanModel: true });
  const vm = jeu.bridge.vm;
  try {
    creer(jeu, 102);
    avancerCalendrier(vm.run, 46);
    assert.equal(reponseActionnaire({ type: 'mecene', montant: 900000, enveloppe: 1000000, recettes: 10000000, cle: 'apport|1|0' }).accepte, true);
    vm.run(`{
      Object.assign(S.clubBudget.clubs[0], { type: 'mecene', enveloppe: 1000000, reserve: 3000000, depart: 5000000,
        recettes: 10000000, charges: 16000000, rembourse: 0 });
      S.clubs[0].cash = -1000000; worldClub(0).debt = 0; delete S.pretsActionnaires?.[0];
      a2rEtat().decisions[0] = { niveau: 3, initial: 3, montant: 900000, part: 0.1, dette: 0, saison: S.season,
        date: '2027-06-14', echeance: '2027-06-30', encadrement: budgetMasse(S.clubs[0]), etat: 'actif',
        recidive: false, apport: null, appel: null };
    }`);
    vm.run(PROBE);
    const before = JSON.parse(vm.run(READ));
    vm.run('__auditFinance.on(false)');
    let response, trace;
    try { response = jeu.brut('next_season', { confirmed: true }); } finally { trace = JSON.parse(vm.run('__auditFinance.off()')); }
    assert.equal(response.ok, true, response.error);
    const after = JSON.parse(vm.run(READ));
    assert.ok(trace.writes.some(w => w.clubId === 0 && w.fn === 'a2rEcheances' && w.delta === 900000), 'apport A2R versé à la bascule');
    const ligne = reconcileInterseason(before, after, trace).rows.find(r => r.clubId === 0);
    assert.deepEqual(ligne.unknownWrites, []);
    assert.deepEqual(ligne.flows.a2rEcheances, { expected: 900000, observed: 900000, matched: true });
    assert.equal(ligne.residual, 0);
  } finally { jeu.fermer(); }
});
