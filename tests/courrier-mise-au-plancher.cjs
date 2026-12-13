'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { euros } = require('../native/engine/club-budget.cjs');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const { preparerFin, reprendre } = require('./helpers/fin-de-saison-monde.cjs');

test('Descente japonaise après reprise : une mise au plancher dispose de son propre courrier', () => {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true, leanModel: true });
  try {
    creer(jeu, 79);
    const vm = jeu.bridge.vm;
    assert.equal(vm.run('budgetLigue(S.club)'), 'jlo-d1');
    preparerFin(jeu, { dernierClub: 79 });
    assert.equal(vm.run("S.worldMode.japan.movement['jlo-d2'].includes(S.club)"), true);

    const joueur = vm.run(`(() => {
      for (const p of club().players) {
        p.salary = 2300;
        p.contractEnd = S.season + 2;
      }
      const ancien = club().players.find(p => p.age + 1 < p.dev.retireAge);
      ancien.salary = 110;
      return ancien.id;
    })()`);
    const reprise = reprendre(jeu);
    assert.equal(reprise.meta.phase, 'ended');
    const salaires = () => new Map(JSON.parse(vm.run('JSON.stringify(club().players.map(p => [p.id, p.salary]))')));
    const avant = salaires();
    assert.equal(avant.get(joueur), 110, 'le contrat ancien a été rechargé');

    const nouvelleSaison = jeu.call('next_season', { confirmed: true });
    assert.equal(nouvelleSaison.meta.season, 2);
    assert.equal(vm.run('budgetLigue(S.club)'), 'jlo-d2');
    const apres = salaires();
    const minimum = nouvelleSaison.finance.salaryFloor;
    assert.ok(minimum > 110);
    assert.equal(apres.get(joueur), minimum);

    let masseAvant = 0;
    let masseApres = 0;
    let baisses = 0;
    for (const [id, salaire] of apres) {
      assert.ok(avant.has(id), 'la comparaison porte sur les contrats conservés');
      masseAvant += avant.get(id) * 52;
      masseApres += salaire * 52;
      if (salaire < avant.get(id)) baisses++;
    }
    assert.ok(baisses > 0, 'des vraies clauses ont joué pendant la même descente');
    const masseApresClauses = masseApres - (minimum - 110) * 52;
    assert.ok(masseApresClauses >= 1e6, 'la hausse doit rester lisible même pour une masse en millions');
    const eurosEntiers = n => n.toLocaleString('fr-FR').replace(/\s/gu, ' ') + ' €';
    const courriers = nouvelleSaison.messages.filter(message => message.includes('La masse salariale passe de '));
    assert.deepEqual(courriers, [
      `La masse salariale passe de ${eurosEntiers(masseApresClauses)} à ${eurosEntiers(masseApres)} par an.`,
      `Descente : ${baisses} contrats prévoyaient une baisse de salaire en cas de relégation. La masse salariale passe de ${euros(masseAvant)} à ${euros(masseApresClauses)} par an.`,
    ]);
  } finally { jeu.fermer(); }
});
