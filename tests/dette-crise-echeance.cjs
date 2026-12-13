'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');

test('Monde : la seconde échéance solde une dette de crise et lève le motif de vente', () => {
  const jeu = M.ouvrir({ testVm: true, hebdomadaire: true, rapide: true, seed: 4242 });
  const clubGere = 19;
  const { run } = jeu.bridge.vm;
  const lire = source => JSON.parse(run(`JSON.stringify(${source})`));
  const finances = () => lire(`({
    cash: S.clubs.find(c => c.id === ${clubGere}).cash,
    dette: detteDeCrise(${clubGere}),
    installations: worldClub(${clubGere}).facilities
  })`);
  const strategie = () => lire(`(() => {
    const club = S.clubs.find(c => c.id === ${clubGere});
    // Isoler le motif dette, avec une masse soutenable même après le recalage de juillet.
    const c = { ...club, players: club.players.map(p => ({ ...p, salary: Math.min(p.salary, 1000) })) };
    return {
      vente: nativeClubTransfers.strategy(c, S.clubs.filter(p => budgetLigue(p.id) === budgetLigue(c.id))) === 'vente',
      sousPlafond: aiRosterPayroll(c) <= aiRosterWageLimit(c)
    };
  })()`);
  const echeance = () => run(`
    S.worldManagement.yearbook.push({ season: S.season, standings: [{ id: ${clubGere}, position: 7 }] });
    S.season++;
    worldNewSeason();
  `);

  try {
    M.creer(jeu);
    run(`
      S.clubs.find(c => c.id === ${clubGere}).cash = 5000000;
      S.clubBudget.clubs[${clubGere}].type = 'association';
      worldClub(${clubGere}).debt = 250000;
    `);
    assert.equal(run('pendingSave = parseSaveDocument(JSON.stringify(createSaveDocument())); confirmSaveImport()'), true);
    run('validateCareer(S)');
    const { installations } = finances();
    assert.deepEqual(finances(), { cash: 5000000, dette: 250000, installations }, 'dette d’une sauvegarde reprise');

    echeance();
    assert.deepEqual(finances(), { cash: 4750000, dette: 10000, installations }, 'S2 : remboursement plafonné à 250 000 €, chantier suspendu');
    assert.deepEqual(strategie(), { vente: true, sousPlafond: true });

    const devis = lire(`worldFacilityQuote(${clubGere})`);
    assert.ok(devis.affordable && devis.cost > 0);
    echeance();
    assert.deepEqual({ ...finances(), ...strategie() }, {
      cash: 4739600 - devis.cost,
      dette: 0,
      installations: installations + 1,
      vente: false,
      sousPlafond: true,
    }, 'S3 : les 400 € d’intérêts sont remboursés, le chantier top 7 se lance et la vente cesse');
  } finally {
    jeu.fermer();
  }
});
