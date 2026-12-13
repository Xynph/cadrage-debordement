'use strict';
const assert = require('node:assert/strict');
const { context } = require('./monde-harness.cjs');

const jeu = context(4242, { club: 102 }).toMatch();
try {
  // Chemin d'un direct Monde antérieur au pilotage. La fenêtre Équipe demande une
  // pause pour envoyer le changement, mais le manager consulte le banc dès le direct.
  jeu.run('beginMatch(); delete S.live.pilotage; delete S.live.pilotageVersion;');
  const { live } = jeu.command('snapshot');
  assert.equal(live.paused, false);
  assert.equal(live.finished, false);
  assert.equal(live.pilotage, undefined);
  const attendus = JSON.parse(jeu.run(`JSON.stringify(S.live.sheets[S.live.userSide].on.map((_, slot) =>
    eligibleChanges(S.live, S.live.userSide, slot).map(p => p.id)))`));
  assert.ok(attendus[0].length > 0, 'un pilier de réserve peut entrer au n°1');
  assert.ok(attendus[0].some(id => !attendus[1].includes(id)), 'un pilier ne peut pas couvrir tous les postes');
  for (const { slot, eligibleIds, inIds } of live.substitutions) {
    assert.deepEqual(eligibleIds ?? inIds, attendus[slot], 'disponibilité du banc au poste ' + (slot + 1));
    assert.deepEqual(inIds, [], 'commande de remplacement fermée tant que le match tourne sans pilotage');
  }
  jeu.run('pauseMatch()');
  const pause = jeu.command('snapshot').live;
  assert.deepEqual(pause.substitutions.map(s => s.inIds), attendus, 'mêmes joueurs autorisés une fois en pause');
  console.log('Banc du direct sans pilotage : joueurs disponibles par poste et remplacement en pause PASS');
} finally {
  jeu.close();
}
