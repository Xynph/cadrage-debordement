'use strict';
// Saison du club close : la feuille de la sélection reste modifiable (les matchs d'été se jouent pendant l'intersaison)
// et la proposition du staff (international.sheet) est acceptée telle quelle par national_set_sheet.
const { test } = require('node:test');
const { assert, run, selectionneur, poser } = require('./helpers/feuille-selection-commun.cjs');
const { terminerCalendrier } = require('./helpers/calendrier-monde-synthetique.cjs');

test('Double poste, saison du club close : la proposition du staff s’enregistre sur la feuille de la sélection', () => {
  const { jeu, match } = selectionneur('dual', 'manuel');
  try {
    // Calendrier du club clos d'un coup (helper des récaps), puis sélection datée du jour de son test.
    terminerCalendrier(jeu.bridge.vm);
    run(jeu, `S.national.career.date=${JSON.stringify(match.date)}`);
    const model = jeu.call('snapshot');
    assert.equal(model.meta.phase, 'ended');
    const staff = model.international.sheet;
    assert.ok(model.international.choicesBySlot && staff, 'rassemblement et proposition du staff');
    const r = poser(jeu, [...staff.lineup, ...staff.reserves]);
    assert.equal(r.ok, true, r.error);
    assert.deepEqual([r.model.international.feuille.lineup, r.model.international.feuille.reserves], [staff.lineup, staff.reserves]);
    assert.equal(r.model.international.feuille.compte, 23);
  } finally { jeu.fermer(); }
});
