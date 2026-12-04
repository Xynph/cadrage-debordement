'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const Monde = require('./helpers/carriere-monde.cjs');

test('Monde : les finales historiques documentées comptent dès l’ouverture du club', t => {
  const jeu = Monde.ouvrir({ hebdomadaire: true });
  t.after(() => jeu.fermer());
  const model = Monde.creer(jeu, 0);
  const defaitesDuClub = model.club.palmares.finals.filter(f => f.finish === 'final').length;
  assert.equal(model.club.palmares.totalFinals, defaitesDuClub + 1,
    'finale nationale 2026, sans compter tous les titres agrégés');
  assert.equal(model.club.palmares.totalTitles, 31);

  const japonais = jeu.call('club_sheet', { club: 71 }).clubSheet.palmares;
  assert.equal(japonais.totalFinals, japonais.finals.filter(f => f.finish === 'final').length + 1,
    'la finale japonaise 2023 est documentée dans l’histoire du club');

  const sansFinale = jeu.call('club_sheet', { club: 78 }).clubSheet.palmares;
  assert.equal(sansFinale.totalFinals, 0, 'les titres de D2 japonaise ne sont pas des finales gagnées');
});
