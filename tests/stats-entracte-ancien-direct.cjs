'use strict';
// Ancien direct (sans bancVersion) : un rouge de 20 minutes comptait comme un jaune. L'entracte et la feuille
// finale doivent compter pareil.
const assert = require('node:assert/strict');
const { context } = require('./monde-harness.cjs');

const jeu = context(4242, { club: 102 }).toMatch();
try {
  const r = JSON.parse(jeu.run(`JSON.stringify((() => {
    globalThis.nativeBancVersion = 0;
    try { beginMatch(); } finally { delete globalThis.nativeBancVersion; }
    const l = S.live, side = l.userSide, sh = l.sheets[side], id = sh.on[10];
    l.minute = 5;
    if (!giveMatchCard(l, side, id, 'red20')) throw Error('rouge refusé');
    const entracte = CDMatchStats.feuilleMontree(l.events, l.events.length, 'entracte-ancien', nativeMatchDirect).joueurs[id];
    const fin = CDMatchStats.feuilleStatistiques(l.events, { ancienBanc: !bancRules(l) }).joueurs[id];
    return { banc: l.bancVersion ?? 0, entracte: [entracte.cartonsJaunes, entracte.cartonsRouges], fin: [fin.cartonsJaunes, fin.cartonsRouges] };
  })())`));
  assert.equal(r.banc, 0);
  assert.deepEqual(r.fin, [1, 0], 'feuille finale de l’ancien cadre');
  assert.deepEqual(r.entracte, r.fin, 'entracte identique à la feuille finale');
  console.log('Ancien direct : entracte et feuille finale comptent le rouge de 20 minutes comme un jaune.');
} finally { jeu.close(); }
