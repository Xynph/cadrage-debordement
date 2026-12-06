'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const { verifierTrophees } = require('./helpers/recap-trophees.cjs');

test('Le club 13 peut gagner le Challenge en S5 tout en restant maintenu en championnat', t => {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true, simulation: true });
  t.after(() => jeu.fermer());
  creer(jeu, 13);
  const run = src => jeu.bridge.vm.run(src);
  run(`
    S = { ...S, season: 5, phase: 'ended', worldMode: JSON.parse(JSON.stringify(S.worldMode)) };
  `);
  const sansTitre = jeu.call('snapshot');
  verifierTrophees(sansTitre.seasonRecap, run);
  assert.deepEqual(sansTitre.seasonRecap.trophies, []);

  run(`
    S.worldMode.europe.challenge.champion = S.club;
    S.worldMode.europe.challenge.phase = 'ended';
    S = { ...S };
  `);
  const model = jeu.call('snapshot');
  const r = model.seasonRecap;
  assert.equal(r.season, 5);
  assert.equal(r.verdict.code, 'maintained');
  assert.equal(model.leagues.find(c => c.id === 'challenge').champion.id, 13);
  verifierTrophees(r, run);
  assert.deepEqual(r.trophies, ['Coupe continentale Accession']);
  const fauxRecap = { ...r, trophies: [...r.trophies, 'Trophée inventé'] };
  assert.throws(() => verifierTrophees(fauxRecap, run), { code: 'ERR_ASSERTION' });
  assert.throws(() => verifierTrophees({ ...r, trophies: [] }, run), { code: 'ERR_ASSERTION' });
});
