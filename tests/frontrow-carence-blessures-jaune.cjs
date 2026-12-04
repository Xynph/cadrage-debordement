'use strict';
// Banc v1 : deux piliers droits blessés sans faute (mêlées simulées), puis jaune au pilier gauche : 14, 13, puis 14.
// Décision du directeur (04/12/2026). Loi 3.17 (rugby d'élite) : un joueur « whose departure has caused the referee to
// order uncontested scrums cannot be replaced ». Guide World Rugby des mêlées simulées (mars 2020), scénario 1 :
// « The team plays with 14 players until the end of the game ». Grille World Rugby d'août 2025 : « Blessure due à un
// contact » × « Blessure due à un contact » = 14 ; × « Carton jaune » = 13.
const assert = require('node:assert/strict');
const { ouvrir, creer, jusquAuMatch, jouerLeMatch } = require('./helpers/carriere-monde.cjs');

const jeu = ouvrir({ hebdomadaire: true, rapide: true, testVm: true, matchResume: false });
const run = source => jeu.bridge.vm.run(source);
try {
  jouerLeMatch(jeu, jusquAuMatch(jeu, creer(jeu, 0)), { delegue: false });
  const r = JSON.parse(run(`JSON.stringify((() => {
    const l = S.live, side = l.userSide, sh = l.sheets[side], M = matchIncidents(), out = [];
    if (!bancRules(l)) throw Error('banc v1 attendu');
    if (l.incidentsVersion === undefined) { l.incidentsVersion = 1; l.incidents = []; }
    for (const id of sh.on) matchPlayer(l, side, id).condition = 100;
    l.minute = 5; if (!M.start(l, side, 2, 'blessure')) throw Error('1re blessure refusée'); prepareFrontRows(l);
    l.minute = 7; if (!M.start(l, side, 2, 'blessure')) throw Error('2e blessure refusée'); prepareFrontRows(l);
    if (!sh.front.uncontested) throw Error('mêlées simulées attendues');
    out.push(activePlayers(l, side).length);
    l.minute = 10; if (!giveMatchCard(l, side, sh.on[0])) throw Error('jaune refusé'); prepareFrontRows(l);
    out.push(activePlayers(l, side).length);
    l.minute = 20; sh.cards = sh.cards.filter(c => c.until > 20); resolveFrontExpiries(l, side); prepareFrontRows(l);
    out.push(activePlayers(l, side).length);
    validateCareer(S);
    return out;
  })())`));
  assert.deepEqual(r, [14, 13, 14], 'blessures : 14 ; jaune : 13 ; fin du jaune : 14');
  console.log('Carence sur blessures puis jaune : 14, 13, puis 14 à la fin du jaune.');
} finally {
  jeu.fermer();
}
