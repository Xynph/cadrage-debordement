'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');

test('Un renvoi disputé après des points conserve le déroulé des anciens matchs Monde', t => {
  const jeu = M.ouvrir({ seed: 25973, hebdomadaire: true, rapide: true, testVm: true });
  t.after(() => jeu.fermer());
  M.creer(jeu);
  const vm = jeu.bridge.vm;
  vm.run(`const matchRenvoi = (() => {
    const f = S.worldMode.fixtures.find(f => f.phase === 'league' && [f.homeId, f.awayId].includes(S.club));
    const pair = [f.homeId, f.awayId];
    S.round = f.week;
    const l = createRugbyMatch(pair);
    initPilotage(l);
    return JSON.stringify(l);
  })()`);
  const rejouer = (cause, ancien, court = false) => vm.run(`(() => {
    const l = JSON.parse(matchRenvoi);
    if (${ancien}) delete l.renvoiScoreVersion;
    l.minute = 12;
    const origine = l.events.length, rng = Math.random, niveau = unit, carnet = kickoffPolicy, pilotage = pilotageRenvoi, qualites = qualitesRenvoi;
    let tirages = 0;
    // Deux camps à niveau égal (jeu aérien compris : QUALITES), renvoi ordinaire, tirage juste au-dessus de l'ancienne chance.
    unit = () => 70;
    qualitesRenvoi = () => 0;
    kickoffPolicy = () => ({ choice:'normal', retain:0, distance:${court ? '[10,14]' : 'null'} });
    pilotageRenvoi = () => ({ distance:${court ? .6 : 1}, garde:0 });
    Math.random = () => { tirages++; return .13; };
    try {
      const joue = performKickRestart(l, 'kickoff', 1, ${JSON.stringify(cause)}, 0);
      return { joue, possession: l.possession, distance: Math.abs(50 - l.territory), tirages,
        reception: l.events.slice(origine).find(e => e.scene?.kind === 'reception')?.scene?.team };
    } finally { Math.random = rng; unit = niveau; kickoffPolicy = carnet; pilotageRenvoi = pilotage; qualitesRenvoi = qualites; }
  })()`);
  const avant = rejouer('score', true);
  const neuf = rejouer('score', false);
  const debut = rejouer('start', false);
  assert.equal(avant.joue, true);
  assert.equal(avant.possession, 0);
  assert.equal(avant.reception, 0);
  assert.equal(debut.possession, 0);
  assert.equal(neuf.joue, true);
  assert.equal(neuf.tirages, avant.tirages);
  assert.equal(neuf.distance, avant.distance);
  assert.ok(neuf.distance >= 10);
  assert.equal(neuf.possession, 1, 'l’équipe qui botte reprend un renvoi qui lui échappait avant');
  assert.equal(neuf.reception, 1);
  const court = rejouer('score', false, true);
  assert.ok(court.distance < 10, 'cas limite du cumul de deux consignes courtes');
  assert.deepEqual(court, rejouer('score', true, true), 'aucun bonus sur une trajectoire sous les 10 m');
});
