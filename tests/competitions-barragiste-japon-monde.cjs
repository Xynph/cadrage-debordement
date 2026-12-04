'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const createWorldCareer = require('../native/engine/world-career.cjs');

test('Compétitions publie le deuxième de D2 japonaise comme barragiste', t => {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true, simulation: true });
  t.after(() => jeu.fermer());
  const opening = creer(jeu, 81);
  assert.equal(opening.meta.edition, 'world-champ');

  const engineRunner = jeu.bridge.vm.run(`
    (() => {
      const edition = CDWorldCareer.edition(S);
      const world = (${createWorldCareer})(edition, state => CDWorldCareer.edition(state) === edition,
        CDWorldInitialContracts, CDWorldLnrCalendar, CDWorldSeniorCalibration, CDWorldPlayerCorrections);
      for (const fixture of S.worldMode.fixtures) {
        const { id, competitionId, phase, homeId, awayId, date, week, round } = fixture;
        if (phase !== 'league' || !['jlo-d1', 'jlo-d2'].includes(competitionId)) continue;
        const pair = [homeId, awayId];
        const winner = Math.min(...pair);
        const tries = pair.map(club => club === winner ? 2 : 1);
        S.history.push({ fixtureId: id, competitionId, phase, season: S.season, competitionRound: round,
          week, date, pair, winner, tries, score: tries.map(n => 7 * n), stats: tries.map(n => ({ conversions: n })) });
      }
      world.planStages(S);
      return S.worldMode.leagues['jlo-d2'].finalist;
    })()
  `);
  assert.equal(engineRunner, 81, 'Le rang 2 reste enregistré par le moteur');

  const model = jeu.call('snapshot');
  const d2 = model.leagues.find(league => league.id === 'jlo-d2');
  const second = d2.rows[1];
  assert.equal(d2.phase, 'ended');
  assert.equal(d2.champion.id, 80);
  assert.equal(second.id, engineRunner);
  assert.equal(second.zone.kind, 'promotion-playoff');
  assert.equal(model.japanPromotion.pairs.find(pair => pair.lowerId === second.id).upperId,
    model.leagues.find(league => league.id === 'jlo-d1').rows[10].id,
    'Le deuxième rencontre toujours le onzième de D1');
  assert.equal(d2.finalist, null, 'Les deux onglets de Compétitions ne reçoivent aucun finaliste de D2');
});
