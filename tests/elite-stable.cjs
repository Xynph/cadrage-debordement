'use strict';
// Tenue de l'élite mondiale (29/12/2026, marque de journal `eliteStable`), carrière Monde : un point de niveau gagné à
// l'entraînement vaut un point de note au poste à tous les étages. Avant, les qualités travaillées d'un joueur à 84 et plus
// butaient sur leur plafond (97) : le gain était perdu, et la note baissait même à partir de 88 ; plus personne ne remplaçait
// les joueurs à 90 et plus. Avec cette règle : derniers points plus longs à
// partir de 88, générations pauvres complétées à l'intersaison, potentiel des 17-19 ans du monde de départ relevé (pyramide.json). Une ligne de journal sans la marque garde l'ancien calcul.
const { test, after } = require('node:test');
const assert = require('node:assert/strict');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const jeu = ouvrir({ testVm: true, hebdomadaire: true, rapide: true, projectionMinimale: true, seed: 7 });
after(() => jeu.fermer());
creer(jeu, 29);
// Joueurs du monde de départ, clubs et centres ; relevé avant que les contrôles suivants ne touchent aux potentiels.
const lire = j => new Map(JSON.parse(j.bridge.vm.run('JSON.stringify([...S.clubs.flatMap(c => c.players), ...S.development.academy, ...S.aiRoster.academies.flatMap(a => a.players)].map(p => [p.id, [p.age, p.rating, p.dev.potential]]))')));
const departNeuf = lire(jeu);

// Deux points de niveau pour chaque joueur encore loin de son potentiel, versés semaine après semaine ; joueurs remis après.
const mesurer = ancien => JSON.parse(jeu.bridge.vm.run(`JSON.stringify((() => {
  globalThis.nativeAncienEliteStable = ${ancien};
  const exact = p => { const w = ROLE_WEIGHTS[p.fam] || ROLE_WEIGHTS[7]; let n = 0, d = 0; for (const [k, x] of Object.entries(w)) { n += x * skill(p, k); d += x; } return n / d; };
  try {
    return S.clubs.flatMap(c => c.players).filter(p => p.attributesV2 && p.age <= 26 && p.dev.potential - p.rating >= 3).map(p => {
      const q = JSON.parse(JSON.stringify(p)), depart = q.rating, note = exact(q), somme = a => Object.values(a).reduce((x, y) => x + y, 0) / 36, avant = somme(q.attributesV2);
      while (q.rating < depart + 2) growPlayer(q, .25, false);
      for (let i = 0; i < 25; i++) nativeInSeasonDevelopment.semaine(q);
      return { id: p.id, depart, niveau: q.rating - depart, note: exact(q) - note, qualites: somme(q.attributesV2) - avant, max: Math.max(...Object.values(q.attributesV2)) };
    });
  } finally { delete globalThis.nativeAncienEliteStable; }
})())`));
const moyenne = (l, k) => l.reduce((n, x) => n + x[k], 0) / l.length;

test('Un point de niveau vaut un point de note, jusqu’au sommet', () => {
  const neuf = mesurer(false), vieux = mesurer(true);
  const haut = neuf.filter(x => x.depart >= 88), hautVieux = vieux.filter(x => x.depart >= 88);
  assert.ok(haut.length >= 5, 'des joueurs à 88 et plus peuvent encore progresser');
  assert.ok(moyenne(hautVieux, 'note') < .5, 'ancien calcul : le gain se perd au sommet (' + moyenne(hautVieux, 'note') + ')');
  for (const [nom, l] of [['88+', haut], ['84-87', neuf.filter(x => x.depart >= 84 && x.depart < 88)], ['80-83', neuf.filter(x => x.depart >= 80 && x.depart < 84)]])
    assert.ok(Math.abs(moyenne(l, 'note') - moyenne(l, 'niveau')) < .15, nom + ' : note ' + moyenne(l, 'note') + ' pour ' + moyenne(l, 'niveau') + ' de niveau');
  for (const x of neuf) {
    assert.ok(x.max <= 97, 'plafond des qualités tenu');
    assert.ok(Math.abs(x.qualites - x.niveau) < .15, 'même quantité de progression sur les 36 qualités : ' + JSON.stringify(x));
  }
});

