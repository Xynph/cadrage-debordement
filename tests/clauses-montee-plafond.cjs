'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const { cloreSaison } = require('./helpers/clore-saison-monde.cjs');

test('Monde : la clause de montée respecte le salaire maximal et la hausse annoncée', () => {
  const options = { hebdomadaire: true, testVm: true, leanModel: true };
  const jeu = ouvrir(options);
  let reprise;
  try {
    creer(jeu, 14);
    const { run } = jeu.bridge.vm;
    assert.equal(run('budgetLigue(S.club)'), 'accession');
    const [auPlafond, procheDuPlafond] = JSON.parse(run(`JSON.stringify((() => {
      for (const p of club().players) {
        p.contractEnd = S.season + 1;
        p.dev.retireAge = Math.max(p.dev.retireAge, p.age + 2);
      }
      const candidats = club().players.filter(p => nativeStartingSalaries.clause(p.id, 1) > 1);
      candidats.sort((a, b) => nativeStartingSalaries.clause(b.id, 1) - nativeStartingSalaries.clause(a.id, 1));
      const [cadre, autre] = candidats;
      cadre.salary = 100000;
      autre.salary = 99000;
      return [cadre.id, autre.id];
    })())`));
    const salaires = `[${JSON.stringify(auPlafond)}, ${JSON.stringify(procheDuPlafond)}].map(id => club().players.find(p => p.id === id).salary)`;
    cloreSaison(run, { victoireClub: true });
    assert.equal(run('S.worldMode.movement.promoted.includes(S.club)'), true, 'le club de Pro D2 monte');
    assert.doesNotThrow(() => run('validateCareer(S)'));

    jeu.call('next_season', { confirmed: true });
    assert.equal(run('S.season'), 2);
    assert.equal(run('budgetLigue(S.club)'), 'elite');
    assert.deepEqual(JSON.parse(run(`JSON.stringify(${salaires})`)), [100000, 100000]);
    const masse = run('nativeClubBudget.euros(club().players.reduce((somme, p) => somme + p.salary * 52, 0))');
    const annonce = run('S.news.find(message => message.startsWith("Montée :"))');
    assert.ok(annonce?.endsWith(`à ${masse} par an.`), `hausse réellement versée : ${annonce}`);

    jeu.call('save');
    jeu.bridge.close();
    reprise = ouvrir({ ...options, dataDir: jeu.dataDir });
    assert.equal(reprise.call('snapshot').meta.season, 2);
    assert.deepEqual(JSON.parse(reprise.bridge.vm.run(`JSON.stringify(${salaires})`)), [100000, 100000]);
  } finally {
    if (reprise) reprise.fermer();
    jeu.fermer();
  }
});
