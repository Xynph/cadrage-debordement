'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const { cloreSaison } = require('./helpers/clore-saison-monde.cjs');

test('Monde : le conseil reconnaît la dernière saison que le filet peut signer', () => {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true, leanModel: true, journal: true, savePolicy: 'mois' });
  try {
    creer(jeu, 0);
    assert.ok(jeu.call('set_delegation', { key: 'contracts', enabled: true }).meta.autosave.pending > 0);
    const { run } = jeu.bridge.vm;
    const id = run(`(() => {
      const c = club();
      const p = c.players.reduce((a, b) => roleNote(a) >= roleNote(b) ? a : b);
      for (const q of c.players) { q.contractEnd = S.season + 1; q.salary = 1000; }
      c.cash = 10000000;
      Object.assign(p, { age: 34, contractEnd: S.season });
      p.dev.retireAge = 36;
      return p.id;
    })()`);
    cloreSaison(run);
    const conseil = JSON.parse(run(`JSON.stringify(dsContratsConseils().get(${JSON.stringify(id)}))`));
    jeu.call('next_season', { confirmed: true });
    const contrat = JSON.parse(run(`JSON.stringify((() => {
      const p = club().players.find(q => q.id === ${JSON.stringify(id)});
      return p && { age: p.age, fin: p.contractEnd };
    })())`));
    assert.deepEqual(contrat, { age: 35, fin: 2 });
    assert.equal(conseil.conseil, 'prolonger', JSON.stringify(conseil));
  } finally {
    jeu.fermer();
  }
});
