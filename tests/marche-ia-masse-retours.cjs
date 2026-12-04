'use strict';
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const jeu = ouvrir({ seed: 4242, testVm: true, hebdomadaire: true, rapide: true });
let resultats, creditRetour;
try {
  creer(jeu);
  creditRetour = JSON.parse(jeu.bridge.vm.run(`JSON.stringify((() => {
    const avant = JSON.stringify(S);
    try {
      const preteur = S.clubs[S.worldMode.leagues.prem.members.find(id => id !== S.club)];
      const hote = S.clubs[S.worldMode.leagues.champ.members.find(id => id !== S.club)];
      const p = academyPlayer(preteur.id, 4, S.season, 77, false, preteur);
      Object.assign(p, { age: 21, salary: 3000, contractEnd: S.season + 2, academy: false });
      hote.players.forEach(q => { q.salary = 1000; });
      hote.players.push(p);
      const plafondAvant = aiRosterLeagueCap(preteur), masse = plafondAvant - 1000;
      preteur.players.forEach((q, i) => {
        q.salary = Math.floor(masse / preteur.players.length) + Number(i < masse % preteur.players.length);
      });
      S.clubDirections.loans.push({ playerId: p.id, from: preteur.id, to: hote.id, until: S.season });
      S.season++;
      nativeClubDirections._internal.returnLoans();
      return { rentre: preteur.players.includes(p), margeAvantCredit: plafondAvant - aiRosterPayroll(preteur),
        sousPlafond: aiRosterPayroll(preteur) <= aiRosterLeagueCap(preteur) };
    } finally { S = JSON.parse(avant); }
  })())`));
  resultats = JSON.parse(jeu.bridge.vm.run(`JSON.stringify((() => {
    const [a, b, c, d] = S.worldMode.leagues.accession.members.filter(id => id !== S.club)
      .slice(0, 4).map(id => S.clubs[id]);
    aiRosterWageLimit = aiRosterLeagueCap = () => 52000;
    for (const club of S.clubs) for (const p of club.players) p.contractEnd = S.season + 1;
    const meilleur = club => club.players.filter(p => ![0, 1, 2].some(s => naturalSlot(p, s)))
      .sort((x, y) => roleNote(y) - roleNote(x) || x.id.localeCompare(y.id))[0];
    const preter = (home, host, echu) => {
      const p = meilleur(home);
      Object.assign(p, { salary: 10000, age: 24, contractEnd: S.season + Number(!echu) });
      home.players = home.players.filter(q => q !== p);
      host.players.push(p);
      S.clubDirections.loans.push({ playerId: p.id, from: home.id, to: host.id, until: S.season });
      home.cash = host.cash = 3000000;
      return p;
    };
    const masse = (joueurs, total) => joueurs.forEach((p, i) => {
      p.salary = Math.floor(total / joueurs.length) + Number(i < total % joueurs.length);
    });
    const local = (club, joueurs) => {
      const p = meilleur({ players: joueurs });
      Object.assign(p, { salary: 4000, age: 24, contractEnd: S.season });
      masse(joueurs.filter(q => q !== p), 38500);
      return p;
    };
    const aRenouveler = preter(a, b, true);
    masse(a.players, 36000);
    const chezHote = local(b, b.players.filter(p => p !== aRenouveler));
    const sousContrat = preter(c, d, false), chezPreteur = local(c, c.players);

    aiRosterContracts();
    const decision = (club, p) => club.players.includes(p) ? p.salary : null;
    const decisions = [decision(b, chezHote), decision(c, chezPreteur)];
    S.season++;
    nativeClubDirections._internal.returnLoans();
    return {
      renouvele: { titulaire: decisions[0], prete: decision(a, aRenouveler), masseHote: aiRosterPayroll(b) },
      valide: { titulaire: decisions[1], prete: decision(c, sousContrat), massePreteur: aiRosterPayroll(c) }
    };
  })())`));
} finally {
  jeu.fermer();
}

test('Le salaire du prêt renouvelé qui rentre libère la marge de son ancien hôte', () => {
  assert.deepEqual(resultats.renouvele, { titulaire: 4200, prete: 10400, masseHote: 42700 });
});

test('Le prêteur provisionne aussi le retour déjà sous contrat', () => {
  assert.deepEqual(resultats.valide, { titulaire: 3500, prete: 10000, massePreteur: 52000 });
});

test('Le plafond du prêteur inclut le crédit de formation du joueur rentré', () => {
  assert.deepEqual(creditRetour, { rentre: true, margeAvantCredit: -2000, sousPlafond: true });
});
