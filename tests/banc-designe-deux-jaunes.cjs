'use strict';
// Banc v1, choix A : deux jaunes en première ligne, le staff rappelle le second désigné sur blessure et le manager
// choisit le premier. Le second reste désigné pour SON carton, et l'équipe revient à 14 puis à 15.
const assert = require('node:assert/strict');
const { ouvrir, creer, jusquAuMatch, jouerLeMatch } = require('./helpers/carriere-monde.cjs');

const jeu = ouvrir({ hebdomadaire: true, rapide: true, testVm: true, matchResume: false });
const run = source => jeu.bridge.vm.run(source);
try {
  jouerLeMatch(jeu, jusquAuMatch(jeu, creer(jeu, 0)), { delegue: false });
  const r = JSON.parse(run(`JSON.stringify((() => {
    const l = S.live, side = l.userSide, sh = l.sheets[side], M = matchIncidents();
    if (!bancRules(l)) throw Error('banc v1 attendu');
    if (l.incidentsVersion === undefined) { l.incidentsVersion = 1; l.incidents = []; }
    for (const id of sh.on) matchPlayer(l, side, id).condition = 100;
    l.minute = 10; if (!giveMatchCard(l, side, sh.on[0])) throw Error('jaune du pilier gauche refusé'); prepareFrontRows(l);
    l.minute = 12; if (!giveMatchCard(l, side, sh.on[2])) throw Error('jaune du pilier droit refusé'); prepareFrontRows(l);
    if (sh.front.held.length !== 2) throw Error('deux désignés attendus');
    const [premier, second] = sh.front.held.map(h => ({ ...h }));
    // Banc vidé par ailleurs : le staff ne peut rappeler que les deux désignés.
    const autres = sh.bench.filter(id => id !== premier.id && id !== second.id);
    for (const id of autres) matchPlayer(l, side, id).injury = 1;
    l.minute = 14;
    const x = M.start(l, side, 8, 'blessure');
    for (const id of autres) matchPlayer(l, side, id).injury = 0;
    if (!x || x.repl !== second.id || !l.incidentChoix?.options.includes(premier.id)) throw Error('le staff doit rappeler le second désigné');
    M.execute('match_incident_choice', { cle: l.incidentChoix.cle, id: premier.id });
    const garde = sh.front.held.map(h => ({ id: h.id, slot: h.slot, caseIndex: h.caseIndex }));
    const effectifs = [];
    for (const m of [20, 22]) {
      l.minute = m; sh.cards = sh.cards.filter(c => c.until > m); resolveFrontExpiries(l, side); prepareFrontRows(l);
      effectifs.push(activePlayers(l, side).length);
    }
    validateCareer(S);
    return { garde, attendu: [{ id: second.id, slot: second.slot, caseIndex: second.caseIndex }], effectifs };
  })())`));
  assert.deepEqual(r.garde, r.attendu, 'le second désigné reste rattaché à son propre carton');
  assert.deepEqual(r.effectifs, [14, 15], 'fin du 1er jaune : 14 ; fin du 2e : 15');
  console.log('Deux jaunes en première ligne, choix du manager : second désigné sur son carton, 14 puis 15.');
} finally {
  jeu.fermer();
}
