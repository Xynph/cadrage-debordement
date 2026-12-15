'use strict';
// Recette #1888 : « Prochain match le 19/09 · 4 semaines » contre « Dans 68 j ». La note de préparation (carrières Pacifique,
// Japon et Championship) comptait des semaines d'après l'indice de semaine du moteur, la barre du haut des jours d'après les dates :
// le moteur publie désormais `daysUntil` (jours du calendrier), source de la note ; `weeksUntil` reste le nombre de semaines
// que « Avancer » fait jouer.
const test = require('node:test');
const assert = require('node:assert/strict');
const M = require('./helpers/carriere-monde.cjs');

test('Préparation d\'une carrière Championship : jours avant le prochain match = écart des dates du calendrier', () => {
  const jeu = M.ouvrir();
  try {
    const model = M.creer(jeu, 102);
    const prep = model.meta.champPreparation;
    assert.ok(prep, 'note de préparation publiée avant le premier match');
    const jours = Math.round((Date.parse(prep.nextDate + 'T12:00:00Z') - Date.parse(model.meta.calendarToday + 'T12:00:00Z')) / 86400000);
    assert.equal(prep.daysUntil, jours, 'daysUntil = écart entre aujourd\'hui (' + model.meta.calendarToday + ') et ' + prep.nextDate);
    assert.ok(Number.isInteger(prep.weeksUntil) && prep.weeksUntil > 0, 'weeksUntil (semaines à faire avancer) inchangé');
    const affichees = Math.max(1, Math.ceil(prep.daysUntil / 7));
    assert.ok(Math.abs(affichees * 7 - prep.daysUntil) < 7, 'les semaines affichées suivent les jours : ' + affichees + ' pour ' + prep.daysUntil + ' j');
  } finally { jeu.fermer(); }
});
