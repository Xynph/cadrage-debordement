'use strict';
// Le 252–0 dans l’archive des duels. Intersaison : confrontations-sauvegarde-monde.cjs.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { finirSaison } = require('./helpers/fin-saison-duels.cjs');
const { monde, reprendreExport } = require('./helpers/confrontations-sauvegarde.cjs');

test('Monde : un 252–0 accepté par la base passe aussi dans l’archive des duels', t => {
  const jeu = monde(t);
  const { score } = require('./fixtures/confrontations-base-monde.json');
  const vm = jeu.bridge.vm;
  finirSaison(vm, { scoreAncien: score });
  assert.equal(reprendreExport(jeu).meta.season, 1, 'l’historique de la reprise est accepté');
  assert.equal(vm.run(`S.history.find(r => r.fixtureId === ${JSON.stringify(score.fixtureId)}).score[0]`), 252);
  const suite = jeu.brut('next_season', { confirmed: true });
  assert.equal(suite.ok, true, suite.error);
  assert.equal(reprendreExport(jeu).meta.season, 2);
  const fiche = jeu.call('club_sheet', { club: score.pair[1] }).clubSheet.headToHead;
  const archive = fiche.last.find(r => r.fixtureId === score.fixtureId);
  assert.deepEqual([archive.for, archive.against], [252, 0]);
});
