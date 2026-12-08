'use strict';
// « Journée des jeunes » et « enfant du club » (module pur, non branché).
const assert = require('node:assert/strict');
const { test } = require('node:test');
const vm = require('node:vm');
const journeeJeunes = require('../native/engine/journee-jeunes.cjs');
const academyGroups = require('../native/engine/academy-groups.cjs');

const J = journeeJeunes();
const POS = ['Pilier gauche', 'Talonneur', 'Pilier droit', 'Deuxième ligne', 'Deuxième ligne', 'Troisième ligne', 'Troisième ligne', 'Numéro 8',
  'Demi de mêlée', 'Demi d’ouverture', 'Ailier', 'Centre', 'Centre', 'Ailier', 'Arrière'];
const jeune = (n, pos = POS[0], age = 16) => ({ id: `youth-0-2-${70000 + n}`, name: `Jeune ${n}`, pos, age });
const fourchettes = liste => Object.fromEntries(liste.map(([p, m]) => [p.id, { potentialRange: { min: m - 2, max: m + 2 } }]));
const plain = x => JSON.parse(JSON.stringify(x));

test('Enfant du club : sorti du centre de ce club, pas un bouche-trou ni un joueur de la base', () => {
  assert.deepEqual(J.formation('youth-4-3-70012'), { clubId: 4, saison: 3 });
  for (const n of [0, 14, 9000, 19999, 60000, 70112]) assert.ok(J.estEnfantDuClub({ id: `youth-4-1-${n}` }, 4), String(n));
  assert.ok(!J.estEnfantDuClub({ id: 'youth-4-1-60000' }, 5));
  for (const n of [15, 100, 122, 300, 314, 500, 600, 614, 900, 8999, 20000, 20014, 59999]) assert.ok(!J.estEnfantDuClub({ id: `youth-4-1-${n}` }, 4), String(n));
  for (const id of ['player-12', 'small-1-0-0', undefined]) assert.ok(!J.estEnfantDuClub({ id }, 4), String(id));
});

test('Enfants du club : effectif, centre et partis, sans doublon, du plus ancien au plus récent', () => {
  const r = J.enfantsDuClub(0, {
    effectif: [{ id: 'youth-0-3-70001' }, { id: 'youth-0-1-60000' }, { id: 'player-1' }],
    centre: [{ id: 'youth-0-4-70000' }, { id: 'youth-0-1-60000' }],
    ailleurs: [{ id: 'youth-0-2-70002' }, { id: 'youth-9-2-70002' }],
  });
  assert.deepEqual(r.effectif.map(p => p.promotion), [1, 3]);
  assert.deepEqual(r.centre.map(p => p.id), ['youth-0-4-70000']);
  assert.deepEqual(r.ailleurs.map(p => p.id), ['youth-0-2-70002']);
  assert.deepEqual(r.partEffectif, { enfants: 2, total: 3 });
});

test('Journée : classement par l’estimation du staff, trois à la une, postes en manque, aucune valeur exacte', () => {
  const a = jeune(1, 'Talonneur'), b = jeune(2, 'Centre'), c = jeune(3, 'Arrière'), d = { ...jeune(4, 'Ailier', 15), prodigy: true };
  const anciens = [jeune(10, 'Talonneur'), jeune(11, 'Talonneur'), jeune(12, 'Centre', 17), jeune(13, 'Arrière', 19)];
  const entree = {
    saison: 2, candidats: [a, b, c, d], juniors: anciens, postes: POS,
    connaissance: fourchettes([[a, 70], [b, 84], [c, 76], [d, 91], [anciens[0], 70], [anciens[1], 70], [anciens[2], 70]]),
  };
  const r = J.journee(entree);
  assert.deepEqual(r.aLaUne, [d.id, b.id, c.id]);
  assert.deepEqual(r.jeunes.map(p => p.rang), [1, 2, 3, 4]);
  assert.equal(r.jeunes[0].prodige, true);
  assert.equal(r.jeunes.find(p => p.id === a.id).posteEnManque, false);
  assert.equal(r.jeunes.find(p => p.id === c.id).posteEnManque, true);
  assert.equal(r.verdict, 'très prometteuse');
  assert.deepEqual(r.postesEnManque.find(p => p.pos === 'Centre'), { pos: 'Centre', places: 3, candidats: 1 });
  assert.ok(!r.postesEnManque.some(p => p.pos === 'Talonneur'));

  // Les valeurs exactes ne changent rien et ne sortent jamais.
  const piege = x => ({ ...x, rating: 99, potential: 99, dev: { potential: 99 } });
  const r2 = J.journee({ ...entree, candidats: entree.candidats.map(piege), juniors: anciens.map(piege) });
  assert.deepEqual(r2, r);
  assert.doesNotMatch(JSON.stringify(r2), /"(rating|potential|dev)"/);
});

