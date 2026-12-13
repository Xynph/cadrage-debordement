'use strict';
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir } = require('./helpers/carriere-monde.cjs');
const worldCareer = require('../native/engine/world-career.cjs');

test('La projection réutilise le calendrier de la saison et des membres de la division', () => {
  const jeu = ouvrir({ rapide: true, testVm: true });
  try {
    jeu.call('new_career', { mode: 'world-champ', club: 0 });
    const { vm } = jeu.bridge;
    // Compter les appels au vrai générateur et comparer à ses rencontres.
    vm.run(`
      let generations = 0, rencontresGenerees;
      const calendrier = (CDWorldCompetitions =>
        (${worldCareer.toString()})(CDWorldCareer.edition(S), s => CDWorldCareer.active(s))
      )({...CDWorldCompetitions, regularFixtures(options) {
        generations++;
        rencontresGenerees = CDWorldCompetitions.regularFixtures(options);
        return rencontresGenerees;
      }});
      const membres = S.worldMode.leagues.elite.members;
      const projection = id => calendrier.nextClubCalendar(S, id);
    `);
    const graine = vm.seed();
    function verifier(id, attendues) {
      const resultat = JSON.parse(vm.run(`JSON.stringify(projection(${id}))`));
      const date = vm.run(`rencontresGenerees.filter(f => f.homeId === ${id} || f.awayId === ${id})
        .map(f => f.date).sort()[0]`);
      assert.deepEqual(resultat, { league: 'elite', date });
      assert.equal(vm.run('generations'), attendues, 'nombre de générations du calendrier');
      assert.equal(vm.seed(), graine, 'la projection ne consomme aucun tirage');
    }

    verifier('membres[0]', 1);
    vm.run("projection(membres[0]).date = '2000-01-01'");
    verifier('membres[0]', 1);
    verifier('membres[1]', 1);
    vm.run(`const promu = S.worldMode.leagues.accession.members[0];
      S.worldMode.movement = {elite: membres.slice(0, -1).concat(promu),
        accession: S.worldMode.leagues.accession.members.slice(1).concat(membres.at(-1))};`);
    verifier('membres[0]', 2);
    verifier('promu', 2);
    vm.run('S.season++');
    verifier('promu', 3);
  } finally { jeu.fermer(); }
});
