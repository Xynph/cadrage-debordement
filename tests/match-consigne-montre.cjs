'use strict';
// « Jouer la montre » fait encaisser moins de points. Exigence sortie de match-consignes-direct.cjs, inchangée (écart < 0), mais
// jugée sur 960 matchs au lieu de 192 (accord de Léo, 31/12/2026) : l'effet est d'environ −0,7 point pour ±0,4 de hasard
// sur 192 matchs, et le signe tombait au tirage dès qu'un effectif changeait ailleurs dans le Monde.
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { mesurer } = require('./helpers/consignes-direct.cjs');

test('Jouer la montre à la 50e : moins de points encaissés, sur 960 matchs', { timeout: 1800000 }, () => {
  const R = mesurer({ finDeMatch: ['montre'] }, 40), base = R.base, montre = R['finDeMatch=montre'];
  assert.equal(base.length, 960);
  assert.ok(montre.every((x, i) => x.ok && x.avant === base[i].avant), 'consigne posée à la 50e, rien ne change avant');
  const d = montre.map((x, i) => x.d.encaisses - base[i].d.encaisses), n = d.length;
  const moyenne = d.reduce((a, x) => a + x, 0) / n, erreur = Math.sqrt(d.reduce((a, x) => a + (x - moyenne) ** 2, 0) / (n - 1) / n);
  console.log(`${n} matchs : ${moyenne.toFixed(3)} point encaissé en jouant la montre (± ${erreur.toFixed(3)})`);
  assert.ok(moyenne < 0, 'montre : moins de points encaissés');
});
