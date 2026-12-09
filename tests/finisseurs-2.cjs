'use strict';
// Banc de finisseurs (native/engine/finisseurs.cjs), 2/3 : plans « mené » et « devant », vague « mené » après la vague « de base ». Mêmes contrôles que l'ancienne suite unique
// tests/finisseurs.cjs, répartis en trois fichiers (mise en place : tests/helpers/finisseurs-banc.cjs).
const { banc } = require('./helpers/finisseurs-banc.cjs');
const { assert, jeu, vm, J, passerCauserie, jusqua, entres, m: m0, prepa } = banc();

try {
  let m = m0;
  // --- Plans « mené » et « devant » ---
  vm.run('S=JSON.parse(globalThis.__avant);');
  m = jeu.call('finisseurs_plan', { plan: 'mene', vagues: [{ minute: 44, quand: 'toujours', lignes: [{ slot: 8, banc: 5 }] }] });
  m = passerCauserie(jeu.call('begin_match'));
  assert.equal(m.live.finisseurs.plan, 'base');
  vm.run('S.live.score[1-S.live.userSide]+=20;');
  m = jeu.call('tick', { steps: 1 });
  assert.equal(m.live.finisseurs.plan, 'mene', 'mené de 7 ou plus : plan B');
  m = jeu.call('finisseurs_direct', { action: 'plan', plan: 'base' });
  assert.equal(m.live.finisseurs.plan, 'base', 'le manager reprend la main');
  assert.throws(() => jeu.call('finisseurs_direct', { action: 'plan', plan: 'devant' }), /inconnu/);

  // --- La vague 1 « mené » joue même après la vague 1 « de base » ---
  vm.run('S=JSON.parse(globalThis.__avant);');
  jeu.call('finisseurs_plan', { plan: 'base', vagues: [{ minute: 42, quand: 'toujours', lignes: prepa.plans.base[0].lignes }] });
  m = jeu.call('finisseurs_plan', { plan: 'mene', vagues: [{ minute: 45, quand: 'toujours', lignes: prepa.plans.base[2].lignes }] });
  m = passerCauserie(jeu.call('begin_match'));
  m = jeu.call('finisseurs_direct', { action: 'plan', plan: 'base' });
  m = jusqua(m, 46);
  assert.equal(m.live.finisseurs.vagues[0].etat, 'faite');
  m = jeu.call('finisseurs_direct', { action: 'plan', plan: 'mene' });
  m = jusqua(m, 62);
  const arrieres = J('return S.live.finisseurs.plans.mene[0].lignes.map(x=>S.live.finisseurs.banc[x.banc])');
  assert.ok(entres().filter(s => arrieres.includes(s.in)).length >= 2, 'les arrières du plan B sont entrés');
  assert.equal(m.live.finisseurs.vagues[0].etat, 'faite');

  console.log('OK finisseurs (2/3)');
} finally {
  jeu.fermer();
}
