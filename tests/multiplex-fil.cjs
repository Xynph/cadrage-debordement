'use strict';
// Fil du multiplex (native/engine/multiplex-fil.cjs, non branché) : règle LNR de la dernière journée, essais, points,
// bonus et changements de zone lus dans les déroulés. Dernier essai : déroulés réels d'une carrière world-champ.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { fil, derniereJourneeSimultanee } = require('../native/engine/multiplex-fil.cjs');
const C = require('../native/engine/world-competitions.cjs').factory();
const ZONES = require('../native/engine/world-standings-zones.json').competitions.elite.zones;

const bonus = (score, tries) => C.matchBonus('elite', score, tries);
const resume = evenements => evenements.map(e => [e.minute, e.type, e.clubId, e.bonus ?? e.points ?? e.rang, e.acquis ?? e.vers]
  .filter(x => x != null).join(' '));

test('dernière journée simultanée : TOP 14 et PRO D2 seulement, le reste non confirmé', () => {
  assert.equal(derniereJourneeSimultanee({competitionId: 'elite', round: 25, rounds: 26}), true);
  assert.equal(derniereJourneeSimultanee({competitionId: 'elite', round: 24, rounds: 26}), false);
  assert.equal(derniereJourneeSimultanee({competitionId: 'accession', round: 29, rounds: 30}), true);
  assert.equal(derniereJourneeSimultanee({competitionId: 'elite', phase: 'final', round: 25, rounds: 26}), false);
  assert.equal(derniereJourneeSimultanee({competitionId: 'prem', round: 17, rounds: 18}), null);
});

const match = {id: 'm', homeId: 1, awayId: 2, rows: [[0, 0, 0, 0, 0], [5, 5, 0, 1, 0], [6, 7, 0, 1, 0], [20, 10, 0, 1, 0],
  [30, 17, 0, 2, 0], [50, 24, 0, 3, 0], [70, 24, 7, 3, 1], [75, 24, 21, 3, 3]]};

test('marques et bonus pris puis perdus, jamais au-delà de la minute montrée', () => {
  assert.deepEqual(resume(fil({matchs: [match], minute: 50, bonus})), [
    '5 essai 1 5', '5 bonus 2 defensif true', '6 transformation 1 2', '6 bonus 2 defensif false', '20 trois-points 1 3', '30 essai 1 7', '50 essai 1 7', '50 bonus 1 offensif true']);
  const tout = fil({matchs: [match], bonus});
  assert.deepEqual(resume(tout).slice(8), [
    '70 essai 2 7', '70 bonus 1 offensif false', '75 essai 2 14', '75 bonus 2 defensif true']);
  assert.deepEqual(tout.at(-1).score, [24, 21]);
});

test('un club qui entre dans une zone ou en sort est annoncé ; minutes reconstituées : rien de daté', () => {
  // Classement réduit à la rencontre : le vainqueur provisoire est premier ; zone = la première place.
  const classement = ([e]) => (e.score[1] > e.score[0] ? [e.awayId, e.homeId] : [e.homeId, e.awayId]).map(clubId => ({clubId}));
  const zones = [{from: 1, to: 1, kind: 'bye'}];
  const m = {id: 'm', homeId: 1, awayId: 2, rows: [[0, 0, 0, 0, 0], [10, 0, 3, 0, 0], [40, 7, 3, 1, 0]]};
  assert.deepEqual(resume(fil({matchs: [m], classement, zones}).filter(e => e.type === 'zone')),
    ['10 zone 2 1 bye', '10 zone 1 2', '40 zone 1 1 bye', '40 zone 2 2']);
  assert.deepEqual(fil({matchs: [{...m, reconstitue: true}], bonus, classement, zones}), []);
});

