'use strict';
// Une blessure connue sans être comptée (ancienne sauvegarde, reliquat reporté à la bascule) qui se prolonge
// ajoute ses semaines au bilan de la saison, sans compter une blessure de plus (règle de blessures-saison.cjs).
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { factory } = require('../native/engine/blessures-saison.cjs');

const carriere = (saison, injury) => ({ season: saison, club: 0, clubs: [{ players: [{ id: 'p1', injury }, { id: 'p2', injury: 0 }] }] });

test('ancienne sauvegarde : la semaine ajoutée à une blessure connue entre au bilan', () => {
  const d = factory(), s = carriere(1, 3);
  d.releve(s);
  assert.deepEqual(s.blessuresSaison.ouvertes.p1, [3, 3]);
  assert.equal(s.blessuresSaison.semaines, 0);
  s.clubs[0].players[0].injury = 4;
  d.releve(s);
  assert.equal(s.blessuresSaison.nombre, 0);
  assert.equal(s.blessuresSaison.semaines, 1);
  assert.deepEqual(s.blessuresSaison.joueurs.p1, [0, 1]);
  assert.deepEqual(s.blessuresSaison.ouvertes.p1, [4, 4]);
  assert.equal(d.validate(s), true);
});

test('reliquat reporté à la bascule : la prolongation compte ses semaines, pas un incident', () => {
  const d = factory(), s = carriere(2, 2);
  d.reporter(s);
  s.clubs[0].players[0].injury = 3;
  d.releve(s);
  assert.equal(s.blessuresSaison.nombre, 0);
  assert.equal(s.blessuresSaison.semaines, 1);
  assert.deepEqual(s.blessuresSaison.joueurs.p1, [0, 1]);
  assert.equal(d.validate(s), true);
});