test('Rien ne change pour un joueur loin du plafond', () => {
  const vieux = new Map(mesurer(true).map(x => [x.id, x])), neuf = mesurer(false).filter(x => vieux.get(x.id).max < 97);
  assert.ok(neuf.length > 500, 'la grande majorité des jeunes');
  for (const x of neuf) assert.deepEqual(x, vieux.get(x.id), 'joueur loin du plafond : progression identique');
});

test('Les derniers points sont plus longs à partir de 88, pas en dessous', () => {
  const r = JSON.parse(jeu.bridge.vm.run(`JSON.stringify((() => {
    const base = S.clubs.flatMap(c => c.players).find(p => p.attributesV2 && p.age <= 26 && p.dev.potential >= 92);
    const xp = (niveau, ancien) => {
      globalThis.nativeAncienEliteStable = ancien;
      try { const q = JSON.parse(JSON.stringify(base)); q.rating = q.skillBase = niveau; q.dev.potential = 95; q.dev.xp = 0; growPlayer(q, .1, false); return q.dev.xp; }
      finally { delete globalThis.nativeAncienEliteStable; }
    };
    return { bas: [xp(87, true), xp(87, false)], haut: [xp(88, true), xp(88, false)], facteur: nativePyramide.sommet.facteur };
  })())`));
  assert.equal(r.bas[1], r.bas[0], 'sous 88 : inchangé');
  assert.ok(Math.abs(r.haut[1] / r.haut[0] - r.facteur) < 1e-9, 'à 88 et plus : progression freinée');
});

test('Une génération pauvre en grands potentiels est complétée, une génération fournie ne bouge pas', () => {
  const r = JSON.parse(jeu.bridge.vm.run(`JSON.stringify((() => {
    const R = nativePyramide.releve, tous = () => S.clubs.flatMap(c => c.players);
    const depart = new Map(tous().map(p => [p.id, p.dev.potential]));
    const compter = () => Object.fromEntries(Object.entries(R.plancher).map(([age, plancher]) => [age, tous().filter(p => p.age === Number(age) && p.rating >= plancher && p.dev.potential >= R.potentiel[0]).length]));
    const avant = compter();
    globalThis.nativeAncienEliteStable = true;
    let ancien; try { ancien = nativePotentialEvolution.releve(S); } finally { delete globalThis.nativeAncienEliteStable; }
    const eclos = nativePotentialEvolution.releve(S), encore = nativePotentialEvolution.releve(S);
    const montes = tous().filter(p => p.dev.potential !== depart.get(p.id)).map(p => [p.age, p.rating, depart.get(p.id), p.dev.potential]);
    return { R, avant, ancien, eclos, encore, apres: compter(), montes };
  })())`));
  assert.equal(r.ancien, 0, 'ancienne ligne de journal : rien');
  assert.ok(r.eclos > 0 && r.montes.length > 0, 'des joueurs éclosent');
  assert.equal(r.encore, 0, 'seconde passe : plus personne à compléter');
  for (const [age, note, potentielAvant, potentiel] of r.montes) {
    assert.ok(note >= r.R.plancher[age], 'joueur déjà au niveau de son âge');
    assert.ok(potentielAvant < r.R.potentiel[0] && potentiel >= r.R.potentiel[0] && potentiel <= r.R.potentiel[1], 'potentiel dans la fourchette');
  }
  for (const age of Object.keys(r.avant)) assert.ok(r.apres[age] <= Math.max(r.avant[age], r.R.parGeneration), 'jamais plus que prévu à ' + age + ' ans');
});

