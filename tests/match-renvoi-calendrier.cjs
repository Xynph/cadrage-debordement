'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');

// Le renvoi disputé après des points ne vaut que pour les rencontres mises au calendrier depuis le lot, comme la
// météo et le vent : une carrière ouverte avant le lot garde l'ancien renvoi pour tout son calendrier.
const options = { seed: 25973, hebdomadaire: true, rapide: true, testVm: true };
const marques = vm => JSON.parse(vm.run('JSON.stringify(S.worldMode.fixtures.map(f => f.renvoiScoreVersion ?? null))'));
// Match de l'IA d'une rencontre de la semaine en cours, créé par l'action en cours (version 1) ou par une ligne de
// journal écrite avant le lot (sans version).
const matchIA = (vm, ligne = 1) => vm.run(`(() => {
  const own = CDWorldCareer.userFixture(S), f = CDWorldCareer.fixtures(S).find(x => x.id !== own?.id);
  return avecVersionRenvoiScore(${ligne === null ? 'undefined' : 1}, () => createRugbyMatch([f.homeId, f.awayId], null, true).renvoiScoreVersion ?? null);
})()`);
const recharger = jeu => jeu.call('import', { text: jeu.bridge.vm.run('JSON.stringify(createSaveDocument())') });

test('Une carrière ouverte avant le lot garde l’ancien renvoi ; les rencontres mises au calendrier ensuite ont le bonus', t => {
  const jeu = M.ouvrir(options);
  t.after(() => jeu.fermer());
  const vm = jeu.bridge.vm;
  // Carrière créée par le moteur d'avant le lot, puis continuée avec le lot après rechargement.
  vm.run('versionRenvoiScoreCreation = undefined');
  M.creer(jeu, 92);
  vm.run('versionRenvoiScoreCreation = 1');
  recharger(jeu);
  assert.ok(marques(vm).every(m => m === null), 'aucune rencontre de l’ancien calendrier n’est marquée');

  // Une rencontre mise au calendrier après le lot (phase finale ajoutée, nouvelle saison) porte la marque
  // (world-career.cjs, installFixture), que la sauvegarde garde et valide à côté des anciennes rencontres.
  const neuve = vm.run(`(() => {
    const f = S.worldMode.fixtures.filter(x => x.week > S.round).at(-1);
    f.renvoiScoreVersion = 1;
    return f.id;
  })()`);
  recharger(jeu);
  assert.equal(vm.run(`S.worldMode.fixtures.find(f => f.id === ${JSON.stringify(neuve)}).renvoiScoreVersion`), 1);
  assert.equal(marques(vm).filter(m => m === 1).length, 1);
  const bonusNeuve = ligne => vm.run(`(() => {
    const f = S.worldMode.fixtures.find(f => f.id === ${JSON.stringify(neuve)}), semaine = S.round;
    S.round = f.week;
    try { return avecVersionRenvoiScore(${ligne === null ? 'undefined' : 1}, () => createRugbyMatch([f.homeId, f.awayId], null, true).renvoiScoreVersion ?? null); }
    finally { S.round = semaine; }
  })()`);
  assert.equal(bonusNeuve(1), 1, 'rencontre mise au calendrier après le lot : bonus');
  assert.equal(bonusNeuve(null), null, 'une ligne de journal d’avant le lot se rejoue sans le bonus');

  // Le direct et les autres matchs de la journée, créés aujourd'hui, suivent leur rencontre : ancien renvoi.
  M.jouerLeMatch(jeu, jeu.call('snapshot'), { delegue: false });
  assert.equal(vm.run('S.live.renvoiScoreVersion ?? null'), null, 'le direct d’une ancienne rencontre garde l’ancien renvoi');
  assert.equal(matchIA(vm), null, 'match de l’IA d’une ancienne rencontre : ancien renvoi');
  assert.throws(() => vm.run('validateCareer({ ...S, live: { ...S.live, renvoiScoreVersion: 1 } })'), /renvoi/u,
    'un direct ne prend pas le bonus refusé à sa rencontre');
});

test('Une carrière neuve met tout son calendrier au nouveau renvoi', t => {
  const jeu = M.ouvrir(options);
  t.after(() => jeu.fermer());
  const vm = jeu.bridge.vm;
  M.jouerLeMatch(jeu, M.creer(jeu, 92), { delegue: false });
  assert.ok(marques(vm).every(m => m === 1), 'toutes les rencontres de la carrière neuve sont marquées');
  assert.equal(vm.run('S.live.renvoiScoreVersion'), 1, 'le direct prend la marque de sa rencontre');
  assert.equal(matchIA(vm), 1, 'match de l’IA : bonus');
  assert.equal(matchIA(vm, null), null, 'ligne de journal d’avant le lot : ancien renvoi');
  recharger(jeu);
  assert.equal(vm.run('S.live.renvoiScoreVersion'), 1);
  assert.throws(() => vm.run(`validateCareer({ ...S, worldMode: { ...S.worldMode,
    fixtures: S.worldMode.fixtures.map((f, i) => i ? f : { ...f, renvoiScoreVersion: 2 }) } })`), /renvoi/u,
  'version de rencontre inconnue refusée');
});
