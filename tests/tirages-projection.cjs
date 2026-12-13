'use strict';
// Cérémonies de tirage servies à l'écran (native/engine/tirages-projection.cjs) : elles déroulent les poules que le
// moteur a déjà tirées (mêmes poules au bit près), sans rien écrire, et ne lèvent jamais d'erreur.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const P = require('../native/engine/tirages-projection.cjs');
const C = require('../native/engine/world-competitions.cjs').factory();
const R = require('../native/engine/world-registry.json');
const competitions = require('../native/engine/international-competitions.cjs');
const clubs = require('./fixtures/world-rules/initial-202627.json').clubs;

const clubsEntree = clubs.map(c => ({ id: c.id, leagueId: c.leagueId, shield: c.shield ?? null }));
const eliteEntrants = ['elite', 'prem', 'urc'].flatMap(l => clubs.filter(c => c.leagueId === l).slice(0, 8).map(c => c.id));
function melange(liste, graine) {
  const a = liste.slice();
  let s = graine * 9301 + 49297;
  for (let i = a.length - 1; i > 0; i--) { s = (s * 9301 + 49297) % 233280; const j = Math.floor(s / 233280 * (i + 1)); [a[i], a[j]] = [a[j], a[i]]; }
  return a;
}
// Comme annualEurope : un champion par ligue + le tenant, l'ordre de tirage mélangé.
function entreeElite(graine, club) {
  const parLigue = l => eliteEntrants.filter(id => clubs[id].leagueId === l);
  const protegees = [...new Set([parLigue('elite')[graine % 8], parLigue('prem')[graine % 8], parLigue('urc')[(graine * 3) % 8], parLigue('elite')[(graine + 3) % 8]])];
  const pools = C.drawPools({ competitionId: 'champions', clubs, participants: eliteEntrants, protectedIds: protegees, order: melange(eliteEntrants, graine) });
  return { season: 2, annee: 2027, club, clubs: clubsEntree, coupes: { champions: { participants: eliteEntrants, protegees, pools, premier: '2027-10-16', politique: null } } };
}

test('Coupe Élite : la cérémonie rend exactement les poules du moteur, boule par boule (100 tirages)', () => {
  for (let g = 0; g < 100; g++) {
    const entree = entreeElite(g, eliteEntrants[g % 24]);
    const avant = JSON.stringify(entree);
    const [c] = P.europe(entree);
    assert.ok(c, 'cérémonie servie, graine ' + g);
    assert.equal(JSON.stringify(entree), avant, 'rien n’est modifié');
    assert.deepEqual(c.poules, entree.coupes.champions.pools);
    assert.equal(c.boules.length, 24);
    const rejoue = c.poules.map(() => []);
    for (const b of c.boules) rejoue[b.poule].push(b.equipe);
    rejoue.forEach((p, i) => assert.deepEqual(p.slice().sort((x, y) => x - y), c.poules[i].slice().sort((x, y) => x - y)));
    assert.deepEqual(c.boules.map(b => b.chapeau), c.boules.map(b => b.chapeau).slice().sort((x, y) => x - y), 'chapeau par chapeau');
    assert.equal(c.engage, true);
    assert.equal(c.id, 'champions:2');
    assert.equal(c.nom, 'Coupe continentale Élite');
    assert.deepEqual(c.chapeauxNoms, ['tetes', 'elite', 'prem', 'urc']);
    // Pastilles « poule écartée » : seulement des règles réelles (jamais une impasse inventée).
    for (const b of c.boules) for (const e of b.ecartees) assert.ok(['ligue', 'bouclier'].includes(e.motif) && e.poule !== b.poule);
  }
  // Même saison, même cérémonie.
  assert.deepEqual(P.europe(entreeElite(7, 0)), P.europe(entreeElite(7, 0)));
});

test('Club non engagé : la cérémonie existe mais n’impose rien', () => {
  const autre = clubs.find(c => !eliteEntrants.includes(c.id)).id;
  const [c] = P.europe(entreeElite(3, autre));
  assert.equal(c.engage, false);
});

test('Sélectionneur seul : le club gardé par la partie n’est engagé dans aucune coupe (pas de courrier de tirage)', () => {
  const entree = entreeElite(4, eliteEntrants[4]);
  const vue = role => P.project({ meta: { calendarToday: '2027-08-16' }, international: { role } }, entree).europe[0];
  assert.equal(vue('nation').engage, false);
  assert.deepEqual(vue('nation').poules, entree.coupes.champions.pools, 'la cérémonie reste servie (Compétitions)');
  assert.equal(vue('dual').engage, true, 'double poste : son club est engagé');
  assert.equal(vue('club').engage, true);
  assert.equal(entree.club, eliteEntrants[4], 'entrée non modifiée');
});

