'use strict';
// Ancien direct (sans bancVersion) : mêlées non disputées sans carton (première ligne non qualifiée). Le journal du
// match doit garder le texte de main (origin/main:dist/frontrow.js), sans quoi le rejeu d'un ancien direct diverge.
const assert = require('node:assert/strict');
const { context } = require('./monde-harness.cjs');

const TEXTE_MAIN = 'carence en première ligne. Les mêlées deviennent non disputées ; la réduction supplémentaire d’effectif s’applique.';
const carence = (jeu, regime) => JSON.parse(jeu.run(`(() => {
  globalThis.nativeBancVersion = ${regime};
  try { beginMatch(); } finally { delete globalThis.nativeBancVersion; }
  pauseMatch();
  const l = S.live, side = l.userSide, sh = l.sheets[side], abbr = S.clubs[l.pair[side]].abbr;
  l.minute = 5; const pilier = sh.on[0]; sh.on[0] = sh.on[10]; sh.on[10] = pilier; prepareFrontRows(l);
  return JSON.stringify({ banc: l.bancVersion ?? 0, cartons: sh.front.exclusions.length, mêlées: sh.front.uncontested,
    textes: l.events.filter(e => /carence en première ligne/.test(e.text)).map(e => e.text.slice(abbr.length + 3)) });
})()`));

let jeu = context(4242, { club: 102 }).toMatch();
try {
  const ancien = carence(jeu, 0);
  assert.deepEqual({ ...ancien, textes: undefined }, { banc: 0, cartons: 0, mêlées: true, textes: undefined });
  assert.deepEqual(ancien.textes, [TEXTE_MAIN], 'ancien régime : texte de main');
} finally { jeu.close(); }
jeu = context(4242, { club: 102 }).toMatch();
try {
  const banc = carence(jeu, 1);
  assert.equal(banc.banc, 1);
  assert.deepEqual(banc.textes, ['carence en première ligne. Les mêlées deviennent non disputées.'], 'banc v1 : sans réduction');
  console.log('Carence sans carton : texte de main en ancien régime, texte du banc v1 sinon.');
} finally { jeu.close(); }
