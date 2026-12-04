'use strict';
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const jeu = ouvrir({ seed: 4242, testVm: true, hebdomadaire: true, leanModel: true });
let pret, renouvele, recharge, rechargeRenouvele, retour, secondPassage;
try {
  creer(jeu);
  const lire = source => JSON.parse(jeu.bridge.vm.run(`JSON.stringify(${source})`));
  pret = lire(`(() => {
    const preteur = S.clubs[S.worldMode.leagues.elite.members.find(id => id !== S.club)];
    const hote = S.clubs[S.worldMode.leagues.accession.members.find(id => id !== S.club)];
    for (const c of S.clubs) for (const p of c.players) {
      if (p.contractEnd <= S.season) p.contractEnd = S.season + 1;
    }
    for (const p of preteur.players) p.salary = 1000;
    const joueur = preteur.players.slice().sort((a, b) => roleNote(b) - roleNote(a) || a.id.localeCompare(b.id))[0];
    Object.assign(joueur, { age: 22, salary: 4000, contractEnd: S.season });
    preteur.players = preteur.players.filter(p => p !== joueur);
    hote.players.push(joueur);
    preteur.cash = hote.cash = 3000000;
    const l = { playerId: joueur.id, from: preteur.id, to: hote.id, until: S.season };
    S.clubDirections.loans.push({ ...l, until: l.until + 1 }, l);
    return l;
  })()`);

  const etat = () => lire(`(() => {
    const { playerId } = ${JSON.stringify(pret)};
    return {
      clubs: S.clubs.flatMap(c => c.players.filter(p => p.id === playerId)
        .map(p => ({ club: c.id, salaire: p.salary, echeance: p.contractEnd }))),
      prets: S.clubDirections.loans.filter(l => l.playerId === playerId),
      libre: S.economy.freeAgents.some(p => p.id === playerId),
      decisions: S.aiRoster.events.filter(e => e.playerId === playerId)
        .map(e => ({ club: e.clubId, type: e.kind }))
    };
  })()`);

  assert.equal(etat().prets.length, 2, 'ancienne carrière avec deux lignes actives avant échéance');
  const sauvegarde = jeu.call('export').meta.exportText;
  assert.equal(jeu.bridge.vm.run('aiRosterContracts()'), true);
  renouvele = etat();

  jeu.call('import', { text: sauvegarde });
  recharge = etat();
  assert.equal(jeu.bridge.vm.run('aiRosterContracts()'), true);
  rechargeRenouvele = etat();
  // Avance directement à la semaine de retour, sans simuler tous les matchs de la saison.
  jeu.bridge.vm.run('S.season++; nativeClubDirections._internal.returnLoans();');
  retour = etat();
  jeu.bridge.vm.run('nativeClubDirections._internal.returnLoans();');
  secondPassage = etat();
} finally {
  jeu.fermer();
}

const decision = [{ club: pret.from, type: 'renew' }];
test('La prolongation du contrat reste inscrite sur un seul prêt', () => {
  assert.deepEqual(renouvele, {
    clubs: [{ club: pret.to, salaire: 4200, echeance: pret.until + 2 }],
    prets: [pret], libre: false, decisions: decision
  });
});

test('Le réimport ne touche pas aux prêts ; la prochaine décision de contrat rétablit une seule ligne', () => {
  assert.deepEqual(recharge, {
    clubs: [{ club: pret.to, salaire: 4000, echeance: pret.until }],
    prets: [{ ...pret, until: pret.until + 1 }, pret], libre: false, decisions: []
  });
  assert.deepEqual(rechargeRenouvele, renouvele);
});

test('Le retour retire le prêt sans laisser de ligne qui immobilise le joueur', () => {
  assert.deepEqual(retour, {
    clubs: [{ club: pret.from, salaire: 4200, echeance: pret.until + 2 }],
    prets: [], libre: false, decisions: decision
  });
  assert.deepEqual(secondPassage, retour, 'aucun second retour');
});
