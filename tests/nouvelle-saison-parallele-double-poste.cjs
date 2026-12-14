'use strict';
// « Nouvelle saison » avec un poste de sélectionneur en plus du club (double poste, 14/12/2026) : club 7, poste de la France.
// Son match du 10/07 tombe pendant l'intersaison, avant la reprise du 12/07 : il se joue une seule fois, jamais sauté ni
// rejoué ; l'avance d'un jour est refusée au jour de la reprise ; l'été se vit ensuite au même jour que la sélection, sans
// recul, jusqu'au 16/08 (avance par semaine d'avant-saison, qui s'arrête aux jours de match de la sélection).
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir } = require('./helpers/carriere-monde.cjs');
const { lire, finDeSaison, saison } = require('./helpers/nouvelle-saison-parallele.cjs');

test('Monde club 7 + France : le match de sélection d\'intersaison se joue une fois, l\'été suit sans recul', { timeout: 600000 }, () => {
  const h = { jeu: ouvrir({ testVm: true, journal: true, savePolicy: 'mois', mandatoryPress: false }) };
  try {
    let model = finDeSaison(h.jeu, 7);
    const nation = model.international.jobs.find(j => j.nation === 'FRA' && ['vacant', 'interim'].includes(j.status))?.nation;
    assert.equal(nation, 'FRA', 'poste de la France libre');
    model = h.jeu.regler(h.jeu.call('national_take_job', { nation, role: 'dual', confirmed: true }));
    assert.equal(model.international.role, 'dual');
    const prevu = model.international.nextManagedFixture;
    assert.ok(prevu && prevu.date > '2027-07-05' && prevu.date < '2027-07-12', 'un match de sélection avant la reprise : ' + prevu?.date);
    const joues = [];
    saison(h, model, { reprise: '2027-07-12', joues, refus: true, bouton: true, pas: 'semaine' });
    assert.deepEqual(joues.filter(id => id === prevu.id), [prevu.id], 'match joué une seule fois');
    assert.equal(new Set(joues).size, joues.length, 'aucun match de sélection rejoué : ' + joues);
    assert.ok(JSON.stringify(lire(h.jeu, 'S.national.career.results')).includes(prevu.id), 'résultat du match de sélection enregistré');
  } finally { h.jeu.fermer(); }
});
