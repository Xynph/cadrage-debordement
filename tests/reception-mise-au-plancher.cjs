'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { createEncoder } = require('../native/engine/model-delta.cjs');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const { preparerFin, reprendre } = require('./helpers/fin-de-saison-monde.cjs');

test('Réception Monde : le courrier de mise au plancher indique la descente et le nombre de contrats', () => {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true, leanModel: true });
  try {
    creer(jeu, 79);
    preparerFin(jeu, { dernierClub: 79 });
    const vm = jeu.bridge.vm;
    assert.equal(vm.run("S.worldMode.japan.movement['jlo-d2'].includes(S.club)"), true);
    const ids = JSON.parse(vm.run(`JSON.stringify((() => {
      for (const p of club().players) {
        p.salary = 2300;
        p.contractEnd = S.season + 2;
      }
      const conserves = club().players.filter(p => p.age + 1 < p.dev.retireAge).slice(0, 2);
      for (const p of conserves) p.salary = 110;
      return conserves.map(p => p.id);
    })())`));
    assert.equal(ids.length, 2);
    const reprise = reprendre(jeu);
    assert.equal(reprise.meta.phase, 'ended');

    const juillet = jeu.call('next_season', { confirmed: true });
    assert.equal(vm.run('budgetLigue(S.club)'), 'jlo-d2');
    assert.deepEqual(JSON.parse(vm.run(`JSON.stringify(${JSON.stringify(ids)}.map(id => club().players.find(p => p.id === id).salary))`)),
      [juillet.finance.salaryFloor, juillet.finance.salaryFloor]);
    const lettres = JSON.parse(vm.run(`JSON.stringify(S.manager.inbox.filter(m =>
      m.season === S.season && m.title.startsWith('La masse salariale passe de ')))`));
    assert.equal(lettres.length, 1);
    assert.equal(lettres[0].body, 'Descente : 2 contrats ont été relevés au salaire minimum.');
    const index = juillet.messages.indexOf(lettres[0].title);
    assert.ok(index >= 0, 'le titre est disponible en Réception');
    const encoder = createEncoder();
    const complet = JSON.parse(encoder.encode({ model: reprise })).patch;
    const delta = JSON.parse(encoder.encode({ model: juillet }, complet.rev)).patch;
    assert.equal(delta.full, false);
    const reception = encoder.apply(encoder.apply({}, complet), delta);
    assert.equal(reception.messages[index], lettres[0].title);
    assert.equal(reception.corpsActualites?.[index], lettres[0].body, 'le corps accompagne le titre en Réception');
  } finally { jeu.fermer(); }
});
