'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const Monde = require('./helpers/carriere-monde.cjs');
const project = require('../native/engine/rotation-premiere-ligne.cjs');

const numbers = [1, 2, 3];
const filled = game => game.positions.flatMap(row => [row.starter, row.reserve]).filter(Boolean);

test('Monde : trois échéances du vrai calendrier, changement d’affiche et projection sans mutation', () => {
 const jeu = Monde.ouvrir({ testVm: true });
 try {
  const model = Monde.creer(jeu, 0);
  const first = model.selection.frontRowRotation;
  assert.equal(first.today, model.meta.calendarToday);
  assert.deepEqual(first.games.map(game => game.id), model.calendar.filter(game => !game.played).slice(0, 3).map(game => game.id));
  assert.deepEqual(first.current.map(row => row.position), numbers);
  for (const game of first.games) {
   const ids = filled(game);
   assert.equal(ids.length, new Set(ids).size);
   for (const row of game.positions) for (const id of [row.starter, row.reserve].filter(Boolean)) {
    assert.ok(model.squad.find(player => player.id === id).qualifiedFrontRowPositions.includes(row.position));
   }
  }
  const world = jeu.bridge.vm.run(`(() => {
   const fixtures = S.worldMode.fixtures.filter(f => f.homeId === S.club || f.awayId === S.club);
   const cup = fixtures.find(f => f.competitionId === 'champions');
   return fixtures.filter(f => f.date >= cup.date).sort((a,b) => a.date.localeCompare(b.date)).slice(0, 3);
  })()`);
  assert.ok(new Set(world.map(game => game.competitionId)).size >= 2);
  const output = jeu.bridge.vm.run(`JSON.stringify((() => {
   const original = S.worldMode.fixtures;
   const ids = ${JSON.stringify(world.map(game => game.id))};
   try {
    S.worldMode.fixtures = original.filter(f => ids.includes(f.id));
    const before = JSON.stringify(S);
    const first = nativeModel().selection.frontRowRotation;
    if (JSON.stringify(S) !== before) throw Error('État modifié par la projection');
    S.worldMode.fixtures = S.worldMode.fixtures.filter(f => f.id !== ids[0]);
    const second = nativeModel().selection.frontRowRotation;
    return [first, second];
   } finally { S.worldMode.fixtures = original; }
  })())`);
  const [before, after] = JSON.parse(output);
  assert.deepEqual(before.games.map(game => game.id), Array.from(world, game => game.id));
  assert.deepEqual(after.games.map(game => game.id), Array.from(world, game => game.id).slice(1));
 } finally { jeu.fermer(); }
});

test('Un polyvalent, une place ; sélection datée, retour incertain et fatigue actuelle', () => {
 const jeu = Monde.ouvrir({ testVm: true });
 try {
  Monde.creer(jeu, 0);
  const assignFront = jeu.bridge.vm.run('nativePositionAptitudes.assignFront');
  const slots = [0, 1, 2, 15, 16, 17].map((slot, index) => ({
   slot, positionNumber: [1, 2, 3, 2, 1, 3][index],
   playerId: ['gauche', 'talon', 'droit', 'talonB', 'polyvalent', null][index],
  }));
  const squad = [
   ['gauche', [1], 68, 0], ['talon', [2], 82, 0], ['droit', [3], 90, 0],
   ['talonB', [2], 93, 0], ['polyvalent', [1, 3], 91, 0], ['blessé', [3], 86, 2],
  ].map(([id, qualifiedFrontRowPositions, condition, injury]) => ({ id, qualifiedFrontRowPositions, condition, injury }));
  const dates = ['2026-10-17', '2026-10-24', '2026-11-07'];
  const calendar = dates.map((date, index) => ({ id: 'm' + index, date, home: { id: 0 }, away: { id: index + 1 } }));
  const camp = { from: '2026-10-18', through: '2026-10-31', competitionId: 'selection-2026' };
  const releaseOn = (id, date) => id === 'gauche' && camp.from <= date && date <= camp.through ? camp : null;
  const args = { today: '2026-10-16', clubId: 0, calendar, squad, selection: { slots }, roster: squad, tour: [], releaseOn, assignFront };
  const data = project(args);
  assert.deepEqual(data.current.map(r => [r.selectedStarter, r.selectedReserve]), [
   ['gauche', 'polyvalent'], ['talon', 'talonB'], ['droit', null],
  ]);
  assert.deepEqual(data.games.map(game => filled(game).length), [5, 4, 5]);
  assert.equal(data.games[1].positions[0].starter, 'polyvalent');
  assert.equal(data.games[1].positions[2].reserve, null);
  assert.equal(data.games[2].positions[0].starter, 'gauche');
  assert.deepEqual(data.releases, [{ id: 'gauche', returnDate: '2026-11-01', dates: [dates[1]] }]);
  assert.deepEqual(data.medical, [{ id: 'blessé', kind: 'injury' }]);
  assert.deepEqual(data.fatigue, ['gauche']);
  assert.equal(data.advice.kind, 'depth');
  assert.ok(data.games.every(game => !filled(game).includes('blessé')));
  const tour = [{ id: 'gauche', from: '2026-11-01', through: '2026-11-07' }];
  const prolonged = project({ ...args, tour });
  assert.deepEqual(prolonged.releases, [{ id: 'gauche', returnDate: '2026-11-08', dates: dates.slice(1) }]);
  camp.competitionId = 'rugby-world-cup-2027';
  assert.equal(project(args).releases[0].returnDate, null);
  const espoir = { id: 'espoir', qualifiedFrontRowPositions: [3], condition: 94, injury: 0, calledUp: true };
  const avecEspoir = { ...args, squad: [...squad, espoir], roster: [...squad, { ...espoir, espoirLoan: 'm1' }] };
  assert.deepEqual(project(avecEspoir).games.map(game => filled(game).includes(espoir.id)), [false, true, false]);
 } finally { jeu.fermer(); }
});
