'use strict';

const assert = require('node:assert/strict');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const { signerExport } = require('./helpers/signature-export.cjs');

const jeu = ouvrir({ testVm: true, hebdomadaire: true, rapide: true });
try {
  creer(jeu, 5);
  const { vm } = jeu.bridge;
  const ancienClub = vm.run('S.clubs.find(c => c.id !== S.club && c.players.length > 0).id');
  const id = vm.run(`S.clubs[${ancienClub}].players[0].id`);
  const joueur = JSON.stringify(id);
  const ancienNom = vm.run(`S.clubs[${ancienClub}].name`);

  // Reprise d'un export au format ancien des notes (v1 et sept totaux).
  const sauvegarde = JSON.parse(jeu.call('export').meta.exportText);
  sauvegarde.state.matchNotes = {
    version: 1, saison: 1,
    joueurs: { [id]: { s: [16, 1168, 1280, 3, 32, 90, 2], f: [73] } },
    detail: {}, passees: {}, confiance: {}, semaine: null, recompenses: [], dernier: null,
  };
  jeu.call('import', { text: signerExport(sauvegarde, vm) });
  assert.equal(vm.run(`CDMatchNotes.moyenne(${joueur})`), 7.3, 'la reprise conserve les notes de l’ancien format');

  // On place cette fin de saison en S5 et on injecte l'état observé à la clôture du contrat.
  vm.run(`(() => {
    S.season = S.matchNotes.saison = 5;
    S.matchNotes.passees[${joueur}] = [[4, ${ancienClub}, 12, 68, 0, 0]];
    const ancien = S.clubs[${ancienClub}];
    const p = ancien.players.find(p => p.id === ${joueur});
    ancien.players = ancien.players.filter(q => q !== p);
    p.formerClub = ancien.name;
    p.contractEnd = null;
    S.economy.freeAgents.push(p);
    S.season = 6;
    CDMatchNotes.rollover(S);
  })()`);
  const libre = vm.run(`JSON.stringify({
    saisons: S.matchNotes.passees[${joueur}] ?? null,
    moyenne: CDMatchNotes.moyenne(${joueur}),
  })`);

  vm.run(`(() => {
    const p = S.economy.freeAgents.find(p => p.id === ${joueur});
    S.economy.freeAgents = S.economy.freeAgents.filter(q => q !== p);
    p.contractEnd = 8;
    S.clubs[S.club].players.push(p);
  })()`);
  const recrue = JSON.parse(vm.run(`JSON.stringify(CDMatchNotes.project().joueurs[${joueur}])`));
  assert.deepEqual(JSON.parse(libre), {
    saisons: [[4, ancienClub, 12, 68, 0, 0], [5, ancienClub, 16, 73, 3, 2, 32, 90]],
    moyenne: 7.3,
  }, 'les bilans du joueur et la moyenne précédente restent disponibles chez les agents libres');
  assert.equal(recrue.matchs, 0, 'les compteurs de la saison en cours sont remis à zéro');
  assert.deepEqual(recrue.saisons.at(-1), {
    // clubId : identifiant du club de la saison, lu par le tableau « Carrière au club » (parcours du joueur, 20/12/2026).
    saison: 5, clubId: ancienClub, club: ancienNom, matchs: 16, moyenne: 7.3, essais: 3, hommeDuMatch: 2, plaquages: 32, metres: 90,
  });
  assert.equal(vm.run(`CDMatchNotes.moyenne(${joueur})`), 7.3, 'la recrue retrouve sa moyenne de référence');
  assert.equal(vm.run('CDMatchNotes.validate(S)'), true);
  console.log('OK match-notes-agents-libres — reprise v1, 16 matchs, ancien club et moyenne 7,3');
} finally {
  jeu.fermer();
}
