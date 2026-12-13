'use strict';
// Composition « comme FM » (03/12/2026), partie 10/12 : suites tests/feuille-fm*.cjs, aides dans helpers/feuille-fm-commun.cjs.
const { test } = require('node:test');
const { assert, createHash, M, skipMatchTalk, ventes, mutations, VIDE, run, lire, feuille, jeunes, creer, monde, JOUR_DU_MATCH, SANS_PILIER_GAUCHE, TEMOIN_MESSAGES } = require('./helpers/feuille-fm-commun.cjs');

test('Vides : un blessé à la séance est remplacé et le match part', () => monde({ hebdomadaire: true }, jeu => {
  M.jusquAuMatch(jeu, creer(jeu, 'vides'));
  const blesse = lire(jeu, 'S.lineup[0]');
  run(jeu, `{
    const seance=trainWeek;
    trainWeek=function(){
      const deja=S.trained;
      if(!deja)player(S.lineup[0]).injury=3;
      return seance();
    };
  }`);
  const r = jeu.brut('begin_match');
  assert.equal(r.ok, true, r.error);
  assert.ok(r.model.live, 'le staff a comblé le poste : coup d’envoi');
  assert.ok(!feuille(jeu).includes(blesse));
  assert.equal(r.model.meta.feuilleMessage, undefined);
}));
