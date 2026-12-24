'use strict';
// « Enjeu du match » (bandeau avant le coup d'envoi) : lecture seule du modèle (native/engine/enjeu-match.cjs).
// Derby, revanche, série, maintien, qualification, phase à élimination ; aucun enjeu = aucun bandeau ; modèle intact.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const E = require('../native/engine/enjeu-match.cjs');

const club = (id, abbr) => ({ id, abbr, name: abbr + ' XV' });
const moi = club(7, 'TRC'), a = club(1, 'BOR'), b = club(2, 'LAR'), c = club(3, 'PAU'), d = club(4, 'TLN');
const match = (n, date, dom, ext, extra = {}) => ({ id: 'elite:2026:league:' + n, date, phase: 'league', competitionId: 'elite', competitionRound: n, home: dom, away: ext, played: false, score: null, neutral: false, ...extra });
const joue = (n, date, dom, ext, s) => match(n, date, dom, ext, { played: true, score: s });
// Ligue de 14 : rang de chaque club fourni par `rangs` (id → rang), zones comme le moteur.
const ligue = rangs => ({
  id: 'elite',
  zones: [{ from: 1, to: 2, kind: 'bye' }, { from: 3, to: 6, kind: 'playoff' }, { from: 13, to: 13, kind: 'relegation-playoff' }, { from: 14, to: 14, kind: 'relegation' }],
  rows: Object.entries(rangs).map(([id, rank]) => ({ id: +id, rank, played: 9, points: 60 - rank * 3 })),
});
function modele({ rangs = { 7: 9, 1: 9 }, calendar, next, extra = {} } = {}) {
  const prochain = match(9, '2027-01-17', moi, a);
  return {
    club: moi,
    meta: { mode: 'world', leagueId: 'elite', calendarToday: '2027-01-15' },
    calendar: calendar || [prochain],
    next: next || { pair: [7, 1], home: moi, away: a, phase: 'league', competitionId: 'elite', leagueId: 'elite', neutral: false },
    leagues: [ligue(rangs)],
    squad: [{ age: 27, appearances: 8 }],
    ...extra,
  };
}
const cles = m => (E.build(m)?.etiquettes || []).map(e => e.cle);

test('aucun enjeu particulier : pas de bandeau', () => {
  assert.equal(E.build(modele()), null);
});

test('hors carrière Monde ou sans prochain match : null', () => {
  assert.equal(E.build(null), null);
  assert.equal(E.build({ ...modele(), meta: { mode: 'legacy' } }), null);
  assert.equal(E.build({ ...modele(), next: null }), null);
});

test('derby : la rivalité du registre est nommée', () => {
  const m = modele();
  m.next.derby = { tension: 70 };
  const r = E.build(m);
  assert.deepEqual(r.etiquettes, [{ cle: 'derby', texte: 'Derby' }]);
  assert.deepEqual([r.adversaire, r.lieu], ['BOR', 'Domicile']);
});

test('revanche : défaite subie plus tôt contre le même adversaire', () => {
  const m = modele({ calendar: [joue(0, '2026-09-05', a, moi, [30, 10]), match(9, '2027-01-17', moi, a)] });
  assert.deepEqual(cles(m), ['revanche']);
  // Une victoire contre lui n'est pas une revanche.
  const v = modele({ calendar: [joue(0, '2026-09-05', a, moi, [10, 30]), match(9, '2027-01-17', moi, a)] });
  assert.equal(E.build(v), null);
});

test('série : trois victoires ou plus d’affilée, ou trois défaites, avec le nombre', () => {
  const jeu = (...s) => s.map((r, i) => joue(i, '2026-09-' + String(5 + i * 7).padStart(2, '0'), moi, [b, c, d, c, d][i % 5], r === 'V' ? [20, 10] : r === 'D' ? [10, 20] : [10, 10]));
  const avec = rs => modele({ calendar: [...jeu(...rs), match(9, '2027-01-17', moi, a)] });
  assert.deepEqual(E.build(avec(['D', 'V', 'V', 'V', 'V'])).etiquettes, [{ cle: 'serie', texte: '4 victoires d’affilée' }]);
  assert.deepEqual(E.build(avec(['V', 'D', 'D', 'D'])).etiquettes, [{ cle: 'serie', texte: '3 défaites d’affilée' }]);
  assert.equal(E.build(avec(['D', 'V', 'V'])), null, 'deux victoires : pas une série');
  assert.equal(E.build(avec(['V', 'V', 'V', 'N'])), null, 'un nul coupe la série');
});

test('maintien : le club et son adversaire près de la zone de relégation', () => {
  assert.deepEqual(cles(modele({ rangs: { 7: 12, 1: 13 } })), ['maintien']);
  assert.equal(E.build(modele({ rangs: { 7: 12, 1: 5 } })), null, 'adversaire à l’abri : pas un match de maintien');
});

