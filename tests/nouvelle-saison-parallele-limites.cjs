'use strict';
// « Nouvelle saison » et l'été des sélections, cas limite (14/12/2026) : club 30, dont la date habituelle de reprise est déjà
// échue à la fin de saison : le bouton s'ouvre aussitôt, la date ne recule pas, les sélections suivent le club, et
// « Continuer » avance l'été.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir } = require('./helpers/carriere-monde.cjs');
const { jourDuJeu, finDeSaison, saison } = require('./helpers/nouvelle-saison-parallele.cjs');

const options = { testVm: true, journal: true, savePolicy: 'mois', mandatoryPress: false, leanModel: true };

test('Monde club 30 (reprise déjà échue) : « Nouvelle saison » s\'ouvre aussitôt, les sélections suivent le club', { timeout: 600000 }, () => {
  const h = { jeu: ouvrir(options) };
  try {
    const model = finDeSaison(h.jeu, 30);
    assert.equal(jourDuJeu(h.jeu), '2027-07-05');
    saison(h, model, { reprise: '2027-07-05', jours: 3, continuer: true });
  } finally { h.jeu.fermer(); }
});
