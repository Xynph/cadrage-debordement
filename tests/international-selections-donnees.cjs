'use strict';
// Données de l'écran Sélections (30/11/2026) : classement mondial réel (114 nations), fenêtres de la saison,
// pressentis de mon club, postes de sélectionneur. Moteur seul, sans Godot.
const assert = require('node:assert/strict');
const test = require('node:test');
const vm = require('node:vm');
const competitions = require('../native/engine/international-competitions.cjs');
const callups = require('../native/engine/international-callups.cjs');
const { createInternationalCareer } = require('../native/engine/international-career.cjs');
const selections = require('../native/engine/international-selections.cjs');
const createNativeInternational = require('../native/engine/international-native.cjs');
const classement = require('../native/engine/classement-mondial.json');

const CHANCES = ['probable', 'possible', 'peu_probable'];

function harness({ date = '2027-01-10', seed = 42, extra = {} } = {}) {
  const make = (id, rating, pos = 'Talonneur', slot = 2) => ({ id, name: 'Joueur ' + id, pos, fam: 1, age: 27, rating, condition: 100, injury: 0,
    primaryPosition: slot, primaryPositions: [slot], secondaryPositions: [], positionRatings: { [slot]: rating }, qualifiedFrontRowPositions: [2] });
  const mine = [make('lnr:star', 96), make('lnr:bench', 70, 'Centre', 12)];
  const rival = [make('lnr:rival', 80)];
  const ctx = vm.createContext({ S: { club: 0, clubs: [{ id: 0, players: mine }, { id: 1, players: rival }], phase: 'league', worldMode: { day: 0 } },
    CDWorldCareer: { active: () => true, calendarToday: () => date, nextOpening: () => '2027-08-16' }, roleNote: p => p.rating,
    nativePositionAptitudes: { project: p => Object.fromEntries(['primaryPosition', 'primaryPositions', 'secondaryPositions', 'positionRatings', 'qualifiedFrontRowPositions'].map(key => [key, p[key]])) },
    ...extra });
  const facts = { nations: { FRA: ['France', 'fr'], ENG: ['Angleterre', 'gb-eng'] },
    players: { 'lnr:star': { seniorNation: 'FRA', seniorCaps: 30 }, 'lnr:bench': { seniorNation: 'FRA', seniorCaps: 0 }, 'lnr:rival': { seniorNation: 'FRA', seniorCaps: 3 } } };
  const native = createNativeInternational(source => vm.runInContext(source, ctx), ctx, facts, true);
  native.initialize(seed, { nationalRole: 'club' });
  const model = { club: { id: 0 }, meta: { calendarToday: date } };
  native.project(model);
  return { native, model, ctx };
}

test('classement mondial : 114 nations réelles, rangs uniques 1..114, 24 sélections jouables reliées', () => {
  const { model } = harness();
  const rankings = model.international.rankings;
  assert.equal(rankings.length, 114);
  assert.deepEqual(rankings.map(row => row.rank), Array.from({ length: 114 }, (_, i) => i + 1));
  assert.equal(new Set(rankings.map(row => row.nation)).size, 114);
  for (let i = 1; i < rankings.length; i++) assert.ok(rankings[i - 1].points >= rankings[i].points);
  const playable = rankings.filter(row => row.playable);
  assert.equal(playable.length, 24);
  assert.deepEqual(new Set(playable.map(row => row.nation)), new Set(model.international.teams.map(team => team.id)));
  for (const row of rankings) assert.ok(typeof row.name === 'string' && row.name && typeof row.flag === 'string');
  // Avant tout test joué depuis la création : la liste publique du 30/11/2026.
  assert.deepEqual(rankings.map(row => row.points), classement.nations.map(row => row.points));
  assert.equal(rankings.find(row => row.nation === 'BEL').playable, false);
});

