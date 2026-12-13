'use strict';
const assert = require('node:assert/strict');
const { createHash } = require('node:crypto');
const { GRAINES, CURSEURS, checkpointBanc } = require('./helpers/temoins-banc.cjs');

// Témoins relevés sur les carrières Monde complètes de 5be6ded35, avant réduction.
// Les feuilles dépendent aussi de la forme récente, et les consignes de fin de match du classement.
const attendus = [
  [827381, 'cf4c3c045126f89b77e46428e1a12efc77a96bd9e3a91f7dc137fe16c395ca9a'],
  [4242,   'e0370be6cde4dc43688d58c488bb811194217184cced0f8996819be25f939d5f'],
  [1729,   '4ee0f88daa9da4eb4114959d7d8765119e7944cb0f0ad4de0d18aa420396e66c'],
  [271828, '431bc159c1436264a93740d70d05a092643c07c1ff540a85b888cb7a92b980ce'],
  [314159, '065c54f4b66ec78a178e055006792ab4be939569be41fde178bf2fe6a04a1f58'],
];

assert.deepEqual(GRAINES, attendus.map(([graine]) => graine));
for (const [graine, empreinte] of attendus) {
  const cp = checkpointBanc(graine), s = JSON.parse(cp.text);
  assert.equal(s.club, 102);
  assert.equal(s.worldMode.catalogue, 'rugby-world-2026-11-09-champ-v5');
  const elite = s.worldMode.leagues.elite.members;
  const effectifs = elite.map(id =>
    s.clubs[id].players.map(p => [p.id, p.pos, p.rating, p.condition, p.injury, s.matchNotes.joueurs[p.id]?.f || []]));
  const resultats = s.history.filter(r => r.competitionId === 'elite').map(r => [r.fixtureId, r.week, r.pair, r.score, r.tries]);
  const espoirs = s.aiRoster.academies.filter(a => elite.includes(a.clubId)).map(a =>
    [a.clubId, s.espoirsMatch.clubs[a.clubId]?.plan, a.players.map(p => [p.id, p.rating, p.nativeAttributesV1])]);
  const hash = createHash('sha256').update(JSON.stringify([effectifs, resultats, espoirs])).digest('hex');
  assert.deepEqual([cp.seed, hash], [CURSEURS.get(graine), empreinte], 'curseur et effectifs du témoin ' + graine);
}
console.log('Banc : curseurs et effectifs des cinq carrières Monde de référence identiques.');
