'use strict';
// Blessures de match à la durée du rugby pro réel (22/12/2026, captures/equilibre-carriere/BLESSURES-REEL.md) : avant,
// 1 à 4 semaines (une sur huit de 5 à 16), soit 1,45 blessé à la fois par club contre 3 à 10 dans les clubs pros (3,2 après). Désormais
// la durée suit les paliers de blessures-match.json (« reelles ») : environ 8 semaines en moyenne, une sur cinq de 13 à 30
// semaines (droit au joker médical). Tirage par empreinte : le flux Math.random du match ne change pas. Ligne de journal
// sans marque « blessuresReelles » : durée d'avant.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const TIRAGES = ancien => `JSON.stringify((() => {
  ${ancien ? 'globalThis.nativeAncienBlessuresReelles = true;' : ''}
  try {
    const out = [];
    for (let i = 0; i < 4000; i++) out.push([1 + (i % 4), dureeBlessureReelle('apres|essai|' + i, 1 + (i % 4))]);
    return out;
  } finally { delete globalThis.nativeAncienBlessuresReelles; }
})())`;

test('Une blessure de match dure en moyenne 7 à 9 semaines, une sur cinq environ au moins 13 semaines', () => {
  const jeu = ouvrir({ hebdomadaire: true, rapide: true, testVm: true });
  try {
    creer(jeu);
    const out = JSON.parse(jeu.bridge.vm.run(TIRAGES(false))), d = out.map(([, x]) => x);
    const moyenne = d.reduce((a, b) => a + b, 0) / d.length, part = f => d.filter(f).length / d.length;
    assert.ok(moyenne >= 7 && moyenne <= 9, 'durée moyenne : ' + moyenne.toFixed(2));
    assert.ok(d.every(x => Number.isInteger(x) && x >= 1 && x <= 30), 'durées entières de 1 à 30 semaines');
    assert.ok(part(x => x <= 2) > 0.23 && part(x => x <= 2) < 0.33, 'courtes (1-2) : ' + part(x => x <= 2).toFixed(3));
    assert.ok(part(x => x >= 13) > 0.16 && part(x => x >= 13) < 0.24, 'très longues (13+) : ' + part(x => x >= 13).toFixed(3));
    assert.deepEqual(JSON.parse(jeu.bridge.vm.run(TIRAGES(false))), out, 'déterministe');
    const avant = JSON.parse(jeu.bridge.vm.run(TIRAGES(true)));
    assert.ok(avant.every(([c, x]) => c === x), 'sans marque : durée tirée par le match gardée');
  } finally { jeu.fermer(); }
});

test('Match complet, incidents et matchs simulés passent par la durée réaliste', () => {
  const lire = f => fs.readFileSync(path.join(__dirname, '..', f), 'utf8');
  assert.match(lire('dist/rugby.js'), /p\.injury=dureeBlessureMatch\(p,l,p\.injury\);if\(typeof dureeBlessureReelle==='function'\)p\.injury=dureeBlessureReelle\(/);
  assert.match(lire('native/engine/incidents-match.cjs'), /p\.injury=Math\.max\(before,x\.semaines,reelle\)/);
  assert.match(lire('native/engine/effets-simules.cjs'), /p\.injury=dureeReelle\('simule\|'/);
});