test('classement mondial : méthode officielle d’échange de points (sens, plafond, ×1,5, ×2, sans domicile)', () => {
  const game = createInternationalCareer(competitions, callups, { players: {} });
  const state = game.initial('2027-01-20', 7);
  const before = game.rankingPoints(state, ['FRA', 'IRE', 'NZL', 'ENG', 'SCO', 'WAL', 'ITA']);
  const after = game.advance(state, { from: state.date, to: '2027-03-31', players: [] }).state;
  const points = game.rankingPoints(after, Object.keys(before));
  const results = Object.values(after.results['2027']);
  assert.ok(results.length > 0);
  // Somme nulle : ce que l'un gagne, l'autre le perd.
  const total = list => Object.values(list).reduce((a, b) => a + b, 0);
  assert.ok(Math.abs(total(points) - total(before)) < 0.05, 'Tournoi à somme nulle');
  assert.notDeepEqual(points, before);
  // Premier week-end du Tournoi : le vainqueur prend des points au perdant, jamais l'inverse.
  const six = competitions.createEdition('six-nations-2027');
  const first = six.fixtures.map(row => row.date).sort()[0];
  const dayAfter = new Date(Date.parse(first) + 86400000).toISOString().slice(0, 10);
  const next = game.advance(state, { from: state.date, to: dayAfter, players: [] }).state;
  const played = six.fixtures.filter(row => row.date === first).map(row => [row, next.results['2027'][row.id]]);
  assert.ok(played.length > 0 && played.every(([, result]) => result));
  for (const [fixture, result] of played) {
    const single = state;
    const [home, away] = [fixture.homeId, fixture.awayId];
    const was = game.rankingPoints(single, [home, away]), now = game.rankingPoints(next, [home, away]);
    if (result.home > result.away) assert.ok(now[home] >= was[home] && now[away] <= was[away]);
    if (result.home < result.away) assert.ok(now[home] <= was[home] && now[away] >= was[away]);
    const swing = Math.abs(now[home] - was[home]);
    assert.ok(swing <= 3.0001, 'au plus 2 points (×1,5 pour un écart > 15)');
  }
  assert.equal(game.validate(JSON.parse(JSON.stringify(after))), true, 'classement persisté dans l’état international');
});

test('fenêtres de la saison triées avec statut, pressentis de mon club en mots', () => {
  const { model } = harness();
  const windows = model.international.availability.seasonWindows;
  assert.ok(windows.length > 0);
  for (let i = 1; i < windows.length; i++) assert.ok(windows[i - 1].from <= windows[i].from);
  for (const row of windows) {
    assert.ok(['passee', 'en_cours', 'a_venir'].includes(row.status));
    assert.ok(row.from >= '2026-06-01' && row.through <= '2027-07-31' && row.competition);
    assert.equal(row.status, row.through < '2027-01-10' ? 'passee' : row.from > '2027-01-10' ? 'a_venir' : 'en_cours');
  }
  const pressentis = model.international.pressentis;
  assert.ok(pressentis.length >= 1, 'le titulaire français du club est pressenti pour le Tournoi');
  for (const row of pressentis) {
    assert.ok(['lnr:star', 'lnr:bench'].includes(row.playerId), 'seulement mon club');
    assert.ok(CHANCES.includes(row.chance));
    assert.ok(row.absenceWeeks[0] >= 1 && row.absenceWeeks[0] <= row.absenceWeeks[1]);
    assert.ok(row.returnFrom <= row.returnThrough && row.from > '2027-01-10');
  }
  for (let i = 1; i < pressentis.length; i++) assert.ok(CHANCES.indexOf(pressentis[i - 1].chance) <= CHANCES.indexOf(pressentis[i].chance));
  assert.equal(pressentis.find(row => row.playerId === 'lnr:star')?.chance, 'probable');
  assert.ok(!pressentis.some(row => row.playerId === 'lnr:rival'));
});

