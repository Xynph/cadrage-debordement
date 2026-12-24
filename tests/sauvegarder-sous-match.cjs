'use strict';
// « Sauvegarder sous » (24/12/2026) : refusé pendant un match, comme la sauvegarde simple ; permis de nouveau après lui.
const assert = require('node:assert/strict');
const test = require('node:test');
const { ouvrir, creer, jusquAuMatch, jouerLeMatch } = require('./helpers/carriere-monde.cjs');
const { skipMatchTalk } = require('./helpers/scene-match-talks.cjs');
const { createBridge } = require('../native/engine/worker.cjs');
const slots = require('../native/engine/career-slots.cjs');

test('match Monde ouvert : « Sauvegarder sous » refusé, rien d’ajouté ; accepté une fois le match fini', t => {
  const jeu = ouvrir({ hebdomadaire: true, journal: true });
  t.after(() => jeu.fermer());
  const host = { bridge: jeu.bridge, options: { dataDir: jeu.dataDir }, create: createBridge };
  const sauver = nom => slots.command({ id: 9000, payload: { action: 'save_as', nom } }, host);
  assert.ok(jouerLeMatch(jeu, jusquAuMatch(jeu, creer(jeu)), { delegue: false }).live, 'match ouvert');
  const refus = sauver('En plein match');
  assert.equal(refus.ok, false);
  assert.match(refus.error, /pendant un match/);
  assert.deepEqual(refus.careerSlots.saved, []);
  skipMatchTalk(jeu.call('delegate'), jeu.call);
  jeu.regler(jeu.call('finish_round'));
  const fait = sauver('Après le match');
  assert.equal(fait.ok, true, fait.error);
  assert.deepEqual(fait.careerSlots.saved.map(e => e.nom), ['Après le match']);
});
