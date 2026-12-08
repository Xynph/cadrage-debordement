'use strict';
// Tirages au sort en cérémonie : module pur, non branché (aucune carrière ne l'appelle).
const assert = require('node:assert/strict');
const { test } = require('node:test');
const T = require('../native/engine/tirages-ceremonie.cjs');
const C = require('../native/engine/world-competitions.cjs').factory();
const R = require('../native/engine/world-registry.json');
const { defaultRankings } = require('../native/engine/international-2027.cjs');
const { worldCupGroups } = require('../native/engine/international-edition-calendar.cjs');
const clubs = require('./fixtures/world-rules/initial-202627.json').clubs;

const eliteEntrants = ['elite', 'prem', 'urc'].flatMap(l => clubs.filter(c => c.leagueId === l).slice(0, 8).map(c => c.id));
const protegees = [0, 30, 40, 31];
const specElite = () => T.specElite({ clubs, participants: eliteEntrants, protegees });

function verifierElite(poules) {
  assert.equal(poules.length, 4);
  assert.equal(new Set(poules.flat()).size, 24);
  for (const poule of poules) {
    assert.equal(poule.length, 6);
    assert.equal(poule.filter(id => protegees.includes(id)).length, 1, 'une tête de série par poule');
    for (const l of ['elite', 'prem', 'urc']) assert.equal(poule.filter(id => clubs[id].leagueId === l).length, 2);
    const urc = poule.filter(id => clubs[id].leagueId === 'urc');
    assert.notEqual(clubs[urc[0]].shield, clubs[urc[1]].shield, 'deux clubs du même bouclier');
  }
}

test('tirage Élite : même graine, même tirage boule par boule ; autre graine, autre tirage', () => {
  const a = T.tirer(specElite(), 'saison-2027'), b = T.tirer(specElite(), 'saison-2027');
  assert.deepEqual(a, b);
  assert.equal(a.boules.length, 24);
  verifierElite(a.poules);
  const differents = ['x1', 'x2', 'x3', 'x4', 'x5'].filter(g => JSON.stringify(T.tirer(specElite(), g).poules) !== JSON.stringify(a.poules));
  assert.ok(differents.length >= 4, 'les graines changent le tirage');
});

test('tirage Élite : 300 graines, jamais d’impasse, règles toujours respectées', () => {
  let ecartesPourImpasse = 0;
  for (let g = 0; g < 300; g++) {
    const t = T.tirer(specElite(), g);
    verifierElite(t.poules);
    // Les boules tombent chapeau par chapeau, dans l'ordre des chapeaux.
    assert.deepEqual(t.boules.map(b => b.chapeau), t.boules.map(b => b.chapeau).slice().sort((x, y) => x - y));
    ecartesPourImpasse += t.boules.reduce((n, b) => n + b.ecartees.filter(e => e.motif === 'impasse').length, 0);
  }
  assert.ok(ecartesPourImpasse > 0, 'le contrôle anti-impasse a réellement servi');
});

test('Élite : la mise en scène d’un tirage du moteur rend exactement ses poules', () => {
  const pools = C.drawPools({ competitionId: 'champions', clubs, participants: eliteEntrants, protectedIds: protegees, order: eliteEntrants.slice().reverse() });
  const scene = T.derouler(pools, specElite(), 'scene');
  assert.deepEqual(scene.poules, pools);
  assert.equal(scene.boules.length, 24);
  const final = Array.from({ length: 4 }, () => []);
  for (const b of scene.boules) final[b.poule].push(b.equipe);
  for (let p = 0; p < 4; p++) assert.deepEqual(final[p].slice().sort((x, y) => x - y), pools[p].slice().sort((x, y) => x - y));
  assert.deepEqual(T.derouler(pools, specElite(), 'scene'), scene);
});

test('une poule finale contraire aux règles est refusée par la mise en scène', () => {
  const pools = C.drawPools({ competitionId: 'champions', clubs, participants: eliteEntrants, protectedIds: protegees, order: eliteEntrants });
  const faux = pools.map(p => p.slice());
  const elite0 = faux[0].find(id => clubs[id].leagueId === 'elite' && !protegees.includes(id));
  const urc1 = faux[1].find(id => clubs[id].leagueId === 'urc' && !protegees.includes(id));
  faux[0][faux[0].indexOf(elite0)] = urc1; faux[1][faux[1].indexOf(urc1)] = elite0;
  assert.throws(() => T.derouler(faux, specElite(), 1), /contraire aux règles/);
});

test('Accession : quotas du modèle respectés sur 200 graines, mise en scène du tirage équilibré du moteur', () => {
  const base = R.initialEurope.challenge.flat();
  const spec = T.specAccession({ clubs: R.clubs, participants: base });
  for (let g = 0; g < 200; g++) {
    const t = T.tirer(spec, 'acc' + g);
    for (const poule of t.poules) {
      assert.equal(poule.length, 6);
      const n = l => poule.filter(id => R.clubs[id].leagueId === l).length;
      assert.ok(n('urc') <= 3 && n('elite') <= 2 && n('prem') <= 1 && n('guest') <= 1);
    }
  }
  const pools = C.drawPools({ competitionId: 'challenge', clubs: R.clubs, participants: base, order: base, challengeDrawPolicy: C.CHALLENGE_DRAW_POLICY });
  assert.deepEqual(T.derouler(pools, spec, 'acc').poules, pools);
});

test('Mondial : une nation par bande, hôte en poule A, jamais d’impasse', () => {
  assert.equal(defaultRankings.length, 24);
  const hote = defaultRankings[8];
  const spec = T.specMondial({ classement: defaultRankings, hote });
  for (let g = 0; g < 200; g++) {
    const t = T.tirer(spec, 'mondial' + g);
    assert.ok(t.poules[0].includes(hote));
    assert.equal(t.boules[0].equipe, hote); assert.equal(t.boules[0].fixe, true);
    for (const poule of t.poules) {
      assert.equal(poule.length, 4);
      for (const bande of spec.chapeaux) assert.equal(poule.filter(id => bande.includes(id)).length, 1);
    }
  }
});

test('Mondial : la mise en scène rend les poules du moteur (édition 2031, hôte placé)', () => {
  const seq = [0.1, 0.7, 0.3, 0.9, 0.5, 0.2, 0.8, 0.4];
  let i = 0;
  const groups = worldCupGroups(2031, () => seq[i++ % seq.length]);
  const pools = groups.map(([, teams]) => teams);
  const hote = pools[0][0];
  const scene = T.derouler(pools, T.specMondial({ classement: defaultRankings, hote }), 2031);
  assert.deepEqual(scene.poules, pools);
  assert.equal(scene.boules[0].equipe, hote);
});

test('contraintes impossibles : refus net avant la première boule', () => {
  const spec = { poules: 2, taille: 2, chapeaux: [['a', 'b', 'c', 'd']], equipes: { a: { ligue: 'x' }, b: { ligue: 'x' }, c: { ligue: 'x' }, d: { ligue: 'y' } }, maxParLigue: 1 };
  assert.throws(() => T.tirer(spec, 1), /impossibles/);
  assert.throws(() => T.tirer({ ...spec, chapeaux: [['a', 'b', 'c']] }, 1), /remplit pas/);
});
