'use strict';
// Audit des flux financiers sur une saison Monde entière (world-champ, budget de saison réaliste), la commande
// « Saison suivante » et le début de la saison 2 (graine 4242, club 102). Chaque semaine : facturation rejouée
// avec le barème de production, indemnités des accords entre clubs. Intersaison : clôture des comptes rejouée
// (prime de classement, amende, apport du propriétaire), prêt de l'actionnaire, installations achetées,
// dividendes, renouvellements et recrutements, indemnités de formation, fonds JIFF ; la dette est tracée
// comme la caisse. Saison 2 : investissements des excédents découpés par chantier.
const {test} = require('node:test'), assert = require('node:assert/strict');
const {run} = require('../ci/world-finance-flow-audit.cjs');

const r = run({seed: 4242, club: 102, interseason: true, weeks: 3});

test('Every managed club reconciles to the euro over a whole season and the start of the next', () => {
  assert.equal(r.passed, true);
  assert.deepEqual([...new Set(r.weeks.map(w => w.season))], [1, 2]);
  assert.equal(r.weeks.filter(w => w.season === 2).length, 3);
  assert.ok(r.weeks.filter(w => w.season === 1).length >= 40, 'the whole first season is audited');
  for (const w of r.weeks) {
    assert.equal(w.ai.reconciled, w.ai.clubs, 'season ' + w.season + ' week ' + w.week + ': ' + JSON.stringify(w.rows.filter(x => x.status === 'unknown').slice(0, 2)));
    assert.equal(w.ai.billingMatched, w.ai.clubs); assert.equal(w.ai.residual, 0); assert.equal(w.ai.transferNet, 0);
    assert.equal(w.rows.find(x => x.kind === 'human-ledger').status, 'reconciled-ledger');
  }
  assert.ok(r.weeks.some(w => w.accords.length), 'accords between managed clubs are audited');
  // Fins de contrat au 1er juillet : les prolongations des clubs gérés sont payées une fois, dans une semaine de la saison 1.
  const juillet = r.weeks.filter(w => w.ai.contracts !== 0);
  assert.deepEqual(juillet.map(w => [w.season, w.ai.contracts < 0]), [[1, true]], 'renewal fees are paid once, on July 1');
  for (const w of r.weeks) for (const row of w.rows.filter(x => x.kind === 'ai')) { assert.equal(row.debtConserved, true); assert.deepEqual(row.unknownDebts, []); }
  // Les prêts accordés à la bascule sont remboursés chaque semaine de la saison 2 : la dette suit au même euro.
  assert.ok(r.weeks.filter(w => w.season === 2).every(w => w.ai.loanClubs > 0 && w.ai.loanRepayments < 0), 'owner loans are repaid weekly');
  assert.ok(r.weeks.filter(w => w.season === 2).some(w => w.rows.some(x => x.kind === 'ai' && x.billing.components.some(e => e.title.includes(' · Investissements : ')))),
    'reinvested surpluses split by project are audited in season 2');
});

test('The season change reconciles every managed club: closing, loans, facilities, dividends, contracts, formation fees, JIFF', () => {
  const s = r.interseason, f = s.ai.flows;
  assert.equal(s.ai.reconciled, s.ai.clubs, JSON.stringify(s.rows.filter(x => x.status === 'unknown').slice(0, 2)));
  assert.equal(s.ai.unknown, 0); assert.equal(s.ai.residual, 0); assert.equal(s.ai.closingReplayed, s.ai.clubs);
  for (const row of s.rows.filter(x => x.kind === 'ai')) { assert.equal(row.conserved, true); assert.equal(row.debtConserved, true); }
  assert.equal(s.rows.find(x => x.kind === 'human-ledger').status, 'reconciled-ledger');
  // Chaque flux est réellement exercé par cette bascule (sinon le test ne prouverait rien sur lui).
  assert.ok(f.budgetCloturer > 0, 'league prizes and owner contributions');
  assert.ok(s.ai.loans > 0, 'owner contributions turned into loans');
  assert.ok(f.worldNewSeason < 0 && s.upgrades > 0, 'facility levels bought');
  assert.ok(f.budgetOuvrir < 0, 'dividends paid to shareholder groups');
  // Les prolongations ont été réglées au 1er juillet (test ci-dessus) : la bascule ne les recommence pas.
  assert.equal(f.aiRosterContracts, 0, 'renewals are not paid twice at the season change');
  assert.ok(f.aiRosterRecruitmentWeek < 0, 'recruitment fees');
  // Ventes des clubs relégués (28/12/2026) : l'argent passe d'un club géré à l'autre, rien n'est créé.
  assert.ok(s.rows.some(x => x.kind === 'ai' && x.flows.aiRosterRelegues.observed > 0), 'relegated clubs sell players');
  assert.equal(f.aiRosterRelegues, 0, 'relegation sales move cash between clubs, never create it');
  // Achats des clubs promus à d'autres clubs (29/12/2026) : même règle.
  assert.ok(s.rows.some(x => x.kind === 'ai' && x.flows.aiRosterMutationsPromus.observed > 0), 'promoted clubs buy players');
  assert.equal(f.aiRosterMutationsPromus, 0, 'promotion purchases move cash between clubs, never create it');
  // Entre clubs, au même euro : ce que les clubs gérés versent au club joué (ou en reçoivent) est son solde d'indemnités.
  assert.ok(s.formationFees > 0 && f.settle + s.humanFormationFees === 0, 'formation fees move cash between clubs');
  assert.ok(s.jiff > 0 && f.closeSeason !== 0, 'JIFF fund and EQP fines');
});
