'use strict';
// Finances > Classement : carte des puissances (club-finance-health.cjs, estimer). Positions et fourchettes seulement,
// bruitées par l'estimation du staff, stables, sans rien écrire dans la carrière. Mode Monde.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const H = require('../native/engine/club-finance-health.cjs');
const B = require('../native/engine/club-budget.cjs');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const lignes = Array.from({ length: 14 }, (_, id) => ({ id, own: id === 8, masse: 3e6 + id * 412345, tresorerie: (id - 4) * 371234 }));

test('Estimations : positions de 0 à 1, médiane au milieu, fourchette réduite à un point pour notre club', () => {
  const vues = H.estimer(lignes, 55, '1|staff', B.estimationStaff);
  assert.equal(vues.length, 14);
  for (const v of vues) {
    assert.deepEqual(Object.keys(v), ['x', 'y', 'puissance'], 'aucun montant');
    for (const n of [v.x, v.y, ...v.puissance]) assert.ok(n >= 0 && n <= 1, JSON.stringify(v));
    assert.ok(v.puissance[0] <= v.puissance[1]);
  }
  for (const axe of ['x', 'y']) {
    assert.ok(vues.some(v => v[axe] === 0) && vues.some(v => v[axe] === 1), 'le plus bas et le plus haut aux bords');
    assert.equal(vues.filter(v => v[axe] < 0.5).length, 7, 'une moitié des clubs de chaque côté');
  }
  assert.equal(vues[8].puissance[0], vues[8].puissance[1], 'nos comptes sont connus');
  assert.ok(vues[2].puissance[1] > vues[2].puissance[0], 'les autres : une fourchette');
});

test('Estimations : stables d’un appel à l’autre, resserrées par un bon staff, différentes d’une saison à l’autre', () => {
  const a = H.estimer(lignes, 55, '1|staff', B.estimationStaff);
  assert.deepEqual(a, H.estimer(lignes, 55, '1|staff', B.estimationStaff));
  assert.notDeepEqual(a, H.estimer(lignes, 55, '2|staff', B.estimationStaff));
  const largeur = vues => vues[2].puissance[1] - vues[2].puissance[0];
  assert.ok(largeur(H.estimer(lignes, 80, '1|staff', B.estimationStaff)) < largeur(H.estimer(lignes, 45, '1|staff', B.estimationStaff)));
  assert.deepEqual(H.estimer([], 55, '', B.estimationStaff), []);
  assert.deepEqual(H.estimer([{ id: 0, own: false, masse: NaN, tresorerie: 1 }], 55, '', B.estimationStaff), []);
});

test('Moteur Monde : chaque club du championnat a sa position, sans montant et sans toucher à la carrière', () => {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true });
  try {
    creer(jeu, 14);
    const lire = s => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + s + ')'));
    const avant = jeu.bridge.vm.run('JSON.stringify(S)');
    const clubs = lire('santeClassement(S.club)');
    assert.equal(jeu.bridge.vm.run('JSON.stringify(S)'), avant, 'projection en lecture seule');
    assert.deepEqual(clubs, lire('santeClassement(S.club)'));
    assert.equal(clubs.length, 16);
    const comptes = lire('S.clubs.map(c=>({cash:c.cash,masse:budgetMasse(c)*52}))');
    for (const c of clubs) {
      assert.deepEqual(Object.keys(c.estimation), ['x', 'y', 'puissance']);
      assert.deepEqual(Object.keys(c).filter(k => !['id', 'name', 'abbr', 'color', 'slug', 'own', 'etiquette', 'libelle', 'proprietaire', 'courbe', 'estimation'].includes(k)), []);
      if (c.own) continue;
      const texte = JSON.stringify(c);
      for (const montant of [comptes[c.id].cash, comptes[c.id].masse]) if (Math.abs(montant) > 10000) assert.ok(!texte.includes(String(montant)), c.name + ' : montant exact exposé');
    }
    assert.deepEqual(jeu.call('snapshot').finance.clubs.map(c => c.estimation), clubs.map(c => c.estimation));
  } finally { jeu.fermer(); }
});