test('Journée : verdict selon l’écart avec les Juniors présents, nul sans repère, rien sans promotion', () => {
  const ancien = jeune(10);
  const verdict = (nouveau, juniors = [ancien]) => J.journee({
    saison: 2, candidats: [jeune(1)], juniors, postes: POS, connaissance: fourchettes([[jeune(1), nouveau], [ancien, 70]]),
  }).verdict;
  assert.deepEqual([74, 71, 67, 66].map(n => verdict(n)), ['très prometteuse', 'prometteuse', 'dans la moyenne', 'modeste']);
  assert.equal(verdict(74, []), null);
  assert.equal(J.journee({ saison: 2, candidats: [], postes: POS }), null);
});

test('Verdict : les cinq meilleurs de chaque côté, ni plus ni moins', () => {
  const promo = [90, 90, 90, 60, 60, 30].map((m, i) => [jeune(i), m]);
  const anciens = [75, 75, 75, 75, 75, 10].map((m, i) => [jeune(20 + i), m]);
  const r = J.journee({ saison: 2, candidats: promo.map(x => x[0]), juniors: anciens.map(x => x[0]), postes: POS, connaissance: fourchettes([...promo, ...anciens]) });
  assert.equal(r.verdict, 'prometteuse'); // 78 contre 75
});

test('Juniors : 17 ans compte, 18 ans ne compte ni pour le verdict ni pour les postes', () => {
  const a = jeune(1, 'Talonneur'), dix7 = jeune(20, 'Talonneur', 17), dix8 = jeune(21, 'Talonneur', 18);
  const r = J.journee({ saison: 2, candidats: [a], juniors: [dix7, dix8], postes: POS, connaissance: fourchettes([[a, 75], [dix7, 70], [dix8, 90]]) });
  assert.equal(r.verdict, 'très prometteuse'); // 75 contre 70 ; avec le joueur de 18 ans : 75 contre 80
  assert.deepEqual(r.postesEnManque.find(p => p.pos === 'Talonneur'), { pos: 'Talonneur', places: 1, candidats: 1 });
});

test('Classement : au milieu de la fourchette, pas à son bas ni à son haut', () => {
  const x = jeune(1), y = jeune(2), z = jeune(3);
  const r = J.journee({ saison: 2, candidats: [z, y, x], postes: POS, connaissance: {
    [x.id]: { potentialRange: { min: 60, max: 90 } }, [y.id]: { potentialRange: { min: 72, max: 74 } }, [z.id]: { potentialRange: { min: 40, max: 92 } },
  } });
  assert.deepEqual(r.aLaUne, [x.id, y.id, z.id]);
});

test('Branchement : les jeunes du centre et des nouvelles générations sont reconnus, le module marche en texte', () => {
  const S = {
    academyGroupPolicy: 3, club: 0, season: 1, phase: 'league', aiRosterVersion: 2,
    clubs: [0, 1].map(id => ({ id, name: `Club ${id}`, players: [] })),
    aiRoster: { version: 2, academies: [{ clubId: 1, players: [] }] },
    market: [], economy: { freeAgents: [] }, development: { academy: [], retired: [] },
  };
  const context = vm.createContext({
    POS, FAMILIES: [0, 1, 0, 2, 2, 3, 3, 3, 4, 5, 6, 7, 7, 6, 8], S, news: () => {},
    academyPlayer: (club, slot, season, index) => ({ id: `youth-${club}-${season}-${index}`, pos: POS[slot], age: 17, academy: true, rating: 50, dev: { potential: 70 } }),
  });
  const groups = vm.runInContext(`(${academyGroups.toString()})()`, context);
  const module_ = vm.runInContext(`(${journeeJeunes.toString()})()`, context);
  groups.start(S);
  S.season = 2;
  groups.afterSeason(S, 0);
  const jeunes = [...S.development.academy, ...S.academyIntake.players];
  assert.ok(jeunes.length > 60);
  assert.ok(jeunes.every(p => module_.estEnfantDuClub(p, 0)));
  const avant = JSON.stringify(S);
  const r = module_.journee({ saison: S.season, candidats: S.academyIntake.players, juniors: S.development.academy, postes: POS });
  assert.equal(r.effectif, S.academyIntake.players.length);
  assert.equal(plain(r).verdict, null);
  assert.equal(JSON.stringify(S), avant, 'lecture seule');
});
