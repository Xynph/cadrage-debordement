'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const { cloreSaison } = require('./helpers/clore-saison-monde.cjs');

test('Monde : le bilan de montée compte aussi les clauses dont la hausse est plafonnée', () => {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true, leanModel: true, journal: true });
  try {
    assert.ok(creer(jeu, 14).meta.autosave, 'journal actif');
    const { run } = jeu.bridge.vm;
    assert.equal(run('budgetLigue(S.club)'), 'accession');
    const { ids, clauses, masseAvant } = JSON.parse(run(`JSON.stringify((() => {
      for (const p of club().players) {
        p.contractEnd = S.season + 1;
        p.dev.retireAge = Math.max(p.dev.retireAge, p.age + 2);
      }
      const candidats = club().players.filter(p => nativeStartingSalaries.clause(p.id, 1) > 1);
      const [cadre, autre] = candidats;
      cadre.salary = 100000;
      autre.salary = 99000;
      return { ids: [cadre.id, autre.id], clauses: candidats.length, masseAvant: budgetMasse(club()) * 52 };
    })())`));
    const joueurs = JSON.stringify(ids);
    cloreSaison(run, { victoireClub: true });
    assert.equal(run('S.worldMode.movement.promoted.includes(S.club)'), true, 'club promu');

    const model = jeu.call('next_season', { confirmed: true });
    assert.equal(model.meta.season, 2);
    assert.ok(model.meta.autosave);
    assert.equal(run('budgetLigue(S.club)'), 'elite');
    assert.deepEqual(JSON.parse(run(`JSON.stringify(${joueurs}.map(id => club().players.find(p => p.id === id).salary))`)), [100000, 100000]);
    const annonce = run('S.news.find(message => message.startsWith("Montée :"))');
    const attendu = run(`nativeClubBudget.annonceClauses(1, ${masseAvant}, budgetMasse(club()) * 52, ${clauses})`);
    assert.equal(annonce, attendu);

    // Deux clauses déclenchées dont aucune ne peut augmenter la masse, dans le même effectif Monde.
    const toutesPlafonnees = JSON.parse(run(`JSON.stringify((() => {
      const players = ${joueurs}.map(id => ({ ...club().players.find(p => p.id === id) }));
      const contexte = { ...S, clubs: [{ id: S.club, players }] };
      return nativeStartingSalaries.clauses(contexte, S.club, 1, CONTRACT_MAX_WEEKLY_WAGE);
    })())`));
    assert.deepEqual(toutesPlafonnees, { avant: 10400000, apres: 10400000, touches: 2 });
  } finally {
    jeu.fermer();
  }
});
