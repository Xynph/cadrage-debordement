'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const { cloreSaison } = require('./helpers/clore-saison-monde.cjs');

test('Monde : le filet réserve le salaire d’un joueur sous contrat pour sa dernière saison', () => {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true, leanModel: true });
  try {
    creer(jeu, 0);
    const { run } = jeu.bridge.vm;
    const ids = JSON.parse(run(`JSON.stringify((() => {
      const c = club();
      const [ancien, candidat] = c.players.slice().sort((a, b) => roleNote(b) - roleNote(a));
      for (const p of c.players) {
        p.age = 27; p.dev.retireAge = 38; p.contractEnd = S.season + 1; p.salary = 1000;
      }
      delete S.salaryDemandVersion;
      ancien.age = 34; ancien.dev.retireAge = 36; ancien.salary = 50000;
      candidat.contractEnd = S.season; candidat.salary = 50000;
      c.cash = 10000000;
      // Il reste 90 000 € pour les deux joueurs après les autres contrats.
      const limite = 90000 + (c.players.length - 2) * 1000;
      dsContratsLimites = () => ({ limite, plafond: Infinity });
      return [ancien.id, candidat.id];
    })())`));
    const ancien = `club().players.find(p => p.id === ${JSON.stringify(ids[0])})`;
    const candidat = `club().players.find(p => p.id === ${JSON.stringify(ids[1])})`;
    assert.equal(run(`askingWage(${candidat}, 'renew')`), 50000);
    cloreSaison(run);
    jeu.call('next_season', { confirmed: true });
    assert.equal(run('S.season'), 2);
    assert.equal(run(`${ancien}.age`), 35);
    assert.equal(run(`${ancien}.salary`), 50000);
    assert.equal(run(`S.manager.contractDesk.decisions.find(e => e.id === ${JSON.stringify(ids[1])}).raison`), 'budget');
    assert.equal(run(candidat), undefined, 'la prolongation à 50 000 € dépasse la marge de 40 000 €');
  } finally {
    jeu.fermer();
  }
});
