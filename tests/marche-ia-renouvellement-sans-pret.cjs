'use strict';
const assert = require('node:assert/strict');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const jeu = ouvrir({ seed: 4242, testVm: true, hebdomadaire: true, rapide: true });
try {
  creer(jeu);
  const resultat = JSON.parse(jeu.bridge.vm.run(`JSON.stringify((() => {
    const c = S.clubs[S.worldMode.leagues.elite.members.find(id => id !== S.club)];
    for (const club of S.clubs) for (const p of club.players) p.contractEnd = S.season + 1;
    const pilier = c.players.filter(p => naturalSlot(p, 0)).sort((a, b) => roleNote(b) - roleNote(a))[0];
    c.players = c.players.filter(p => p === pilier || !naturalSlot(p, 0));
    const partant = c.players.filter(p => p !== pilier && aiRosterReleasable(c, p, new Set()))
      .sort((a, b) => roleNote(a) - roleNote(b) || a.id.localeCompare(b.id))[0];
    Object.assign(pilier, { age: 24, salary: 10000, contractEnd: S.season });
    Object.assign(partant, { age: 33, salary: 10000 });
    c.cash = 3000000;
    const plafond = aiRosterLeagueCap(c);
    const autres = c.players.filter(p => p !== pilier && p !== partant), reste = plafond - 9000;
    autres.forEach((p, i) => { p.salary = Math.floor(reste / autres.length) + Number(i < reste % autres.length); });
    const ecart = aiRosterPayroll(c) - plafond;
    aiRosterContracts();
    return {
      ecart, prets: S.clubDirections.loans.length, salaire: c.players.find(p => p.id === pilier.id)?.salary ?? null,
      partant: S.economy.freeAgents.some(p => p.id === partant.id),
      masseAuPlafond: aiRosterPayroll(c) === plafond, cout: 3000000 - c.cash
    };
  })())`));
  assert.deepEqual(resultat, { ecart: 11000, prets: 0, salaire: 9000, partant: true, masseAuPlafond: true, cout: 20000 });
  console.log('Renouvellement sans prêt après une libération : OK');
} finally {
  jeu.fermer();
}
