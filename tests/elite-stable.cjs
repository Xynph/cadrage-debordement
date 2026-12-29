'use strict';
// Tenue de l'élite mondiale (29/12/2026, marque de journal `eliteStable`), carrière Monde : un point de niveau gagné à
// l'entraînement vaut un point de note au poste à tous les étages. Avant, les qualités travaillées d'un joueur à 84 et plus
// butaient sur leur plafond (97) : le gain était perdu, et la note baissait même à partir de 88 ; plus personne ne remplaçait
// les joueurs à 90 et plus. Avec cette règle : derniers points plus longs à partir de 88 et davantage de pépites (pyramide.json). Une ligne de journal sans la marque garde l'ancien calcul.
const { test, after } = require('node:test');
const assert = require('node:assert/strict');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const jeu = ouvrir({ testVm: true, hebdomadaire: true, rapide: true, projectionMinimale: true, seed: 7 });
after(() => jeu.fermer());
creer(jeu, 29);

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

test('Plus de pépites dans les centres des grands championnats, aucune de plus ailleurs', () => {
  const r = JSON.parse(jeu.bridge.vm.run(`JSON.stringify((() => {
    const tirer = ancien => {
      globalThis.nativeAncienEliteStable = ancien;
      try {
        return S.clubs.flatMap(c => { const ligue = CDWorldCareer.leagueId(S, c.id); return Array.from({ length: 90 }, (_, i) => {
          const j = academyPlayer(c.id, i % 15, 2 + Math.floor(i / 30), 70000 + i, false, c);
          return [ligue, CDWorldSeniorCalibration.youthPotential(S, c, j, academyRecruitmentWeight(c)), j.rating];
        }); });
      } finally { delete globalThis.nativeAncienEliteStable; }
    };
    return { avant: tirer(true), apres: tirer(false) };
  })())`));
  const forts = l => l.filter(([, potentiel]) => potentiel >= 90).length;
  assert.ok(forts(r.apres) >= 2 * forts(r.avant), 'au moins deux fois plus de potentiels de 90 : ' + forts(r.avant) + ' → ' + forts(r.apres));
  assert.ok(r.apres.every(([, , note], i) => note === r.avant[i][2]), 'niveaux d’arrivée inchangés');
  const petites = new Set(['accession', 'nationale', 'champ', 'jlo-d2', 'guest']);
  assert.deepEqual(r.apres.filter(([l]) => petites.has(l)), r.avant.filter(([l]) => petites.has(l)), 'petites divisions inchangées');
});
