'use strict';

const assert = require('node:assert/strict');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const jeu = ouvrir({ testVm: true, hebdomadaire: true, rapide: true });
try {
  creer(jeu, 5);
  const { vm } = jeu.bridge;
  const { club, bilans } = JSON.parse(vm.run(`JSON.stringify((() => {
    const hote = S.clubs.find(c => c.id !== S.club && c.players.length > 2);
    const preteur = S.clubs.find(c => c.id !== S.club && c.id !== hote.id);
    const joueurs = hote.players.slice(0, 3);
    const [prete, sansNom, bilanPartiel] = joueurs;
    const ligue = CDWorldCareer.leagueId(S, hote.id);
    S.matchNotes = {
      version: 2, saison: S.season,
      joueurs: Object.fromEntries(joueurs.map(p => [p.id, { s: [16, 1168, 1280, 3, 32, 90, 2], f: [73] }])),
      detail: {}, passees: {}, confiance: {}, semaine: null, recompenses: [], dernier: null,
      reg: { [ligue]: Object.fromEntries(joueurs.map(p => [p.id, [p === bilanPartiel ? 15 : 16, 1168, 1280, 3, 0, 0, hote.id]])) },
      regJ: { [ligue]: 16 }, equipes: {}, saisons: [],
    };
    hote.players = hote.players.filter(p => !joueurs.includes(p));
    // Au retour d'un prêt résilié, le club contractuel peut différer de l'équipe des matchs notés.
    prete.formerClub = preteur.name;
    sansNom.formerClub = bilanPartiel.formerClub = '';
    for (const p of joueurs) p.contractEnd = null;
    S.economy.freeAgents = joueurs;
    S.season++;
    CDMatchNotes.rollover(S);
    return { club: hote.id, bilans: joueurs.map(p => S.matchNotes.passees[p.id][0][1]) };
  })())`));
  assert.deepEqual(bilans, [club, club, -1], 'club des matchs prouvé pour les bilans complets, inconnu si une rencontre manque');
  console.log('OK match-notes-club-joueur-libre — club du bilan prouvé, origine incertaine préservée');
} finally {
  jeu.fermer();
}
