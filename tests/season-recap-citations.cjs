'use strict';
// Récap de la saison passée (native/engine/season-recap.cjs) : contrôles purs des citations et de la meilleure place,
// sans carrière. Partie de l'ancienne suite tests/season-recap.cjs (découpée le 04/12/2026, contrôles identiques) ;
// les saisons Monde jouées sont dans tests/season-recap-reussie.cjs et tests/season-recap-ratee.cjs.
const assert = require('node:assert/strict');
const { test } = require('node:test');

// Citation du conseil d'un champion sans objectif tenu : « objectif de rang manqué » seulement si le rang est l'objectif manqué.
function citationConseilChampion() {
  const R = require('../native/engine/season-recap.cjs')();
  const faits = rankMissed => ({ verdict: { code: 'champion', regularRank: 3 }, injuries: 5, leagueSize: 14, xvMine: 2, seasonPlayer: null, launched: [], targetMet: false, result: -1,
    mood: 60, moraleStart: 50, moraleEnd: 55, fill: 0.9, met: 0, total: 2, rankMissed, trustStart: 50, trustEnd: 50 });
  const notes = { res: 1, jou: 3, rel: 4, fin: 7, sup: 3, con: 9, gen: 3 };
  const rang = R.quotes(faits(true), notes, '2026:1').con, autre = R.quotes(faits(false), notes, '2026:1').con;
  assert.equal(rang, 'Le titre, mais l’objectif de rang manqué.');
  assert.equal(autre, 'Le titre, mais des objectifs manqués.');
  assert.equal(/rang/.test(autre), false, 'pas de « rang » si ce n’est pas l’objectif manqué');
  for (const q of [rang, autre]) assert.ok(q.split(/\s+/).length <= 8, q);
}
test('Citation du conseil : le rang n’est cité que s’il est l’objectif manqué', citationConseilChampion);

// Matrice verdict × confiance × objectifs × finances × vestiaire : une citation ne contredit jamais le verdict, la confiance
// ni un chiffre affiché (aucune louange après une baisse de confiance de 10 points ou plus, ou un verdict décevant).
const LOUANGE = /salue|maîtris|satisfait|réussie|bon sens|historique|vibré|conquis|\buni\b|sains|en hausse|solide|avance|tenues de bout|à prolonger/i;
function citationsCoherentes() {
  const R = require('../native/engine/season-recap.cjs')();
  const verdicts = ['champion', 'finalist', 'semi', 'quarter', 'playoff', 'qualified', 'promoted', 'maintained', 'relegated', 'eliminated'];
  let cas = 0;
  for (const code of verdicts) for (const rang of [1, 5, 9, 14]) for (const d of [-25, -10, -9, 0, 15]) for (const [met, total] of [[0, 2], [1, 2], [2, 2], [0, 0]])
    for (const result of [-50000, 0, 80000]) for (const [ms, me] of [[60, 70], [75, 35]]) for (const gen of [1, 4, 7]) {
      const faits = { verdict: { code, regularRank: rang }, injuries: 10, leagueSize: 16, xvMine: 2, seasonPlayer: null, launched: [], targetMet: result >= 0,
        result, mood: 72, moraleStart: ms, moraleEnd: me, fill: 0.9, met, total, rankMissed: met < total, trustStart: 59, trustEnd: 59 + d };
      const notes = { res: 4, jou: 3, rel: 4, fin: 2, sup: 1, con: 2, gen };
      const q = R.quotes(faits, notes, code + ':' + rang + ':' + d + ':' + met + ':' + result + ':' + ms + ':' + gen);
      const decevant = ['relegated', 'eliminated'].includes(code) || (code === 'maintained' && rang > (2 * 16) / 3);
      const cle = JSON.stringify({ code, rang, d, met, total, result, ms, me, gen });
      for (const k of ['con', 'gen']) if (d <= -10 || decevant) assert.equal(LOUANGE.test(q[k]), false, 'pas de louange (' + k + ') : « ' + q[k] + ' » ' + cle);
      // Confiance en hausse : ni impatience ni attente déçue ; confiance qui ne monte pas : jamais « progresse ».
      if (d > 0 && met < total) assert.equal(/impatiente|attend davantage|aucun objectif/i.test(q.con), false, 'confiance en hausse : « ' + q.con + ' » ' + cle);
      if (d <= 0) assert.equal(/progresse/i.test(q.con + ' ' + q.gen), false, 'confiance qui ne monte pas : « ' + q.con + ' » ' + cle);
      if (result <= 0) assert.equal(/en hausse|sains/i.test(q.fin), false, 'finances : « ' + q.fin + ' » ' + cle);
      if (me < ms - 10) assert.equal(/\buni\b|vibré|conquis/i.test(q.sup), false, 'vestiaire en baisse : « ' + q.sup + ' » ' + cle);
      if (code !== 'champion') for (const t of Object.values(q)) assert.equal(/titre|champion|sacr[ée]s?\b/i.test(t), false, t);
      for (const t of Object.values(q)) assert.ok(t.trim().split(/\s+/).length <= 8, 'au plus 8 mots : ' + t);
      cas++;
    }
  assert.ok(cas > 1000, cas + ' cas');
}
test('Citations cohérentes avec le verdict, la confiance, les finances et le vestiaire (matrice)', citationsCoherentes);

