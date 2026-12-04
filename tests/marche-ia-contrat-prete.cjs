'use strict';
const assert = require('node:assert/strict');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const jeu = ouvrir({ seed: 4242, testVm: true, hebdomadaire: true, rapide: true });
try {
  creer(jeu);
  const resultat = JSON.parse(jeu.bridge.vm.run(`JSON.stringify((()=>{
    S.season = 7; // 2032-33, dernière année du contrat et du prêt reconduit.
    for (const c of S.clubs) for (const p of c.players) p.contractEnd = S.season + 1;
    const configurerPret = (indice, tresorerie) => {
      const preteur = S.clubs[S.worldMode.leagues.elite.members.filter(id => id !== S.club)[indice]];
      const hote = S.clubs[S.worldMode.leagues.accession.members.filter(id => id !== S.club)[indice]];
      for (const c of [preteur, hote]) for (const p of c.players) p.salary = 1000;
      const joueur = preteur.players.slice().sort((a, b) => roleNote(b) - roleNote(a))[0];
      Object.assign(joueur, { age: 22, salary: 4000, contractEnd: S.season });
      preteur.players = preteur.players.filter(p => p !== joueur);
      hote.players.push(joueur);
      const pret = { playerId: joueur.id, from: preteur.id, to: hote.id, until: S.season };
      S.clubDirections.loans.push(pret);
      preteur.cash = tresorerie;
      hote.cash = 3000000;
      return () => ({
        debitPreteur: tresorerie - preteur.cash,
        debitHote: 3000000 - hote.cash,
        echeance: joueur.contractEnd,
        heberge: hote.players.includes(joueur),
        enPret: S.clubDirections.loans.includes(pret),
        libre: S.economy.freeAgents.some(p => p.id === joueur.id),
        decisions: S.aiRoster.events.filter(e => e.playerId === joueur.id)
          .map(e => ({ club: e.clubId === preteur.id ? 'preteur' : 'hote', type: e.kind }))
      });
    };
    const prolonge = configurerPret(0, 3000000);
    const refuse = configurerPret(1, 0);
    aiRosterContracts();
    return { prolonge: prolonge(), refuse: refuse() };
  })())`));
  assert.equal(resultat.prolonge.debitHote, 0, 'le club hôte ne paie pas la prolongation');
  assert.deepEqual(resultat.prolonge, {
    debitPreteur: 8000, debitHote: 0, echeance: 9, heberge: true, enPret: true, libre: false,
    decisions: [{ club: 'preteur', type: 'renew' }]
  });
  assert.deepEqual(resultat.refuse, {
    debitPreteur: 0, debitHote: 0, echeance: null, heberge: false, enPret: false, libre: true,
    decisions: [{ club: 'preteur', type: 'release' }]
  }, 'un refus du prêteur libère le joueur et met fin au prêt');
  console.log('marché IA, contrat du joueur prêté décidé et payé par le prêteur : OK');
} finally {
  jeu.fermer();
}
