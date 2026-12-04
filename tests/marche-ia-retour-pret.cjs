'use strict';
const assert = require('node:assert/strict');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const jeu = ouvrir({ seed: 4242, testVm: true, hebdomadaire: true, leanModel: true });
try {
  creer(jeu);
  const lire = source => JSON.parse(jeu.bridge.vm.run(`JSON.stringify(${source})`));
  const pret = lire(`(() => {
    const preteur = S.clubs[S.worldMode.leagues.elite.members.find(id => id !== S.club)];
    const hote = S.clubs[S.worldMode.leagues.accession.members.find(id => id !== S.club)];
    for (const c of S.clubs) for (const p of c.players) {
      if (p.contractEnd <= S.season) p.contractEnd = S.season + 1;
    }
    for (const p of preteur.players) p.salary = 1000;
    const joueur = preteur.players.slice().sort((a, b) => roleNote(b) - roleNote(a))[0];
    Object.assign(joueur, { age: 22, salary: 4000, contractEnd: S.season });
    preteur.players = preteur.players.filter(p => p !== joueur);
    hote.players.push(joueur);
    preteur.cash = hote.cash = 3000000;
    const pret = { playerId: joueur.id, from: preteur.id, to: hote.id, until: S.season };
    S.clubDirections.loans.push(pret);
    return pret;
  })()`);

  const etat = () => lire(`(() => {
    const { playerId, from, to } = ${JSON.stringify(pret)};
    const clubs = S.clubs.flatMap(c => c.players.filter(p => p.id === playerId)
      .map(p => ({ club: c.id, salaire: p.salary, echeance: p.contractEnd })));
    return {
      clubs,
      prets: S.clubDirections.loans.filter(l => l.playerId === playerId),
      libre: S.economy.freeAgents.some(p => p.id === playerId),
      tresoreries: [S.clubs[from].cash, S.clubs[to].cash],
      decisions: S.aiRoster.events.filter(e => e.playerId === playerId)
        .map(e => ({ club: e.clubId, type: e.kind }))
    };
  })()`);

  assert.equal(jeu.bridge.vm.run('aiRosterContracts()'), true);
  const prolonge = {
    clubs: [{ club: pret.to, salaire: 4200, echeance: pret.until + 2 }],
    prets: [pret],
    libre: false,
    tresoreries: [2992000, 3000000],
    decisions: [{ club: pret.from, type: 'renew' }]
  };
  assert.deepEqual(etat(), prolonge, 'le prêteur prolonge le contrat et le joueur finit son prêt');
  jeu.bridge.vm.run('nativeClubDirections._internal.returnLoans();');
  assert.deepEqual(etat(), prolonge, 'le retour attend la fin du prêt');

  // On rend le prêt échu dans la fixture, sans jouer une saison entière.
  // Le calendrier et son palmarès restent cohérents pour la validation du réimport.
  jeu.bridge.vm.run(`S.clubDirections.loans.find(l => l.playerId === ${JSON.stringify(pret.playerId)}).until--;
    nativeClubDirections._internal.returnLoans();`);
  const retour = { ...prolonge, clubs: [{ ...prolonge.clubs[0], club: pret.from }], prets: [] };
  assert.deepEqual(etat(), retour, 'le joueur revient une seule fois chez le prêteur avec son contrat prolongé');

  const sauvegarde = jeu.call('export').meta.exportText;
  jeu.bridge.vm.run(`{
    const pret = ${JSON.stringify(pret)}, preteur = S.clubs[pret.from], hote = S.clubs[pret.to];
    const joueur = preteur.players.find(p => p.id === pret.playerId);
    preteur.players = preteur.players.filter(p => p !== joueur);
    hote.players.push(joueur);
    S.clubDirections.loans.push(pret);
  }`);
  assert.deepEqual(etat(), prolonge, 'la carrière courante retrouve le prêt actif avant le réimport');
  jeu.call('import', { text: sauvegarde });
  assert.deepEqual(etat(), retour, 'le réimport conserve le retour, le contrat et la trésorerie');
  jeu.bridge.vm.run('nativeClubDirections._internal.returnLoans();');
  assert.deepEqual(etat(), retour, 'le retour ne se rejoue pas après réimport');

  console.log('marché IA, prêt prolongé côté contrat, retour et réimport : OK');
} finally {
  jeu.fermer();
}
