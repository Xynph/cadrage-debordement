'use strict';
// Fiche d'arbitre du courrier de désignation (native/engine/arbitre-fiche.cjs) : même arbitre que le direct, bilan et
// cartons relus dans les rencontres archivées, moyenne du vivier, rien d'écrit dans la partie.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const { test } = require('node:test');
const { factory } = require('../native/engine/arbitre-fiche.cjs');

function monde() {
  const contexte = vm.createContext({ module: { exports: {} } });
  vm.runInContext(fs.readFileSync(path.join(__dirname, '../dist/match-pilotage.js'), 'utf8'), contexte);
  vm.runInContext('var S=null;const fiche=(' + factory.toString() + ')();', contexte);
  return contexte;
}
const ref = (ctx, id) => vm.runInContext(`arbitreDuMatch(${JSON.stringify(id)},'champ').id`, ctx);

test('Fiche : arbitre du direct, bilan avec nous et cartons, sans rien écrire', () => {
  const ctx = monde();
  const designe = ref(ctx, 'a-venir');
  // Des rencontres passées : certaines avec le même arbitre, d'autres non.
  const ids = Array.from({ length: 60 }, (_, i) => 'passe-' + i);
  const memes = ids.filter(id => ref(ctx, id) === designe).slice(0, 6);
  const autres = ids.filter(id => ref(ctx, id) !== designe).slice(0, 3);
  assert.equal(memes.length, 6);
  const rencontre = (id, i, pour, contre) => ({ fixtureId: id, competitionId: 'champ', season: 1, competitionRound: i + 1, date: `2026-09-${String(i + 1).padStart(2, '0')}`,
    pair: [102, 7], score: [pour, contre], stats: [{ yellows: 1, reds: i === 0 ? 1 : 0 }, { yellows: 3 }] });
  const history = [...memes.map((id, i) => rencontre(id, i, i % 2 ? 10 : 20, 15)), ...autres.map((id, i) => rencontre(id, i + 10, 30, 0))];
  const S = { club: 102, season: 1, history, worldMode: { fixtures: [{ id: 'a-venir', competitionId: 'champ', round: 12, date: '2026-10-03', homeId: 102, awayId: 9 }] },
    clubMail: { mails: [{ id: 'mail-1', type: 'arbitre', date: '2026-10-02' }, { id: 'mail-2', type: 'meteo', date: '2026-10-02' }] } };
  const avant = JSON.stringify(S);
  ctx.donnees = S;
  const sortie = JSON.parse(vm.runInContext('S=donnees;JSON.stringify(fiche.project())', ctx));
  assert.deepEqual(Object.keys(sortie), ['mail-1']);
  const f = sortie['mail-1'];
  assert.equal(f.arbitre.id, designe);
  assert.deepEqual(f.match, { fixtureId: 'a-venir', date: '2026-10-03', journee: 13, domicile: true, adversaire: 9 });
  assert.deepEqual(f.bilan, { matchs: 6, gagnes: 3, nuls: 0, perdus: 3, jaunes: 6, rouges: 1 });
  assert.equal(f.derniers.length, 4);
  assert.equal(f.derniers[0].fixtureId, memes[5], 'le plus récent d’abord');
  assert.equal(f.derniers[0].journee, 7, 'journée comptée depuis 1');
  for (const axe of ['rucks', 'melee', 'horsJeu', 'cartons']) assert.ok(f.moyennes[axe] >= 1 && f.moyennes[axe] <= 5);
  assert.equal(JSON.stringify(S), avant, 'lecture seule');
});

test('Fiche : le bilan ne compte que la saison en cours', () => {
  const ctx = monde();
  const designe = ref(ctx, 'a-venir');
  const ancien = Array.from({ length: 60 }, (_, i) => 'passe-' + i).find(id => ref(ctx, id) === designe);
  ctx.donnees = { club: 102, season: 2, history: [{ fixtureId: ancien, competitionId: 'champ', season: 1, competitionRound: 0, date: '2026-09-01', pair: [102, 7], score: [10, 3] }],
    worldMode: { fixtures: [{ id: 'a-venir', competitionId: 'champ', round: 0, phase: 'semi', date: '2027-09-04', homeId: 102, awayId: 9 }] },
    clubMail: { mails: [{ id: 'mail-1', type: 'arbitre', date: '2027-09-03' }] } };
  const f = JSON.parse(vm.runInContext('S=donnees;JSON.stringify(fiche.project())', ctx))['mail-1'];
  assert.equal(f.bilan.matchs, 0);
  assert.equal(f.match.journee, null, 'pas de journée en phase finale');
});

test('Visages : chaque arbitre a le sien, du bon genre', () => {
  const arbitres = JSON.parse(vm.runInContext('JSON.stringify(ARBITRES.map(a => [a.id, a.f ? "f" : "h"]))', monde()));
  const ecran = fs.readFileSync(path.join(__dirname, '../native/godot/ui/immersive08/reception_arbitre.gd'), 'utf8');
  const table = Object.fromEntries([...ecran.match(/const VISAGES := \{[^}]+\}/)[0].matchAll(/"([a-z-]+)": "([hf]\d\d)"/g)].map(m => [m[1], m[2]]));
  for (const [id, genre] of arbitres) assert.equal(table[id]?.[0], genre, id);
  assert.equal(new Set(Object.values(table)).size, arbitres.length);
});

test('Fiche : absente sans rencontre le lendemain', () => {
  const ctx = monde();
  ctx.donnees = { club: 102, history: [], worldMode: { fixtures: [] }, clubMail: { mails: [{ id: 'mail-1', type: 'arbitre', date: '2026-10-02' }] } };
  assert.equal(vm.runInContext('S=donnees;JSON.stringify(fiche.project())', ctx), '{}');
});
