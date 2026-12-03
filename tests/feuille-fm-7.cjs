'use strict';
// Composition « comme FM » (03/12/2026), partie 7/12 : suites tests/feuille-fm*.cjs, aides dans helpers/feuille-fm-commun.cjs.
const { test } = require('node:test');
const { assert, createHash, M, skipMatchTalk, ventes, mutations, VIDE, run, lire, feuille, jeunes, creer, monde, JOUR_DU_MATCH, SANS_PILIER_GAUCHE, TEMOIN_MESSAGES } = require('./helpers/feuille-fm-commun.cjs');

test('Manuel : un match délégué avec la composition confiée laisse la délégation durable fausse et la feuille suivante au manager', () => monde({ hebdomadaire: true }, jeu => {
  let model = M.jusquAuMatch(jeu, creer(jeu, 'manuel'));
  model = jeu.call('auto_lineup'); // le manager compose lui-même
  assert.equal(model.selection.valid, true);
  assert.equal(model.decisions.delegation.lineup, false);
  const composee = feuille(jeu);
  // Match délégué, case « composition » cochée (matchLineup), joué jusqu'au bout.
  model = skipMatchTalk(jeu.call('begin_match', { delegated: true, composition: true }), jeu.call);
  assert.ok(model.live, 'coup d’envoi délégué');
  model = skipMatchTalk(jeu.call('delegate'), jeu.call);
  model = jeu.regler(jeu.call('finish_round'));
  assert.equal(model.live ?? null, null, 'match terminé');
  assert.equal(model.meta.feuilleMode, 'manuel');
  assert.equal(model.decisions.delegation.lineup, false, 'délégation durable toujours fausse');
  assert.equal(run(jeu, 'S.manager.delegation.lineup'), false);
  // Jusqu'au match suivant (séances et clôtures comprises) : le staff n'écrit rien, seuls des indisponibles sortent.
  model = M.jusquAuMatch(jeu, model);
  const suivante = feuille(jeu);
  suivante.forEach((id, i) => assert.ok(id === null || id === composee[i], 'place ' + i + ' : ' + composee[i] + ' → ' + id));
  assert.deepEqual(jeunes(jeu), []);
  assert.equal(model.meta.feuilleMode, 'manuel');
  assert.equal(model.decisions.delegation.lineup, false);
}));
