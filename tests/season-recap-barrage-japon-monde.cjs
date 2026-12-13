'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const createWorldCareer = require('../native/engine/world-career.cjs');

test('Le deuxième de D2 japonaise monte selon le cumul du barrage, sans finale de championnat', t => {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true, simulation: true });
  t.after(() => jeu.fermer());
  creer(jeu, 81);
  const run = src => jeu.bridge.vm.run(src);
  run(`
    const editionJapon = CDWorldCareer.edition(S);
    const moteurJapon = (${createWorldCareer})(editionJapon, etat => CDWorldCareer.edition(etat) === editionJapon,
      CDWorldInitialContracts, CDWorldLnrCalendar, CDWorldSeniorCalibration, CDWorldPlayerCorrections);
    const resultatJapon = (f, gagnant, essais) => {
      const pair = [f.homeId, f.awayId];
      const tries = pair.map(id => id === gagnant ? essais : 1);
      return { fixtureId: f.id, competitionId: f.competitionId, phase: f.phase,
        season: S.season, competitionRound: f.round, week: f.week, date: f.date, pair,
        winner: gagnant, score: tries.map(n => 7 * n), tries, stats: tries.map(n => ({ conversions: n })) };
    };
    for (const f of S.worldMode.fixtures.filter(f => ['jlo-d1', 'jlo-d2'].includes(f.competitionId) && f.phase === 'league')) {
      S.history.push(resultatJapon(f, Math.min(f.homeId, f.awayId), 2));
    }
    moteurJapon.planStages(S);
    const avantBarrages = JSON.stringify(S);
    const finirBarrageJapon = monte => {
      S = JSON.parse(avantBarrages);
      for (const f of S.worldMode.fixtures.filter(f => f.competitionId === 'jlo-d1-d2')) {
        let gagnant = f.homeId;
        if ([f.homeId, f.awayId].includes(S.club)) {
          const adversaire = f.homeId === S.club ? f.awayId : f.homeId;
          gagnant = (f.round === 0) === monte ? S.club : adversaire;
        }
        S.history.push(resultatJapon(f, gagnant, f.round === 0 ? 4 : 2));
      }
      moteurJapon.planStages(S);
      S.phase = 'ended';
    };
  `);
  assert.equal(run('S.worldMode.leagues["jlo-d2"].finalist'), 81, 'Le moteur enregistre le rang 2 pour le barrage');

  for (const [monte, code, word] of [[true, 'promoted', 'PROMU'], [false, 'playoff', 'BARRAGISTE']]) {
    run(`finirBarrageJapon(${monte});`);
    assert.equal(run('S.worldMode.japan.movement["jlo-d1"].includes(S.club)'), monte);
    const recap = jeu.call('snapshot').seasonRecap;
    assert.deepEqual(recap.verdict, { code, word, regularRank: 2 });
    assert.equal(recap.knockouts.length, 2);
    assert.deepEqual(recap.knockouts.map(match => match.won), [monte, !monte]);
    assert.equal(recap.standings.find(row => row.mine).finalist, false);
    assert.equal(recap.standings[0].champion, true);
  }
});
