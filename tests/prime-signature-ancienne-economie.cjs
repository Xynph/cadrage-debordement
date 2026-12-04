'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const { preparerFin } = require('./helpers/fin-de-saison-monde.cjs');

test('Monde : la prime de 46 000 € sur un an remplace 1 000 € par semaine dans une ancienne carrière', () => {
  const dataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-prime-ancienne-'));
  const options = { dataDir, testVm: true, hebdomadaire: true, leanModel: true };
  let jeu = ouvrir(options);
  try {
    creer(jeu);
    jeu.bridge.vm.run('delete S.startingSalaries; delete S.clubBudget;');
    jeu.call('save');
    jeu.fermer();
    jeu = ouvrir(options);
    assert.equal(jeu.call('snapshot').meta.season, 1);
    const { run } = jeu.bridge.vm;
    assert.equal(run('budgetActif()'), false, 'la carrière reste à l’ancienne économie après reprise');
    preparerFin(jeu);
    assert.equal(jeu.regler(jeu.call('next_season', { confirmed: true })).meta.season, 2);
    assert.equal(run('budgetActif()'), false, 'la bascule conserve aussi l’ancienne économie');
    assert.equal(run('wageForecastWeeks()'), 46);
    const offre = JSON.parse(run(`JSON.stringify((()=>{
      const p = club().players
        .map(j => ({ ...j, id: 'prime-signature-0', age: 26, salary: 10000,
          satisfaction: { ...j.satisfaction, score: 65 } }))
        .find(j => askingWage(j, 'renew') === 10000);
      if (!p) throw Error('Un cadre à 10 000 € est attendu.');
      const options = clausesOffre(p, 'renew');
      const sansPrime = reservationWage(p, 'renew', 1);
      clausesPreparer(p, 'renew', { years: 1, prime: options.primeBase + 46000 });
      try {
        return { sansPrime, avecPrime: reservationWage(p, 'renew', 1), semaines: options.semaines, crans: options.crans[1] };
      } finally { clausesFin(); }
    })())`));
    assert.equal(offre.sansPrime, 10000);
    assert.equal(offre.avecPrime, 9000, 'un euro de prime remplace un euro de salaire sur les 46 paies');
    assert.equal(offre.semaines, 46);
    assert.deepEqual(offre.crans, [0, 23000, 46000, 69000]);
  } finally {
    jeu.fermer();
    fs.rmSync(dataDir, { recursive: true, force: true });
  }
});
