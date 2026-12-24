'use strict';
// Blessures de match longues (audit d'équilibre du 20/12/2026) : avant, toute blessure de match durait 1 à 4 semaines
// (1,2 blessé à la fois par club, joker médical jamais ouvert). Désormais environ une sur huit dure 5 à 16 semaines
// (blessures-match.json, même loi que les espoirs), sur une empreinte de la carrière, de la rencontre et du joueur :
// le flux Math.random du match ne change pas. Ligne de journal sans marque « blessuresLongues » : durée d'avant.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const TIRAGES = ancien => `JSON.stringify((() => {
  ${ancien ? 'globalThis.nativeAncienBlessuresLongues = true;' : ''}
  try {
    const out = [];
    for (let i = 0; i < 3000; i++) {
      const p = { id: 'joueur-' + i }, l = { pair: [i % 14, (i + 5) % 14] }, courte = 1 + (i % 4);
      out.push([courte, dureeBlessureMatch(p, l, courte)]);
    }
    return { reglage: nativeBlessuresReglages.longues, out };
  } finally { delete globalThis.nativeAncienBlessuresLongues; }
})())`;

test('Une blessure de match sur huit environ dure de 5 à 16 semaines, les autres restent de 1 à 4', () => {
  const jeu = ouvrir({ hebdomadaire: true, rapide: true, testVm: true });
  try {
    creer(jeu);
    const { reglage, out } = JSON.parse(jeu.bridge.vm.run(TIRAGES(false)));
    assert.deepEqual(reglage, { part: 0.12, semainesMin: 5, semainesMax: 16 }, 'loi lue dans les données');
    const longues = out.filter(([c, d]) => d !== c);
    for (const [, d] of longues) assert.ok(d >= 5 && d <= 16, 'durée longue bornée : ' + d);
    const part = longues.length / out.length;
    assert.ok(part > 0.09 && part < 0.15, 'part des blessures longues : ' + part.toFixed(3));
    assert.ok(new Set(longues.map(([, d]) => d)).size >= 10, 'durées longues variées');
    // Déterministe : même carrière, même rencontre, même joueur → même durée.
    assert.deepEqual(JSON.parse(jeu.bridge.vm.run(TIRAGES(false))).out, out);
    // Ancien journal : la durée tirée par le match est gardée telle quelle.
    const avant = JSON.parse(jeu.bridge.vm.run(TIRAGES(true))).out;
    assert.ok(avant.every(([c, d]) => c === d), 'sans marque : 1 à 4 semaines comme avant');
  } finally { jeu.fermer(); }
});

test('Le match appelle la durée longue après son propre tirage de 1 à 4 semaines', () => {
  const source = fs.readFileSync(path.join(__dirname, '../dist/rugby.js'), 'utf8');
  assert.match(source, /if\(Math\.random\(\)<risk\)\{p\.injury=rand\(1,4\);if\(typeof dureeBlessureMatch==='function'\)p\.injury=dureeBlessureMatch\(p,l,p\.injury\);/);
});
