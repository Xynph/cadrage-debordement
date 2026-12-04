'use strict';

const assert = require('node:assert/strict');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const jeu = ouvrir({ hebdomadaire: true, rapide: true, testVm: true });
try {
  creer(jeu);
  const resultat = JSON.parse(jeu.bridge.vm.run(`JSON.stringify((() => {
    const api = CDInterclubWorld;
    const [a, b, c] = S.worldMode.leagues.srp.members;
    const key = [a, b].sort((x, y) => x - y).join(':');
    const record = (club1, club2, score, phase = 'league') => {
      S.round++;
      const r = { fixtureId: 'srp:scenario:' + S.round, competitionId: 'srp',
        phase, season: S.season, week: S.round, pair: [club1, club2], score };
      return api.accept(S, r);
    };
    record(a, b, [21, 18]);
    record(a, b, [18, 21]);
    record(a, b, [21, 18]);
    const original = JSON.stringify(S.interclubWorld);
    const avant = [derbySeed(a, b), derbyTension(S, a, b), isDerby(S, a, b)];
    const semaine = S.round;
    const barrage = record(a, b, [21, 18], 'elimination');
    const apres = [derbySeed(a, b), derbyTension(S, a, b), isDerby(S, a, b)];
    const coach = JSON.stringify(S.interclubWorld.coaches);
    const bilan = S.interclubWorld.pairs[key];
    const suite = () => [
      record(c, b, [21, 18]),
      record(a, b, [18, 21]),
      record(a, b, [40, 10]),
    ].map(({ tension, pressure, type }) => [tension, pressure, type]);
    const avec = suite();
    S.interclubWorld = JSON.parse(original);
    S.round = semaine + 1;
    const sans = suite();
    return { avant, apres, coachIdentique: coach === JSON.stringify(JSON.parse(original).coaches),
      bilan: [bilan.games, bilan.winsA, bilan.winsB, bilan.draws],
      echo: [barrage.phase, barrage.winner], a, avec, sans };
  })())`));

  assert.deepEqual(resultat.avant, [0, 58, false], 'rivalité vécue sous le seuil');
  assert.deepEqual(resultat.bilan, [4, 3, 1, 0], 'barrage compté dans le bilan');
  assert.deepEqual(resultat.echo, ['elimination', resultat.a], 'écho du barrage conservé');
  assert.deepEqual(resultat.apres, resultat.avant, 'le barrage ne crée pas de derby');
  assert.equal(resultat.coachIdentique, true, 'la pression des bancs reste identique');
  assert.deepEqual(resultat.avec, resultat.sans, 'les effets des matchs suivants restent identiques');
  console.log('Barrage compté, tension et pression identiques avant et après le barrage.');
} finally {
  jeu.fermer();
}
