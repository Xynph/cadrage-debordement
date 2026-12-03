'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const { finirSaison } = require('./helpers/fin-saison-duels.cjs');

function monde(t) {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true });
  t.after(() => jeu.fermer());
  creer(jeu, 0);
  return jeu;
}

function reprendreExport(jeu) {
  const text = jeu.call('export').meta.exportText;
  return jeu.call('import', { text });
}

test('Monde : la sauvegarde d’intersaison conserve 2 000 puis 2 001 paires', t => {
  const jeu = monde(t);
  const vm = jeu.bridge.vm;
  finirSaison(vm);
  jeu.regler(jeu.call('next_season', { confirmed: true }));
  finirSaison(vm);
  const seed = vm.seed();
  vm.run(`globalThis.finDuels = JSON.stringify(S);
    globalThis.reprendrePaires = nombre => {
      S = JSON.parse(finDuels);
      const cle = (a,b) => Math.min(a,b) + ':' + Math.max(a,b);
      const jouees = new Set(S.history.map(r => cle(...r.pair)));
      const archive = {};
      let total = jouees.size;
      for (let a = 0; a < S.clubs.length; a++) {
        for (let b = a + 1; b < S.clubs.length && total < nombre; b++) {
          if (jouees.has(cle(a,b))) continue;
          archive[cle(a,b)] = {
            victoiresA: 1, nuls: 0, victoiresB: 0,
            scores: [['rencontre-' + a + '-' + b, '2027-05-01', 1, 21, 14, a, a]]
          };
          total++;
        }
      }
      S.clubSheet ??= {version:1, season:S.season, clubs:{}, followed:[]};
      S.clubSheet.confrontations = archive;
      return Object.keys(archive).length + jouees.size;
    };`);

  for (const paires of [2000, 2001]) {
    vm.setSeed(seed);
    assert.equal(vm.run(`reprendrePaires(${paires})`), paires);
    assert.equal(vm.run('nativeSystems.domain("clubSheet").validate(S)'), true);
    const suite = jeu.brut('next_season', { confirmed: true });
    assert.equal(suite.ok, true, `${paires} paires : ${suite.error}`);
    assert.equal(suite.model.meta.season, 3);
    assert.equal(reprendreExport(jeu).meta.season, 3);
    assert.equal(vm.run('Object.keys(S.clubSheet.confrontations).length'), paires);
    assert.equal(vm.run('Object.values(S.clubSheet.confrontations).every(d => d.scores.length > 0 && d.scores.length <= 5)'), true);
  }
});

test('Monde : un 252–0 accepté par la base passe aussi dans l’archive des duels', t => {
  const jeu = monde(t);
  const { score } = require('./fixtures/confrontations-base-monde.json');
  const vm = jeu.bridge.vm;
  finirSaison(vm, { scoreAncien: score });
  assert.equal(reprendreExport(jeu).meta.season, 1, 'l’historique de la reprise est accepté');
  assert.equal(vm.run(`S.history.find(r => r.fixtureId === ${JSON.stringify(score.fixtureId)}).score[0]`), 252);
  const suite = jeu.brut('next_season', { confirmed: true });
  assert.equal(suite.ok, true, suite.error);
  assert.equal(reprendreExport(jeu).meta.season, 2);
  const fiche = jeu.call('club_sheet', { club: score.pair[1] }).clubSheet.headToHead;
  const archive = fiche.last.find(r => r.fixtureId === score.fixtureId);
  assert.deepEqual([archive.for, archive.against], [252, 0]);
});