test('Le monde de départ compte assez de grands espoirs de 17 à 19 ans, sans toucher à leur niveau', () => {
  const r = JSON.parse(jeu.bridge.vm.run(`JSON.stringify((() => {
    const R = nativePyramide.releveDepart, freines = nativePyramide.croissance.titulaires, rangs = [];
    for (const c of S.clubs) for (const p of c.players) rangs.push([p, c.id]);
    for (const p of S.development.academy) rangs.push([p, S.club]);
    for (const a of S.aiRoster.academies) for (const p of a.players) rangs.push([p, a.clubId]);
    const forts = rangs.filter(([p, club]) => p.rating >= R.plancher[p.age] && p.dev.potential >= R.potentiel[0] && !Object.hasOwn(freines, CDWorldCareer.leagueId(S, club))).map(([p]) => p.age);
    const lireTout = () => JSON.stringify(rangs.map(([p]) => [p.id, p.rating, p.dev.potential])), etat = lireTout(), encore = nativePotentialEvolution.releveDepart(S);
    return { R, forts, encore, pareil: etat === lireTout() };
  })())`));
  for (const age of Object.keys(r.R.plancher)) assert.ok(r.forts.filter(a => a === Number(age)).length >= r.R.parGeneration, 'assez de grands espoirs à ' + age + ' ans');
  assert.equal(r.encore, 0, 'seconde passe : rien à relever');
  assert.ok(r.pareil, 'seconde passe : aucun joueur touché');
});

test('Une création rejouée sans la marque garde le monde de départ d’avant', () => {
  const avant = ouvrir({ testVm: true, hebdomadaire: true, rapide: true, projectionMinimale: true, seed: 7 });
  try {
    avant.bridge.vm.run('globalThis.nativeAncienEliteStable = true;');
    creer(avant, 29);
    const vieux = lire(avant), changes = [...departNeuf].filter(([id, v]) => JSON.stringify(v) !== JSON.stringify(vieux.get(id)));
    const R = JSON.parse(jeu.bridge.vm.run('JSON.stringify(nativePyramide.releveDepart)')), prevus = Object.keys(R.plancher).length * R.parGeneration;
    assert.equal(vieux.size, departNeuf.size, 'mêmes joueurs');
    assert.ok(changes.length > 0 && changes.length <= prevus, changes.length + ' jeunes relevés, au plus ' + prevus);
    for (const [id, [age, niveau, potentiel]] of changes) {
      assert.ok(R.plancher[age], 'seulement les 17-19 ans');
      assert.equal(niveau, vieux.get(id)[1], 'niveau inchangé');
      assert.ok(vieux.get(id)[2] < R.potentiel[0] && potentiel >= R.potentiel[0] && potentiel <= R.potentiel[1], 'potentiel relevé dans la fourchette');
    }
  } finally { avant.fermer(); }
});

test('Un joueur libre aussi au marché : ses deux copies d’une carrière rechargée éclosent ensemble', () => {
  const r = JSON.parse(jeu.bridge.vm.run(`JSON.stringify((() => {
    const age = Number(Object.keys(nativePyramide.releve.plancher)[0]);
    const libre = JSON.parse(JSON.stringify(S.clubs.flatMap(c => c.players).find(p => p.age === age && p.dev?.potential && !p.retired)));
    // Meilleur de sa génération, seule génération en manque : il éclot forcément.
    Object.assign(libre, { id: 'essai-deux-copies', rating: 85 }); libre.dev.potential = 86;
    for (const p of S.clubs.flatMap(c => c.players)) if (p.age === age && p.dev.potential >= 90) p.dev.potential = 89;
    const copie = JSON.parse(JSON.stringify(libre));
    S.economy.freeAgents.push(libre); S.market.push(copie);
    nativePotentialEvolution.releve(S);
    return [libre.dev.potential, copie.dev.potential];
  })())`));
  assert.ok(r[0] >= 90, 'il éclot');
  assert.equal(r[1], r[0], 'même potentiel dans les deux listes');
});