test('Coupe Accession : tirage équilibré déroulé ; ancien tirage sans politique = pas de cérémonie, jamais d’erreur', () => {
  const base = R.initialEurope.challenge.flat();
  const clubsR = R.clubs.map(c => ({ id: c.id, leagueId: c.leagueId, shield: c.shield ?? null }));
  const pools = C.drawPools({ competitionId: 'challenge', clubs: R.clubs, participants: base, order: melange(base, 5), challengeDrawPolicy: C.CHALLENGE_DRAW_POLICY });
  const entree = pol => ({ season: 3, annee: 2028, club: base[0], clubs: clubsR, coupes: { challenge: { participants: base, protegees: [], pools, premier: null, politique: pol } } });
  const [c] = P.europe(entree('balanced-challenge-v1'));
  assert.deepEqual(c.poules, pools);
  assert.equal(c.boules.length, 18);
  assert.deepEqual(P.europe(entree(null)), []);
  // Poules contraires aux règles (données inattendues) : pas de cérémonie, pas d'erreur.
  const faux = pools.map(p => p.slice()); const x = faux[0][0]; faux[0][0] = faux[1][0]; faux[1][0] = x;
  const urc = id => R.clubs[id].leagueId;
  if (faux.some(p => p.filter(id => urc(id) === 'elite').length > 2 || p.filter(id => urc(id) === 'prem').length > 1)) {
    assert.deepEqual(P.europe({ ...entree('balanced-challenge-v1'), coupes: { challenge: { ...entree('balanced-challenge-v1').coupes.challenge, pools: faux } } }), []);
  }
});

test('Saison 1 (poules du registre) et entrées vides : aucune cérémonie, aucune erreur', () => {
  assert.deepEqual(P.europe(null), []);
  assert.deepEqual(P.europe({}), []);
  assert.deepEqual(P.project({ meta: { calendarToday: '2026-07-01' } }, null), { europe: [], mondial: [] });
  assert.deepEqual(P.project(null, { coupes: { champions: { participants: [1], pools: [[1]] } }, clubs: [] }), { europe: [], mondial: [] });
});

test('Le répartiteur de la VM expose la lecture du tirage européen (null hors carrière Monde)', () => {
  const dispatch = require('../native/engine/world-dispatch.cjs');
  const appels = [];
  const career = { tirageEurope: s => (appels.push(s), { season: s.season }) };
  const d = dispatch({ entries: ['e'], forState: s => (s && s.monde ? 'e' : null) }, () => career);
  assert.equal(typeof d.tirageEurope, 'function');
  assert.deepEqual(d.tirageEurope({ monde: true, season: 2 }), { season: 2 });
  assert.equal(d.tirageEurope({}), null);
  assert.equal(d.tirageEurope(null), null);
  assert.equal(appels.length, 1);
});

test('Mondial : seulement les éditions tirées par le jeu (2031 et suivantes), poules du moteur', () => {
  assert.equal(P.PREMIER_MONDIAL_TIRE, 2031);
  // 2027 : poules réelles figées, jamais de cérémonie.
  assert.deepEqual(P.mondialDuJour('2026-09-01'), []);
  assert.deepEqual(P.mondialDuJour('2027-11-13'), [], 'pas avant la finale 2027');
  const [m] = P.mondialDuJour('2027-11-14');
  assert.equal(m.id, 'mondial:2031');
  assert.equal(m.nom, 'Mondial des Nations');
  assert.equal(m.depuis, '2027-11-14');
  const e = competitions.createEdition('rugby-world-cup-2031');
  for (const f of e.fixtures.filter(f => f.phase === 'pool')) {
    const p = 'ABCDEF'.indexOf(f.pool);
    assert.ok(m.poules[p].includes(f.homeId) && m.poules[p].includes(f.awayId), 'poule ' + f.pool);
  }
  assert.equal(m.boules.length, 24);
  assert.equal(m.hote, 'USA');
  assert.equal(m.boules[0].equipe, 'USA'); assert.equal(m.boules[0].fixe, true); assert.equal(m.boules[0].poule, 0);
  for (const poule of m.poules) for (const bande of m.chapeaux) assert.equal(poule.filter(id => bande.includes(id)).length, 1);
  assert.equal(m.equipes.FRA.nom, 'France'); assert.equal(m.equipes.FRA.drapeau, 'fr');
  assert.ok(Object.values(m.equipes).every(x => typeof x.drapeau === 'string'));
  // Pendant le Mondial 2031 la cérémonie reste lisible ; après sa finale, c'est celle de 2035.
  assert.equal(P.mondialDuJour('2031-10-10')[0].id, 'mondial:2031');
  const [m35] = P.mondialDuJour('2031-11-20');
  assert.equal(m35.id, 'mondial:2035');
  assert.equal(m35.hote, null, 'hôte hors de la poule A : rien de figé');
  // Données servies indépendantes du cache.
  P.mondialDuJour('2028-01-01')[0].boules.length = 0;
  assert.equal(P.mondialDuJour('2028-01-01')[0].boules.length, 24);
});
