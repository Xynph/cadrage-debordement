'use strict';
// Ancien direct (sans bancVersion) par le vrai chemin du worker : la projection du direct (match-direct.cjs) lit la
// feuille montrée avec le lecteur hôte du worker (worker.cjs, matchDirectReader). Ce lecteur doit dire que la rencontre
// est d'avant le banc v1, pour que l'entracte compte un rouge de 20 minutes comme un jaune, comme la feuille finale et
// comme main. (tests/stats-entracte-ancien-direct.cjs passe l'objet de la VM, pas ce lecteur.)
const assert = require('node:assert/strict');
const statsChemin = require.resolve('../native/engine/match-stats.cjs');
const stats = require(statsChemin);
// Témoin posé avant le chargement du worker : match-direct.cjs reçoit ce module et lui passe le lecteur du worker.
const vus = [];
require.cache[statsChemin].exports = Object.freeze({ ...stats, feuilleMontree(events, borne, rencontre, lire) {
  vus.push({ events, rencontre, lire });
  return stats.feuilleMontree(events, borne, rencontre, lire);
} });
const { ouvrir, creer, jusquAuMatch } = require('./helpers/carriere-monde.cjs');
const { skipMatchTalk } = require('./helpers/scene-match-talks.cjs');

const jeu = ouvrir({ hebdomadaire: true, testVm: true, matchResume: false });
const run = source => jeu.bridge.vm.run(source);
try {
  let model = jeu.regler(jusquAuMatch(jeu, creer(jeu)));
  if (!model.selection.valid) model = jeu.call('auto_lineup');
  run('globalThis.nativeBancVersion = 0');
  try { skipMatchTalk(jeu.call('begin_match'), jeu.call); } finally { run('delete globalThis.nativeBancVersion'); }
  assert.equal(run('S.live.bancVersion === undefined && !bancRules(S.live)'), true, 'ancien direct attendu');
  const id = JSON.parse(run(`JSON.stringify((() => {
    const l = S.live, side = l.userSide, sh = l.sheets[side], id = sh.on[10];
    if (!giveMatchCard(l, side, id, 'red20')) throw Error('rouge refusé');
    return id;
  })())`));
  const fin = JSON.parse(run(`JSON.stringify((f => [f.cartonsJaunes, f.cartonsRouges])(
    CDMatchStats.feuilleStatistiques(S.live.events, { ancienBanc: !bancRules(S.live) }).joueurs[${JSON.stringify(id)}]))`));
  assert.deepEqual(fin, [1, 0], 'feuille finale de l’ancien cadre : un jaune');
  vus.length = 0;
  jeu.call('snapshot');
  const dernier = vus.at(-1);
  assert.ok(dernier, 'la projection du direct lit la feuille montrée');
  assert.equal(typeof dernier.lire.attributs, 'function', 'lecteur hôte du worker');
  const entracte = stats.feuilleMontree(dernier.events, dernier.events.length, dernier.rencontre, dernier.lire).joueurs[id];
  assert.deepEqual([entracte.cartonsJaunes, entracte.cartonsRouges], fin, 'entracte du worker identique à la feuille finale');
  console.log('Ancien direct, lecteur du worker : l’entracte compte le rouge de 20 minutes comme un jaune.');
} finally {
  jeu.fermer();
}