test('rien avant sa minute ; même état que le multiplex quand les minutes reculent à la mi-temps', () => {
  const m = {id: 'm', homeId: 1, awayId: 2, rows: [[0, 0, 0, 0, 0], [5, 5, 0, 1, 0]]};
  assert.deepEqual(fil({matchs: [m], minute: 4}), []);
  assert.deepEqual(resume(fil({matchs: [m], minute: 5})), ['5 essai 1 5']);
  // Arrêts de jeu de la 1re période (43') puis reprise comptée à 41' : comme le multiplex, la lecture s'arrête à la
  // première ligne plus tardive que la minute montrée.
  const recul = {...m, rows: [[0, 0, 0, 0, 0], [43, 5, 0, 1, 0], [41, 10, 0, 2, 0]]};
  assert.deepEqual(fil({matchs: [recul], minute: 42}), []);
  assert.deepEqual(resume(fil({matchs: [recul]})), ['43 essai 1 10']);
});

test("un changement de rang à l'intérieur d'une zone n'est pas annoncé", () => {
  const m = {id: 'm', homeId: 1, awayId: 2, rows: [[0, 0, 0, 0, 0], [10, 0, 3, 0, 0], [20, 7, 3, 1, 0]]};
  const zones = [{from: 1, to: 2, kind: 'playoff'}];
  const ordre = ([e]) => (e.score[1] > e.score[0] ? [2, 1, 3] : [1, 2, 3]).map(clubId => ({clubId}));
  assert.deepEqual(fil({matchs: [m], classement: ordre, zones}).filter(e => e.type === 'zone'), []);
  const sortie = ([e]) => (e.score[1] > e.score[0] ? [2, 3, 1] : [1, 2, 3]).map(clubId => ({clubId}));
  assert.deepEqual(resume(fil({matchs: [m], classement: sortie, zones}).filter(e => e.type === 'zone')),
    ['10 zone 3 2 playoff', '10 zone 1 3', '20 zone 1 1 playoff', '20 zone 3 3']);
});

test("à l'écran : essai et transformation qui suit = un fait +7, dernier changement de zone par club seulement", () => {
  const { aLEcran } = require('../native/engine/multiplex-fil.cjs');
  const brut = [
    {minute: 5, matchId: 'm', type: 'essai', clubId: 1, points: 5, essais: 1, score: [5, 0]},
    {minute: 5, matchId: 'm', type: 'bonus', clubId: 2, bonus: 'defensif', acquis: true, score: [5, 0]},
    {minute: 6, matchId: 'm', type: 'transformation', clubId: 1, points: 2, essais: 0, score: [7, 0]},
    {minute: 10, matchId: 'm', type: 'zone', clubId: 1, rang: 2, de: null, vers: 'bye'},
    {minute: 20, matchId: 'm', type: 'trois-points', clubId: 2, points: 3, essais: 0, score: [7, 3]},
    {minute: 22, matchId: 'm', type: 'transformation', clubId: 2, points: 2, essais: 0, score: [7, 5]},
    {minute: 30, matchId: 'm', type: 'zone', clubId: 1, rang: 3, de: 'bye', vers: 'playoff'},
    {minute: 31, matchId: 'm', type: 'correction', clubId: 2, points: -2, essais: 0, score: [7, 3]}];
  assert.deepEqual(aLEcran(brut).map(e => [e.minute, e.type, e.points ?? e.vers ?? e.acquis, e.score?.join('-')].filter(x => x != null).join(' ')),
    ['5 essai 7 7-0', '5 bonus true 5-0', '20 trois-points 3 7-3', '22 transformation 2 7-5', '30 zone playoff']);
  assert.equal(brut[0].points, 5, 'le fil reçu reste intact');
});

