'use strict';

// Ce que « Signer les renforts » propose est accepté : un joueur libre suspendu n'est jamais proposé comme joker (la
// feuille le refusait), et quand le staff tient la feuille les recrues y prennent les places annoncées.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, jusquAuMatch } = require('./helpers/carriere-monde.cjs');

test('Monde, effectif trop court : les jokers proposés complètent la feuille et jouent', () => {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true });
  try {
    let m = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 29, feuille: 'staff' }));
    m = jusquAuMatch(jeu, m);
    const lire = e => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + e + ')'));
    // Vingt et un joueurs disponibles, première ligne doublée : les places 22 et 23 restent vides.
    lire(`(() => {
      const par = [...club().players].sort((a, b) => b.rating - a.rating), garder = new Set();
      for (const i of [0, 1, 2]) par.filter(p => p.pos === POS[i]).slice(0, 2).forEach(p => garder.add(p.id));
      for (const p of par) if (garder.size < 21) garder.add(p.id);
      for (const p of club().players) { p.injury = 0; p.suspension = garder.has(p.id) ? 0 : 3; }
      return 1;
    })()`);
    m = jeu.call('auto_lineup');
    assert.deepEqual(m.selection.coverage?.slots, [22, 23]);
    // Le premier joker du devis est suspendu : il ne doit plus être proposé.
    const suspendu = m.selection.coverage.contracts[0].id;
    lire(`(() => { for (const p of [...S.economy.freeAgents, ...S.market]) if (p.id === ${JSON.stringify(suspendu)}) p.suspension = 2; return 1; })()`);
    const devis = jeu.call('snapshot').selection.coverage;
    assert.ok(devis.contracts.every(c => c.joker && c.id !== suspendu), 'aucun suspendu au devis');
    m = jeu.call('promote_cover', { confirmed: true, expectedSlots: devis.slots,
      expectedTotalWeeklySalary: devis.totalWeeklySalary, expectedContracts: devis.contracts });
    assert.equal(m.selection.valid, true, m.selection.errors.join(' '));
    const signes = devis.contracts.map(c => c.id);
    assert.deepEqual(m.selection.slots.slice(21).map(s => s.playerId), signes, 'aux places annoncées');
    jeu.call('begin_match');
    const feuille = lire('[...S.live.sheets[S.live.userSide].on, ...S.live.sheets[S.live.userSide].bench]');
    assert.equal(new Set(feuille).size, 23);
    assert.ok(signes.every(id => feuille.includes(id)), 'les recrues jouent');
  } finally {
    jeu.fermer();
  }
});
