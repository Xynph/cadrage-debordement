'use strict';
// Déclin de l'âge gardé d'une saison à l'autre (audit d'équilibre du 20/12/2026) : de 30 à 33 ans, le déclin annuel calculé
// est de 0,2 à 0,4 point ; la note de fin de saison, arrondie sans garder le reste, l'effaçait chaque année (aucun joueur
// de 27 à 34 ans ne baissait). Le reste de l'arrondi est désormais gardé (p.dev.resteNote) : sur quatre saisons, la note
// baisse. Une ligne de journal sans marque « resteNote » (nativeAncienResteNote) garde l'arrondi d'avant.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

// Quatre transitions annuelles d'un centre de 30 ans (profil détaillé, saison suivie, aucun gain en attente).
// Courbe d'âge de l'époque (sans la piste D du 22/12/2026, marque courbeAge coupée) : ce test porte sur l'arrondi seul.
const QUATRE_SAISONS = (ancien, courbe = false) => `JSON.stringify((() => {
  ${ancien ? 'globalThis.nativeAncienResteNote = true;' : ''}
  ${courbe ? '' : 'globalThis.nativeAncienCourbeAge = true;'}
  try {
    const p = JSON.parse(JSON.stringify(S.clubs.flatMap(c => c.players).find(q => q.attributesV2 && q.gameplayPosition === 'Centre')));
    Object.assign(p, { age: 30, rating: 75, skillBase: 75 });
    p.attributesV2 = Object.fromEntries(Object.keys(p.attributesV2).map(k => [k, 75]));
    p.skills = lnrProjectV12(p);
    Object.assign(p.dev, { potential: 75, seasonStart: 75, xp: 0, minutes: 0, appearances: 0, lastYear: 0 });
    delete p.dev.resteNote;
    const notes = [p.rating], restes = [];
    for (let saison = 1; saison <= 4; saison++) {
      p.dev.etale = { s: saison, t: 0 };
      p.dev.inSeasonGrowthSeason = saison;
      ageDevelopmentPlayer(p, saison);
      notes.push(p.rating); restes.push(p.dev.resteNote ?? 0);
    }
    return { notes, restes, age: p.age };
  } finally { delete globalThis.nativeAncienResteNote; delete globalThis.nativeAncienCourbeAge; }
})())`;

test('Le déclin de 30 à 33 ans se cumule au lieu d’être effacé par l’arrondi', () => {
  const jeu = ouvrir({ hebdomadaire: true, rapide: true, testVm: true });
  try {
    creer(jeu);
    const neuf = JSON.parse(jeu.bridge.vm.run(QUATRE_SAISONS(false)));
    const avant = JSON.parse(jeu.bridge.vm.run(QUATRE_SAISONS(true)));
    assert.equal(neuf.age, 34);
    // Arrondi d'avant : chaque année le déclin (moins d'un demi-point) s'efface.
    assert.deepEqual(avant.notes, [75, 75, 75, 75, 75], 'ancien journal : note figée');
    // Reste gardé : la note baisse d'au moins un point en quatre saisons, jamais de plus d'un point par saison.
    assert.ok(neuf.notes[4] <= 74, 'note après quatre saisons : ' + neuf.notes.join(' → '));
    for (let i = 1; i < neuf.notes.length; i++) assert.ok(neuf.notes[i - 1] - neuf.notes[i] <= 1 && neuf.notes[i] <= neuf.notes[i - 1]);
    for (const r of neuf.restes) assert.ok(Math.abs(r) <= 0.5, 'reste borné à un demi-point : ' + r);
    // Déterministe : deux passes donnent la même suite.
    assert.deepEqual(JSON.parse(jeu.bridge.vm.run(QUATRE_SAISONS(false))), neuf);
  } finally { jeu.fermer(); }
});

// Courbe d'âge (piste D, 22/12/2026, marque courbeAge) : progression par âge et déclin de l'âge réglés en données
// (native/engine/progression-age.json). Les 21-26 ans progressent moins vite, les 30 ans et plus déclinent plus.
test('Courbe d’âge : les 21-26 ans progressent moins vite et le déclin de 30 à 33 ans se voit', () => {
  const jeu = ouvrir({ hebdomadaire: true, rapide: true, testVm: true });
  try {
    creer(jeu);
    const reglage = require('../native/engine/progression-age.json');
    const facteurs = ancien => JSON.parse(jeu.bridge.vm.run(`JSON.stringify((() => {
      ${ancien ? 'globalThis.nativeAncienCourbeAge = true;' : ''}
      try { return [18, 21, 22, 23, 26, 27, 29, 30, 31, 32].map(age => ageGrowth({ age })); }
      finally { delete globalThis.nativeAncienCourbeAge; }
    })())`));
    const attendu = [18, 21, 22, 23, 26, 27, 29, 30, 31, 32].map(age => (reglage.croissance.find(([m]) => age <= m) || [0, 0])[1]);
    assert.deepEqual(facteurs(false), attendu, 'facteurs d’âge lus dans progression-age.json');
    assert.deepEqual(facteurs(true), [1.4, 1.4, 1.4, 1, 1, .5, .5, .15, .15, 0], 'ligne sans la marque : facteurs d’avant');
    assert.ok(attendu[3] < 1 && attendu[4] < 1, 'les 23-26 ans progressent moins qu’avant');
    // Déclin : le même centre de 30 ans, quatre transitions annuelles, perd plus avec la courbe qu'avec celle d'avant.
    const neuf = JSON.parse(jeu.bridge.vm.run(QUATRE_SAISONS(false, true))), avant = JSON.parse(jeu.bridge.vm.run(QUATRE_SAISONS(false)));
    assert.ok(75 - neuf.notes[4] >= 2 * (75 - avant.notes[4]) && neuf.notes[4] <= 72, 'déclin de 30 à 33 ans : ' + neuf.notes.join(' → ') + ' (avant : ' + avant.notes.join(' → ') + ')');
  } finally { jeu.fermer(); }
});
