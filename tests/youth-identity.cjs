'use strict';
// Origine, nom et éligibilité des jeunes générés (décisions de Léo du 12/11/2026).
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { context } = require('./monde-harness.cjs');
const playerFacts = require('../native/engine/player-facts.cjs');

const anchors = ['FRA', 'ENG', 'SCO', 'WAL', 'IRE', 'ITA', 'RSA', 'NZL', 'AUS', 'FIJ', 'GEO', 'JPN'];

test('Même origine côté jeu et côté éligibilité, mélange réaliste par pays', () => {
  const h = context(437493, { club: null });
  const clubs = Object.fromEntries(anchors.map((nation, i) => [i, nation]));
  const facts = playerFacts({}, {}, clubs);
  const codes = Object.fromEntries(Object.entries(facts.nations).map(([code, [name]]) => [name, code]));
  for (const [i, anchor] of anchors.entries()) {
    const ids = Array.from({ length: 400 }, (_, n) => `youth-${i}-3-${n}`);
    const game = JSON.parse(h.run(`JSON.stringify(${JSON.stringify(ids)}.map(id => youthHeritage(id, ${JSON.stringify(anchor)})))`));
    const native = ids.map(id => codes[facts.project(id).nationality]);
    assert.deepEqual(game, native, anchor);
    const local = game.filter(n => n === anchor).length / game.length;
    assert.ok(local >= .66, `${anchor} : ${local}`);
  }
});

test('Un jeune d’origine étrangère formé au club est sélectionnable pour les deux pays, pas pour un troisième', () => {
  const facts = playerFacts({}, {}, { 7: 'NZL' });
  const id = Array.from({ length: 500 }, (_, n) => `youth-7-2-${n}`).find(x => facts.project(x).nationality === 'Samoa');
  assert.ok(id);
  assert.equal(facts.eligible(id, 'SAM'), true);
  assert.equal(facts.eligible(id, 'NZL'), true);
  assert.equal(facts.eligible(id, 'AUS'), false);
});

// Deux carrières (07/12/2026) : créée sans le repère nomsNationaliteVersion (CD_NOMS_NATIONALITE=0, listes YOUTH_NAMES de
// dist/development.js) avec les assertions d'origine inchangées, et créée avec le repère (listes de
// native/engine/noms-nationalite.cjs) : prénom ET nom de la liste japonaise pour chaque jeune d'origine japonaise.
function japonEtGalles(sansRepere) {
  const avant = process.env.CD_NOMS_NATIONALITE;
  if (sansRepere) process.env.CD_NOMS_NATIONALITE = '0'; else delete process.env.CD_NOMS_NATIONALITE;
  let h;
  try { h = context(437493); } finally { if (avant === undefined) delete process.env.CD_NOMS_NATIONALITE; else process.env.CD_NOMS_NATIONALITE = avant; }
  assert.equal(h.run('S.nomsNationaliteVersion ?? null'), sansRepere ? null : 1);
  const r = JSON.parse(h.run(`(() => {
    // Carrière Monde réelle : worldActive() est vrai sans substitution.
    if (!worldActive()) throw Error('carrière Monde attendue');
    {
      // Sans repère : club 60 présenté comme japonais (test d'origine). Avec repère, l'origine suit le club de l'identifiant
      // (player-facts.cjs) : un vrai club japonais de la base.
      const jp = ${sansRepere} ? 60 : S.clubs.map(c => c.id).find(id => nativeNomsNationalite.nationDuClub(id) === 'JPN');
      const japan = Array.from({ length: 60 }, (_, n) => academyPlayer(jp, n % 15, 2, n, false, { id: jp, country: 'JP' }))
        .map(p => [youthHeritage(p.id, 'JPN'), p.name]);
      const wales = academyPlayer(47, 1, 2, 4, false, { id: 47, country: 'GB' });
      return JSON.stringify({ japan, walesNation: youthHeritage(wales.id, 'WAL'), wales: wales.name });
    }
  })()`));
  const listes = sansRepere ? null : JSON.parse(h.run(`JSON.stringify(nativeNomsNationalite.groupes('JPN').map(g => [g[1], g[2]]))`));
  return { r, listes };
}

test('Noms : style du pays d’origine en carrière mondiale (carrière créée sans repère, comme avant le 07/12/2026)', () => {
  const { r } = japonEtGalles(true);
  const japanese = r.japan.filter(([nation]) => nation === 'JPN').map(([, name]) => name);
  assert.ok(japanese.length >= 45);
  assert.ok(japanese.every(name => /^(Daiki|Haruki|Haruto|Hiroto|Kaito|Kenta|Kota|Riku|Ryota|Shota|Sota|Takumi|Yuma|Yuto) /.test(name)), JSON.stringify(japanese.slice(0, 5)));
  assert.equal(new Set(r.japan.map(([, name]) => name)).size > 40, true, 'Peu de doublons');
  assert.ok(r.wales.length > 3);
});

test('Noms : style du pays d’origine en carrière mondiale (carrière créée avec repère, listes par nationalité)', () => {
  const { r, listes } = japonEtGalles(false);
  const japanese = r.japan.filter(([nation]) => nation === 'JPN').map(([, name]) => name);
  assert.ok(japanese.length >= 45);
  const japonais = name => listes.some(([prenoms, noms]) => { const i = name.indexOf(' '); return prenoms.includes(name.slice(0, i)) && noms.includes(name.slice(i + 1)); });
  assert.ok(japanese.every(japonais), JSON.stringify(japanese.filter(n => !japonais(n)).slice(0, 5)));
  assert.equal(new Set(r.japan.map(([, name]) => name)).size > 40, true, 'Peu de doublons');
  assert.ok(r.wales.length > 3);
});
