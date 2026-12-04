'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

function lireReleve(veterans, avecJeuneLance) {
  const jeu = ouvrir({ hebdomadaire: true, rapide: true, testVm: true });
  try {
    creer(jeu, 103);
    const taille = veterans + 1 + Number(avecJeuneLance);
    return JSON.parse(jeu.bridge.vm.run(`JSON.stringify((() => {
      const own = S.clubs[S.club];
      const effectif = S.clubs.flatMap(c => c.players)
        .filter(p => p.id.startsWith('depth-') && !p.attributesV2).slice(0, ${taille});
      if (effectif.length !== ${taille}) throw Error('Effectif de profils compacts incomplet');
      own.players = effectif.map(p => JSON.parse(JSON.stringify(p)));
      const progression = own.players[${veterans}];
      const lance = ${avecJeuneLance} ? own.players.at(-1) : null;
      S.matchNotes = { version: 2, saison: S.season, joueurs: {}, detail: {}, passees: {}, confiance: {},
        semaine: null, recompenses: [], dernier: null, reg: {}, regJ: {}, equipes: {}, saisons: [] };
      for (const p of own.players) {
        Object.assign(p, { age: p === lance ? 20 : p === progression ? 23 : 36, rating: 50, skillBase: 50, injury: 0 });
        Object.assign(p.dev, { potential: 60, seasonStart: p === progression ? 49 : 50, xp: 0, minutes: 0, appearances: 0 });
        S.matchNotes.joueurs[p.id] = { s: [1, 70, 80, ...Array(11).fill(0)], f: [] };
      }
      S.phase = 'ended';
      const { seasonRecap } = nativeModel();
      const { launched, progressions } = seasonRecap.youth;
      return {
        lances: launched.length,
        baisses: seasonRecap.players.list.filter(p => p.ratingStart === 50 && p.rating === 48).length,
        places: progressions.length,
        joueur: progression.id,
        hausses: progressions.filter(p => p.rating > p.ratingStart).map(p => [p.id, p.ratingStart, p.rating]),
        // Le volet droit de recap_saison_ecran_releve.gd prend les six premières lignes dans cet ordre.
        visibles: progressions.slice(0, 6).map(p => p.id),
      };
    })())`));
  } finally {
    jeu.fermer();
  }
}

test('La Relève retient une hausse même si huit vétérans baissent davantage', () => {
  const bilan = lireReleve(8, false);
  assert.equal(bilan.lances, 0);
  assert.equal(bilan.baisses, 8);
  assert.equal(bilan.places, 8);
  assert.deepEqual(bilan.hausses, [[bilan.joueur, 49, 50]]);
});

test('Avec un jeune lancé, la hausse reste visible parmi les six lignes de la Relève', () => {
  const bilan = lireReleve(6, true);
  assert.equal(bilan.lances, 1);
  assert.equal(bilan.baisses, 6);
  assert.equal(bilan.places, 7);
  assert.deepEqual(bilan.hausses, [[bilan.joueur, 49, 50]]);
  assert.ok(bilan.visibles.includes(bilan.joueur), 'Le +1 doit être visible sans ouvrir « +1 autre »');
});
