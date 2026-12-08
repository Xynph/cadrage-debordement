'use strict';
// Banc de finisseurs (native/engine/finisseurs.cjs) en carrière Monde : en direct, sans action du manager, les vagues
// du staff entrent aux arrêts de jeu ; plan préparé, « Me demander », avancer / retarder / annuler, plans « mené » et
// « devant », bilan par vague ; match délégué sans plan = banc de l'adjoint comme avant ; sans le marqueur de journal
// `finisseurs` (anciennes lignes), aucune rencontre ne reçoit de plan.
const assert = require('node:assert/strict');
const { ouvrir, creer, jusquAuMatch } = require('./helpers/carriere-monde.cjs');

const jeu = ouvrir({ hebdomadaire: true, testVm: true });
const vm = jeu.bridge.vm;
const J = code => JSON.parse(vm.run(`JSON.stringify((()=>{${code}})())`, 600000));
const passerCauserie = m => { const s = m.clubLife?.matchTalks?.scene; return s && s.phase !== 'post' ? jeu.call('match_talk_continue', { key: s.key, phase: s.phase, skip: true }) : m; };
// Joue jusqu'à la minute visée (ou la fin), en reprenant les pauses et la mi-temps.
function jusqua(m, minute) {
  for (let n = 0; n < 200 && !m.live.finished; n++) {
    if (J('return matchMinute(S.live)') >= minute) break;
    m = passerCauserie(m);
    if (m.live.paused) m = jeu.call('pause', { paused: false });
    m = jeu.call('tick', { steps: 2 });
  }
  return passerCauserie(m);
}
const entres = () => J('const l=S.live,u=l.userSide;return l.subs.filter(s=>s.side===u).map(s=>({minute:s.minute,in:s.in,reason:s.reason}))');

try {
  let m = jusquAuMatch(jeu, creer(jeu));
  if (m.selection?.errors?.length) m = jeu.call('auto_lineup');
  // --- Avant le match : proposition du staff ---
  const prepa = m.clubLife.finisseurs;
  assert.equal(prepa.personnel, false);
  assert.equal(prepa.demander, false);
  assert.deepEqual(prepa.plans.base.map(w => w.nom), ['Mêlée', 'Puissance', 'Vitesse']);
  assert.deepEqual(prepa.plans.base.map(w => w.minute), [50, 57, 66]);
  assert.equal(prepa.postes.length, 8);
  assert.equal(prepa.plans.base.flatMap(w => w.lignes).length, 8, 'la proposition utilise les huit remplaçants');
  assert.throws(() => jeu.call('finisseurs_plan', { plan: 'base', vagues: [{ minute: 50, quand: 'toujours', lignes: [{ slot: 0, banc: 1 }, { slot: 0, banc: 2 }] }] }), /Vagues invalides/);
  vm.run('globalThis.__avant=JSON.stringify(S);');

  // --- En direct, sans rien toucher ---
  m = passerCauserie(jeu.call('begin_match'));
  assert.ok(m.live.finisseurs, 'banc projeté en direct');
  assert.equal(m.live.finisseurs.vagues.length, 3);
  assert.equal(m.live.finisseurs.bilan.length, 0);
  m = jusqua(m, 45);
  assert.equal(entres().filter(s => s.reason === 'tactical').length, 0, 'aucun changement tactique avant la première vague');
  m = jusqua(m, 200);
  assert.equal(m.live.finished, true);
  const f = m.live.finisseurs, tactiques = entres().filter(s => s.reason === 'tactical');
  assert.ok(tactiques.length >= 5, 'les vagues sont entrées seules : ' + tactiques.length);
  assert.ok(f.vagues.filter(w => w.etat === 'faite').length >= 2, JSON.stringify(f.vagues.map(w => w.etat)));
  assert.ok(f.entres.length >= tactiques.length);
  assert.ok(f.bilan.length >= 3);
  assert.deepEqual([0, 1].map(s => f.bilan.reduce((n, t) => n + t.score[s], 0)), m.live.score, 'les tranches du bilan font le score');
  assert.ok(f.depuis && f.depuis.minute >= 50);
  jeu.bridge.vm.run('validateCareer(S)');
  console.log('direct sans action : ' + tactiques.length + ' changements, ' + f.vagues.filter(w => w.etat === 'faite').length + ' vagues');

  // --- Plan préparé, « Me demander », commandes en direct ---
  vm.run('S=JSON.parse(globalThis.__avant);');
  // La proposition du staff, avancée : trois vagues pleines (une blessure précoce ne vide pas une vague).
  const vagues = prepa.plans.base.map((w, i) => ({ minute: [45, 52, 60][i], quand: 'toujours', lignes: w.lignes }));
  m = jeu.call('finisseurs_plan', { plan: 'base', vagues });
  m = jeu.call('finisseurs_plan', { demander: true });
  assert.equal(m.clubLife.finisseurs.personnel, true);
  assert.equal(m.clubLife.finisseurs.demander, true);
  m = passerCauserie(jeu.call('begin_match'));
  assert.throws(() => jeu.call('finisseurs_plan', { demander: false }), /avant le match/);
  m = jusqua(m, 47);
  assert.equal(m.live.finisseurs.vagues[0].etat, 'propose', 'le staff attend l’accord');
  assert.equal(m.live.finisseurs.propose, 0);
  assert.equal(entres().filter(s => s.reason === 'tactical').length, 0);
  m = jeu.call('finisseurs_direct', { action: 'lancer', vague: 0 });
  assert.ok(['file', 'faite'].includes(m.live.finisseurs.vagues[0].etat));
  m = jeu.call('finisseurs_direct', { action: 'annuler', vague: 2 });
  m = jeu.call('finisseurs_direct', { action: 'retarder', vague: 1 });
  assert.ok(m.live.finisseurs.vagues[1].minute >= 57);
  assert.equal(m.live.finisseurs.vagues[2].etat, 'annulee');
  m = jeu.call('finisseurs_direct', { action: 'demander', valeur: false });
  m = jusqua(m, 70);
  assert.equal(m.live.finisseurs.vagues[0].etat, 'faite');
  const annules = J('return S.live.finisseurs.plans.base[2].lignes.map(x=>S.live.finisseurs.banc[x.banc])');
  assert.equal(entres().filter(s => s.reason === 'tactical' && annules.includes(s.in)).length, 0, 'la vague annulée n’est pas entrée');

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
  console.log('OK finisseurs');
} finally {
  jeu.fermer();
}
