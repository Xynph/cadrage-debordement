'use strict';
// Banc de finisseurs (native/engine/finisseurs.cjs), 3/3 : banc délégué (sans plan, avec plan) et journal sans marqueur. Mêmes contrôles que l'ancienne suite unique
// tests/finisseurs.cjs, répartis en trois fichiers (mise en place : tests/helpers/finisseurs-banc.cjs).
const { banc } = require('./helpers/finisseurs-banc.cjs');
const { assert, jeu, vm, J, passerCauserie, jusqua, entres, m: m0, prepa } = banc();

try {
  let m = m0;
  // --- Délégué : sans plan préparé, l'adjoint fait comme avant ; avec un plan, le plan ---
  const delegue = plan => {
    vm.run('S=JSON.parse(globalThis.__avant);');
    if (plan) jeu.call('finisseurs_plan', { plan: 'base', vagues: plan });
    let x = jeu.call('begin_match', { delegated: true });
    x = jeu.call('delegate');
    return { entres: entres().filter(s => s.reason === 'tactical'), faites: Object.keys(J('return S.live.finisseurs.faites')).length };
  };
  assert.equal(delegue(null).faites, 0, 'adjoint : aucune vague');
  const avecPlan = delegue([{ minute: 50, quand: 'toujours', lignes: prepa.plans.base[0].lignes }]);
  assert.ok(avecPlan.entres.length >= 1 && avecPlan.entres.length <= prepa.plans.base[0].lignes.length, 'délégué avec plan : le plan seul : ' + avecPlan.entres.length);
  assert.equal(avecPlan.faites, 1);

  // --- Journal sans marqueur : aucune rencontre ne reçoit de plan ---
  vm.run('S=JSON.parse(globalThis.__avant);');
  jeu.bridge.vm.run('globalThis.nativeFinisseursVersion=0;');
  m = passerCauserie(jeu.call('begin_match'));
  assert.equal(m.live.finisseurs, undefined);
  m = jusqua(m, 70);
  assert.equal(entres().filter(s => s.reason === 'tactical').length, 0, 'comportement d’avant');
  console.log('OK finisseurs (3/3)');
} finally {
  jeu.fermer();
}
