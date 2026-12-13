'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const Monde = require('./helpers/carriere-monde.cjs');

test('Frise Monde S10 : la finale et le rang national restent liés à leur compétition', t => {
  const jeu = Monde.ouvrir({ hebdomadaire: true, testVm: true });
  t.after(() => jeu.fermer());
  const club = 0, rival = 1;
  Monde.creer(jeu, club);
  const archives = Array.from({ length: 9 }, (_, i) => ({
    season: i + 1,
    standings: { elite: [rival, 2, 3, 4, 5, club] },
    champions: { elite: i === 2 ? club : rival },
    finalists: { elite: i === 2 ? rival : i > 2 ? club : 2 },
    europe: {
      challenge: i === 1 ? { phase: 'ended', champion: club, finalist: rival }
        : { phase: 'ended', champion: rival, finalist: i === 0 ? club : 2 },
    },
  }));
  jeu.bridge.vm.run(`S.season = 10; S.worldMode.yearbook = ${JSON.stringify(archives)}`);

  const { recent, timeline, careerSeasons } = jeu.call('snapshot').club.palmares;
  assert.equal(careerSeasons, 9);
  const anciennes = lignes => lignes.filter(ligne => ligne.source === 'carriere' && ligne.year <= 2028);
  assert.deepEqual(anciennes(recent), [], 'les saisons S1 et S2 sortent de la liste récente');
  assert.deepEqual(anciennes(timeline).map(({ year, competition, kind, rank }) => [year, competition, kind, rank]), [
    [2027, 'challenge', 'final', undefined],
    [2027, 'elite', 'rang', 6],
    [2028, 'challenge', 'titre', undefined],
    [2028, 'elite', 'rang', 6],
  ]);
  const saison3 = timeline.filter(ligne => ligne.year === 2029 && ligne.competition === 'elite');
  assert.deepEqual(saison3.map(({ kind, rank }) => [kind, rank]), [['rang', 6], ['titre', undefined]]);
});