test('début de saison : pas de maintien ni de qualification avant la 4e journée', () => {
  const m = modele({ rangs: { 7: 12, 1: 13 } });
  m.leagues[0].rows.forEach(r => { r.played = 3; });
  assert.equal(E.build(m), null);
  m.leagues[0].rows.forEach(r => { r.played = 4; });
  assert.deepEqual(cles(m), ['maintien']);
});

test('qualification : le club et son adversaire autour de la dernière place qualificative', () => {
  assert.deepEqual(cles(modele({ rangs: { 7: 7, 1: 5 } })), ['qualification']);
  assert.equal(E.build(modele({ rangs: { 7: 7, 1: 11 } })), null);
});

test('phase à élimination : le mot du Calendrier', () => {
  const sf = match(0, '2027-06-12', moi, a, { phase: 'semi' });
  const m = modele({ calendar: [sf], next: { pair: [7, 1], home: moi, away: a, phase: 'semi', competitionId: 'elite', leagueId: 'elite' } });
  assert.deepEqual(E.build(m).etiquettes, [{ cle: 'phase', texte: 'Demi-finale' }]);
});

test('jeune à lancer : seulement une fois la saison lancée, jamais un blessé', () => {
  const jeunes = [{ age: 19, appearances: 0, note: 70 }];
  const bien = modele({ extra: { squad: jeunes }, calendar: [joue(0, '2026-09-05', moi, b, [20, 20]), joue(1, '2026-09-12', moi, c, [20, 20]), joue(2, '2026-09-19', moi, d, [20, 20]), match(9, '2027-01-17', moi, a)] });
  assert.deepEqual(cles(bien), ['jeune']);
  assert.equal(E.build({ ...bien, squad: [{ age: 19, appearances: 0, injury: 2, note: 70 }] }), null);
  assert.equal(E.build({ ...modele(), squad: jeunes }), null, 'début de saison : tout le monde est à 0');
});

test('jeune trop faible pour le groupe : pas annoncé', () => {
  const faible = Array.from({ length: 30 }, (_, i) => ({ age: 27, appearances: 5, note: 80 - i })).concat([{ age: 18, appearances: 0, note: 40 }]);
  const m = modele({ extra: { squad: faible }, calendar: [joue(0, '2026-09-05', moi, b, [20, 20]), joue(1, '2026-09-12', moi, c, [20, 20]), joue(2, '2026-09-19', moi, d, [20, 20]), match(9, '2027-01-17', moi, a)] });
  assert.equal(E.build(m), null);
});

test('au plus deux étiquettes, par ordre d’importance', () => {
  const m = modele({ rangs: { 7: 12, 1: 13 }, calendar: [joue(0, '2026-09-05', a, moi, [30, 10]), match(9, '2027-01-17', moi, a)] });
  m.next.derby = { tension: 80 };
  assert.deepEqual(cles(m), ['derby', 'revanche']);
});

test('amical avant le match officiel : pas de bandeau', () => {
  const m = modele();
  m.next.derby = { tension: 70 };
  m.amicaux = [{ played: false, date: '2027-01-16' }];
  assert.equal(E.build(m), null);
});

test('lecture seule : le modèle est inchangé, deux appels redonnent le même résultat (rejeu identique)', () => {
  const m = modele({ rangs: { 7: 12, 1: 13 } });
  m.next.derby = { tension: 70 };
  const avant = JSON.stringify(m);
  const r1 = E.build(m), r2 = E.build(JSON.parse(avant));
  assert.equal(JSON.stringify(m), avant);
  assert.deepEqual(r1, r2);
});

test('niveau : 1 pour une étiquette légère, 2 pour un derby, 3 quand plusieurs enjeux se cumulent ou en phase finale', () => {
  const rev = [joue(0, '2026-09-05', a, moi, [30, 10]), match(9, '2027-01-17', moi, a)];
  assert.equal(E.build(modele({ calendar: rev })).niveau, 1);
  const d = modele(); d.next.derby = { tension: 70 };
  assert.equal(E.build(d).niveau, 2);
  const dr = modele({ calendar: rev }); dr.next.derby = { tension: 70 };
  assert.equal(E.build(dr).niveau, 3);
  const sf = match(0, '2027-06-12', moi, a, { phase: 'semi' });
  assert.equal(E.build(modele({ calendar: [sf], next: { pair: [7, 1], home: moi, away: a, phase: 'semi', competitionId: 'elite', leagueId: 'elite' } })).niveau, 3);
});

test('duel : rangs, points et écart des deux clubs en ligue ; absent hors championnat', () => {
  const m = modele({ rangs: { 7: 12, 1: 13 } });
  assert.deepEqual(E.build(m).duel, { moi: { rang: 12, points: 24 }, lui: { rang: 13, points: 21 }, ecart: 3 });
  const sf = match(0, '2027-06-12', moi, a, { phase: 'semi' });
  assert.equal(E.build(modele({ calendar: [sf], next: { pair: [7, 1], home: moi, away: a, phase: 'semi', competitionId: 'elite', leagueId: 'elite' } })).duel, null);
});
