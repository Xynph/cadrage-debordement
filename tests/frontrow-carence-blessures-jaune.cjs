'use strict';
// Banc v1 : deux piliers droits blessés (mêlées simulées sans carton), puis jaune au pilier gauche. Pendant le jaune,
// la carence retire un joueur de plus (13) ; à la fin du jaune plus aucun carton n'est en cours, l'équipe revient à 15.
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
  assert.deepEqual(r, [15, 13, 15], 'blessures : 15 ; jaune : 13 ; fin du jaune : 15');
  console.log('Carence sur blessures puis jaune : 15, 13, puis retour à 15 à la fin du jaune.');
} finally {
  jeu.fermer();
}