test('postes de sélectionneur : statuts, salaires, offres reçues, poste occupé refusé', () => {
  const { native, model, ctx } = harness();
  const { jobs, managerReputation } = model.international;
  assert.ok(Number.isInteger(managerReputation) && managerReputation >= 0 && managerReputation <= 100);
  assert.equal(jobs.length, 24);
  for (const job of jobs) {
    assert.ok(['offre', 'vacant', 'interim', 'en_place'].includes(job.status));
    assert.ok(job.salaryMin <= job.salaryMax && job.contractMin <= job.contractMax);
    assert.ok(job.reputationRequired >= 0 && job.reputationRequired <= 100);
    assert.equal(job.chance === null, job.status === 'en_place');
    if (job.chance !== null) assert.ok(['elevees', 'moyennes', 'faibles'].includes(job.chance));
    assert.equal(job.offerReceived, job.status === 'offre');
    if (job.offerReceived) assert.ok(job.reputationRequired <= managerReputation);
  }
  assert.ok(jobs.filter(job => job.offerReceived).length <= 3);
  const byTier = jobs.slice().sort((a, b) => a.tier - b.tier);
  assert.ok(byTier[0].salaryMax > byTier.at(-1).salaryMax, 'le mieux classé paie mieux');
  const occupied = jobs.find(job => job.status === 'en_place');
  assert.ok(occupied);
  const before = JSON.stringify(ctx.S.national);
  assert.throws(() => native.command('national_take_job', { role: 'dual', nation: occupied.nation, confirmed: true }), /occupé/);
  assert.equal(JSON.stringify(ctx.S.national), before);
  // Candidatures (07/12/2026) : un poste libre ne se prend plus sans offre ; on y postule.
  const open = jobs.find(job => job.status !== 'en_place');
  if (open) {
    assert.throws(() => native.command('national_take_job', { role: 'dual', nation: open.nation, confirmed: true }), /offre de la sélection est nécessaire/);
    assert.equal(JSON.stringify(ctx.S.national), before);
    native.command('national_apply', { nation: open.nation });
    assert.equal(ctx.S.national.candidatures?.length, 1);
    assert.equal(ctx.S.national.candidatures[0].nation, open.nation);
    assert.ok(!ctx.S.national.role?.nation);
  }
  // La réputation du manager vient du profil de mobilité quand il existe.
  const famous = harness({ extra: { managerMobilityProfile: () => 97 } }).model.international;
  assert.equal(famous.managerReputation, 97);
  assert.ok(famous.jobs.filter(job => job.offerReceived).length >= jobs.filter(job => job.offerReceived).length);
  // Plus réputé, chances au moins égales sur chaque poste libre.
  const rang = chance => ['faibles', 'moyennes', 'elevees'].indexOf(chance);
  for (const job of jobs.filter(item => item.chance !== null)) {
    const autre = famous.jobs.find(item => item.nation === job.nation);
    if (autre?.chance) assert.ok(rang(autre.chance) >= rang(job.chance), job.nation);
  }
});

test('déterminisme : même graine, mêmes valeurs ; fonctions pures sans Math.random', () => {
  const a = harness().model.international, b = harness().model.international;
  for (const key of ['rankings', 'pressentis', 'jobs', 'managerReputation']) assert.deepEqual(a[key], b[key]);
  assert.deepEqual(a.availability.seasonWindows, b.availability.seasonWindows);
  const random = Math.random;
  Math.random = () => { throw Error('Math.random interdit'); };
  try { harness(); } finally { Math.random = random; }
  const board = seed => selections.jobBoard({ teams: a.teams, rankings: a.rankings, seed, date: '2027-01-10', reputation: 60 });
  assert.deepEqual(board(5), board(5));
});

test('pressentis : jamais dans une fenêtre passée ni commencée, à toute date de la saison', () => {
  for (const date of ['2026-09-26', '2026-10-31', '2026-11-20', '2027-01-10', '2027-01-31', '2027-03-05', '2027-06-20']) {
    const { model } = harness({ date });
    for (const row of model.international.pressentis) {
      assert.ok(row.from > date, `${date} : pressenti pour ${row.competition} dont la fenêtre commence le ${row.from}`);
      assert.ok(row.through >= row.from && row.returnFrom > row.from, `${date} : retour après le départ`);
    }
  }
});

test('prochaine fenêtre de chaque sélection : début ET fin, même au-delà des 90 jours et de la saison', () => {
  const { model } = harness();
  const next = model.international.availability.nationWindows;
  const date = '2027-01-10';
  assert.ok(next && Object.keys(next).length > 0, 'au moins une sélection a une fenêtre à venir');
  for (const [nation, window] of Object.entries(next)) {
    assert.ok(window.from && window.through && window.from <= window.through, nation + ' : début et fin');
    assert.ok(window.through >= date, nation + ' : fenêtre non terminée');
    assert.ok(window.competition, nation + ' : compétition nommée');
  }
  const horizon = new Date(Date.parse(date + 'T00:00:00Z') + 90 * 86400000).toISOString().slice(0, 10);
  assert.ok(Object.values(next).some(window => window.from > horizon), 'des fenêtres au-delà des 90 jours sont exposées (RETOUR de juillet)');
  assert.deepEqual(selections.nationWindows([{ competitionId: 'x', nation: 'FRA', from: '2027-07-01', through: '2027-07-20' },
    { competitionId: 'y', nation: 'FRA', from: '2027-03-01', through: '2027-03-15' }, { competitionId: 'z', nation: 'FRA', from: '2026-01-01', through: '2026-01-05' }], date),
  { FRA: { competitionId: 'y', competition: 'y', from: '2027-03-01', through: '2027-03-15' } });
});