test('carrière world-champ : le fil des déroulés réels retombe sur les scores, bonus et zones du jeu', () => {
  const { ouvrir, jusquAuMatch } = require('./helpers/carriere-monde.cjs');
  const { skipMatchTalk } = require('./helpers/scene-match-talks.cjs');
  const jeu = ouvrir({ testVm: true, rapide: true });
  try {
    let model = jusquAuMatch(jeu, jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 0 })));
    if (!model.selection.valid) model = jeu.call('auto_lineup');
    if (!model.selection.valid) model = jeu.call('promote_cover', { confirmed: true });
    skipMatchTalk(jeu.call('begin_match'), jeu.call);
    const vm = source => JSON.parse(jeu.bridge.vm.run(`JSON.stringify(${source})`));
    const journee = (minute, fini) => vm(`nativeSystems.domain('multiplex').journee(${minute},${fini},[0,0],[0,0])`);
    const lire = (minute, fini) => journee(minute, fini).matchs;
    const {matchs: finaux, classement: officiel} = journee(200, true);
    const notre = vm('CDWorldCareer.userFixture(S)');
    const deroules = finaux.map(m => ({id: m.id, homeId: m.home.id, awayId: m.away.id, rows: [[0, 0, 0, 0, 0]]}));
    for (let minute = 1; minute <= Math.max(...finaux.map(m => m.minute)); minute++) {
      for (const m of lire(minute, false)) {
        const rows = deroules.find(d => d.id === m.id).rows, last = rows.at(-1);
        const row = [minute, m.home.score, m.away.score, m.home.essais, m.away.essais];
        if (row.some((v, i) => i && v !== last[i])) rows.push(row);
      }
    }
    // Notre match reste à 0-0, comme demandé à journee() ; classement : celui du jeu (CDWorldCareer.rows).
    deroules.push({id: notre.id, homeId: notre.homeId, awayId: notre.awayId, rows: [[0, 0, 0, 0, 0]]});
    const classement = etats => vm(`(() => { const W = CDWorldCareer.multiplex(S), fx = CDWorldCareer.fixtures(S);
      return W.rows(${JSON.stringify(notre.competitionId)}, ${JSON.stringify(etats)}.map(e => W.entry(fx.find(f => f.id === e.id),
        {...W.live(), pair: [e.homeId, e.awayId], score: e.score, tries: e.tries}))); })()`);
    const tout = fil({matchs: deroules, bonus, classement, zones: ZONES});
    assert.ok(finaux.length >= 5);
    for (const m of finaux) for (const cote of [m.home, m.away]) {
      const marques = tout.filter(e => e.clubId === cote.id && e.points !== undefined);
      assert.equal(marques.reduce((n, e) => n + e.points, 0), cote.score, 'points');
      assert.equal(marques.reduce((n, e) => n + e.essais, 0), cote.essais, 'essais');
    }
    // Bonus et zones en fin de journée, rejoués depuis le fil, contre le classement montré par le jeu.
    const zoneDe = rang => ZONES.find(z => rang >= z.from && rang <= z.to)?.kind ?? null;
    const depart = classement(deroules.map(m => ({id: m.id, homeId: m.homeId, awayId: m.awayId, score: [0, 0], tries: [0, 0]})));
    assert.equal(officiel.length, depart.length);
    for (const r of officiel) {
      for (const [nom, cle] of [['offensif', 'bonusOff'], ['defensif', 'bonusDef']]) {
        const dernier = tout.filter(e => e.type === 'bonus' && e.bonus === nom && e.clubId === r.clubId).at(-1);
        assert.equal(dernier?.acquis ? 1 : 0, r[cle], `bonus ${nom} du club ${r.clubId}`);
      }
      const dernier = tout.filter(e => e.type === 'zone' && e.clubId === r.clubId).at(-1);
      const zone = dernier ? dernier.vers : zoneDe(depart.findIndex(x => x.clubId === r.clubId) + 1);
      assert.equal(zone, zoneDe(r.rang), `zone du club ${r.clubId}`);
    }
    assert.deepEqual(fil({matchs: deroules, minute: 40, bonus, classement, zones: ZONES}), tout.filter(e => e.minute <= 40));
    console.log(`# ${tout.length} faits : ${tout.filter(e => e.type === 'bonus').length} de bonus, ${tout.filter(e => e.type === 'zone').length} de place`);
  } finally { jeu.fermer?.(); }
});