// Relève : un nombre élevé de blessures (≥ 28) n'est jamais ignoré par la citation, même avec de bons jeunes.
function citationReleveBlessures() {
  const R = require('../native/engine/season-recap.cjs')();
  const jeunes = n => Array.from({ length: n }, (_, i) => ({ id: 'j' + i, ratingStart: 60, rating: 64 }));
  const notes = { res: 4, jou: 3, rel: 3, fin: 2, sup: 1, con: 2, gen: 3 };
  for (const inj of [28, 36, 45]) for (const n of [2, 3, 5]) for (const rel of [1, 3, 5]) {
    const faits = { verdict: { code: 'qualified', regularRank: 3 }, injuries: inj, leagueSize: 14, xvMine: 2, seasonPlayer: null, launched: jeunes(n), targetMet: true,
      result: 10, mood: 60, moraleStart: 50, moraleEnd: 55, fill: 0.9, met: 1, total: 1, rankMissed: false, trustStart: 50, trustEnd: 50 };
    const q = R.quotes(faits, { ...notes, rel }, '2026:7').rel;
    assert.equal(/pris sa place|avenir est là/i.test(q), false, 'blessures ' + inj + ' : « ' + q + ' »');
    assert.ok(/infirmerie|blessure/i.test(q), 'les blessures sont dites : « ' + q + ' »');
  }
  const faits = { verdict: { code: 'qualified', regularRank: 3 }, injuries: 10, leagueSize: 14, xvMine: 2, seasonPlayer: null, launched: jeunes(3), targetMet: true,
    result: 10, mood: 60, moraleStart: 50, moraleEnd: 55, fill: 0.9, met: 1, total: 1, rankMissed: false, trustStart: 50, trustEnd: 50 };
  assert.equal(/infirmerie|blessure/i.test(R.quotes(faits, { ...notes, rel: 1 }, '2026:7').rel), false, 'peu de blessures : rien sur l’infirmerie');
}
test('Citation de la relève : jamais « la relève a pris sa place » avec beaucoup de blessures', citationReleveBlessures);

// Meilleure place : la plus longue période passée à cette place (pas la première).
function meilleurePeriode() {
  const R = require('../native/engine/season-recap.cjs')();
  const t = rangs => rangs.map((rank, i) => ({ round: i + 1, rank }));
  assert.deepEqual(R.bestRun(t([4, 1, 1, 3, 2, 3, 1, 1, 1, 1, 2])), { rank: 1, from: 7, to: 10 });
  assert.deepEqual(R.bestRun(t([5, 2, 3, 2, 2])), { rank: 2, from: 4, to: 5 });
  assert.deepEqual(R.bestRun(t([3, 3, 1])), { rank: 1, from: 3, to: 3 });
  assert.equal(R.bestRun([]), null);
}
test('Meilleure place : la plus longue période à cette place', meilleurePeriode);
