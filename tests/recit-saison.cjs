'use strict';

// Récit de fin de saison : phrases tirées des faits du récap, rien d'inventé, lecture seule, déterministe.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const recit = require('../native/engine/recit-saison.cjs')();

const rond = (round, rank, result, opp, home = true) => ({ round, rank, result, home, opponent: { id: round, name: opp }, score: result === 'V' ? [30, 10] : [10, 30] });
function recap(sur = {}) {
  return {
    season: 2, label: '2027-2028', club: { id: 3, name: 'Alder Fen XV' },
    verdict: { code: 'semi', word: 'DEMI-FINALISTE', regularRank: 3 },
    record: { won: 14, drawn: 1, lost: 7 }, standings: new Array(14).fill(0),
    rounds: [rond(1, 4, 'V', 'Penmar Tides'), rond(2, 3, 'V', 'Kingsey Forge'), rond(3, 2, 'V', 'Dunmore RC'), rond(4, 9, 'D', 'Ashgrove'), rond(5, 4, 'V', 'Tarn Vale')],
    winStreak: { n: 3, from: 1, to: 3 },
    highlight: { phase: 'league', label: 'Journée 5', opponent: { name: 'Tarn Vale' }, score: [48, 3], won: true, reason: 'Plus large victoire' },
    rankBest: { rank: 2, from: 3, to: 3 },
    injuries: { count: 9, longest: { id: 'p1', name: 'Marc Lorand', weeks: 12 } },
    soiree: { revelation: { id: 'p2', name: 'Tom Esser', age: 19, matchs: 17 }, departs: [{ id: 'p3', name: 'Paul Verne', matchs: 20, raison: 'retraite' }] },
    ...sur,
  };
}

test('le récit couvre début, tournant, sommet, épreuve, révélation et verdict, à partir des faits', () => {
  const r = recit.build(recap());
  assert.deepEqual(r.parties.map(p => p.cle), ['debut', 'tournant', 'sommet', 'epreuve', 'revelation', 'verdict']);
  const texte = r.parties.map(p => p.texte).join(' ');
  for (const fait of ['Penmar Tides', 'Marc Lorand', 'Tom Esser', '48-3', 'DEMI'.toLowerCase()]) assert.ok(texte.includes(fait) || texte.toLowerCase().includes(fait), fait);
  assert.match(r.parties[0].texte, /trois|3/);
  assert.match(r.parties[1].texte, /[Jj]ournée 4/);
});

test('rien d\'inventé : un fait absent ne produit pas de phrase', () => {
  const r = recit.build(recap({ rounds: [], winStreak: null, highlight: null, rankBest: null, injuries: { count: 0, longest: null }, soiree: { revelation: null, departs: [] } }));
  assert.equal(r, null, 'verdict seul : pas de récit');
  const seul = recit.build(recap({ injuries: { count: 1, longest: { name: 'X Y', weeks: 2 } }, soiree: { revelation: null, departs: [] } }));
  assert.ok(!seul.parties.some(p => p.cle === 'epreuve'), 'blessure courte et aucun départ : pas d\'épreuve');
  assert.ok(!seul.parties.some(p => p.cle === 'revelation'));
});

test('déterministe, et les variantes changent selon la saison', () => {
  assert.deepEqual(recit.build(recap()), recit.build(recap()));
  const textes = new Set();
  for (let s = 1; s <= 12; s++) textes.add(recit.build(recap({ season: s })).parties.map(p => p.texte).join('|'));
  assert.ok(textes.size > 1, 'gabarits variés');
});

test('titre champion et défaite en finale : le ton suit le fait', () => {
  const c = recit.build(recap({ verdict: { code: 'champion', word: 'CHAMPION', regularRank: 1 }, highlight: { label: 'Finale', opponent: { name: 'Dunmore RC' }, score: [27, 20], won: true, reason: 'Finale' } }));
  assert.match(c.parties.find(p => p.cle === 'sommet').texte, /gagnée|remportée/);
  assert.match(c.parties.at(-1).texte, /titre|Champions/);
  const f = recit.build(recap({ verdict: { code: 'finalist', word: 'FINALISTE', regularRank: 2 }, highlight: { label: 'Finale', opponent: { name: 'Dunmore RC' }, score: [20, 27], won: false, reason: 'Finale' } }));
  assert.match(f.parties.find(p => p.cle === 'sommet').texte, /défaite|Battus/);
});

test('aucune phrase ne promet, ne presse ni n\'invite à jouer plus', () => {
  for (let s = 1; s <= 30; s++) for (const code of ['champion', 'relegated', 'eliminated', 'maintained']) {
    const t = JSON.stringify(recit.build(recap({ season: s, verdict: { code, word: code.toUpperCase(), regularRank: 5 } })));
    assert.doesNotMatch(t, /quotidien|série à ne pas|reviens|ne manque|dépêche|boutique|récompense/i);
  }
});

test('dans le jeu : le récit est ajouté au récap sans rien écrire dans la carrière', t => {
  const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
  const jeu = ouvrir({ hebdomadaire: true, testVm: true, simulation: true });
  t.after(() => jeu.fermer());
  creer(jeu, 13);
  const run = src => jeu.bridge.vm.run(src);
  run(`S = { ...S, season: 3, phase: 'ended', worldMode: JSON.parse(JSON.stringify(S.worldMode)) };`);
  const avant = run('JSON.stringify(S)');
  const r = jeu.call('snapshot').seasonRecap;
  assert.equal(run('JSON.stringify(S)'), avant, 'lecture seule : S identique, donc une ancienne carrière se rejoue à l\'identique');
  assert.ok(r && 'verdict' in r);
  if (r.recit) {
    assert.ok(r.recit.parties.length >= 2);
    for (const p of r.recit.parties) assert.ok(p.texte && !/undefined|NaN|\[object/.test(p.texte), p.texte);
  }
});

test('chaque phrase porte les références de son fait (joueur, adversaire, score) pour les écrans', () => {
  const r = recit.build(recap());
  const par = Object.fromEntries(r.parties.map(p => [p.cle, p.ref]));
  assert.equal(par.debut.matchs.length, 3);
  assert.equal(par.debut.matchs[0].adversaire.name, 'Penmar Tides');
  assert.equal(par.tournant.rangAvant, 2);
  assert.equal(par.tournant.rangApres, 9);
  assert.deepEqual(par.sommet.score, [48, 3]);
  assert.equal(par.epreuve.joueur.id, 'p1');
  assert.equal(par.epreuve.semaines, 12);
  assert.equal(par.revelation.joueur.id, 'p2');
  assert.equal(par.verdict.rang, 3);
  assert.equal(par.verdict.sur, 14);
  assert.equal(par.verdict.victoires, 14);
  for (const p of r.parties) assert.ok(p.ref, p.cle);
});
