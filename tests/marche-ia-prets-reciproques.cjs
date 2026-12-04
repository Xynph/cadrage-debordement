'use strict';
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const jeu = ouvrir({ seed: 4242, testVm: true, hebdomadaire: true, rapide: true });
let resultats;
try {
  creer(jeu);
  resultats = JSON.parse(jeu.bridge.vm.run(`JSON.stringify((() => {
    const [a, b] = S.worldMode.leagues.accession.members.filter(id => id !== S.club)
      .sort((x, y) => x - y).slice(0, 2).map(id => S.clubs[id]);
    aiRosterWageLimit = aiRosterLeagueCap = () => 52000;
    for (const c of S.clubs) for (const p of c.players) p.contractEnd = S.season + 1;
    a.cash = 0;
    b.cash = 3000000;
    const meilleur = c => c.players.filter(p => ![0, 1, 2].some(s => naturalSlot(p, s)))
      .sort((x, y) => aiRosterPriority(c, y) - aiRosterPriority(c, x) || x.id.localeCompare(y.id))[0];
    const deA = meilleur(a), deB = meilleur(b);
    const preter = (p, home, host, salaire) => {
      p.age = 24;
      p.salary = salaire;
      p.contractEnd = S.season;
      home.players = home.players.filter(q => q !== p);
      host.players.push(p);
      S.clubDirections.loans.push({ playerId: p.id, from: home.id, to: host.id, until: S.season });
    };
    preter(deA, a, b, 10000);
    preter(deB, b, a, 1000);
    const local = b.players.filter(p => p !== deA && ![0, 1, 2].some(s => naturalSlot(p, s)))
      .sort((x, y) => roleNote(y) - roleNote(x) || x.id.localeCompare(y.id))[0];
    Object.assign(local, { age: 24, salary: 4000, contractEnd: S.season });
    const masse = (joueurs, total) => joueurs.forEach((p, i) => {
      p.salary = Math.floor(total / joueurs.length) + Number(i < total % joueurs.length);
    });
    masse(a.players.filter(p => p !== deB), 43000);
    masse(b.players.filter(p => p !== deA && p !== local), 42000);
    const ids = [a.id, b.id, deA.id, deB.id, local.id];
    const avant = JSON.stringify(S);
    const rejouer = (inverse, retour) => {
      S = JSON.parse(avant);
      const [aId, bId, pa, pb, titulaire] = ids;
      const home = S.clubs[aId], host = S.clubs[bId];
      if (inverse) {
        Object.defineProperty(S.clubs, Symbol.iterator, { value: function* () {
          for (let i = this.length - 1; i >= 0; i--) yield this[i];
        } });
        S.clubDirections.loans.reverse();
      }
      if (retour) {
        // Après l'échéance, le retour de chaque prêt seul dépasserait 52 000 €.
        // À salaires inchangés, leur échange tient sous chacun des deux plafonds.
        S.season++;
        const entrant = home.players.find(p => p.id === pb);
        entrant.salary = 9600;
        entrant.contractEnd = S.season + 1;
        const sortant = host.players.find(p => p.id === pa);
        sortant.contractEnd = S.season + 1;
        masse(home.players.filter(p => p !== entrant), 42000);
        masse(host.players.filter(p => p !== sortant), 42400);
        nativeClubDirections._internal.returnLoans();
        return { deA: home.players.some(p => p.id === pa), deB: host.players.some(p => p.id === pb),
          prets: S.clubDirections.loans.length, masses: [aiRosterPayroll(home), aiRosterPayroll(host)] };
      }
      aiRosterContracts();
      return {
        paLibre: S.economy.freeAgents.some(p => p.id === pa),
        pbProlonge: S.aiRoster.events.some(e => e.clubId === bId && e.playerId === pb && e.kind === 'renew'),
        titulaire: host.players.find(p => p.id === titulaire)?.salary ?? null,
        cout: 3000000 - host.cash
      };
    };
    try {
      return { echeances: [rejouer(false, false), rejouer(true, false)],
        retours: [rejouer(false, true), rejouer(true, true)] };
    } finally { S = JSON.parse(avant); }
  })())`));
} finally {
  jeu.fermer();
}

test('Les prêteurs réciproques décident à l’échéance dans les deux ordres', () => {
  const attendu = { paLibre: true, pbProlonge: true, titulaire: 4200, cout: 10000 };
  assert.deepEqual(resultats.echeances, [attendu, attendu]);
});

test('Deux retours qui tiennent ensemble aboutissent dans les deux ordres', () => {
  const attendu = { deA: true, deB: true, prets: 0, masses: [52000, 52000] };
  assert.deepEqual(resultats.retours, [attendu, attendu]);
});
