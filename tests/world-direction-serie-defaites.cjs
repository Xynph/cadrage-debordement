'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

test('Six défaites de championnat peuvent coûter son poste à un entraîneur IA', () => {
  const jeu = ouvrir({ hebdomadaire: true, rapide: true, testVm: true });
  try {
    creer(jeu);
    const vm = jeu.bridge.vm;
    const avant = JSON.parse(vm.run(`JSON.stringify((()=>{
      const ligue = 'elite';
      const id = S.worldMode.leagues[ligue].members.find(id => id !== S.club);
      const rencontres = S.worldMode.fixtures.filter(f => f.competitionId === ligue && f.phase === 'league'
        && (f.homeId === id || f.awayId === id)).slice(0, 6);
      S.season = 5;
      S.worldMode.week = S.round = 6;
      S.history = rencontres.map((f, round) => ({
        fixtureId: f.id, competitionId: ligue, season: S.season, phase: 'league', round,
        pair: [f.homeId, f.awayId], score: f.homeId === id ? [0, 28] : [28, 0],
        tries: f.homeId === id ? [0, 4] : [4, 0],
      }));
      const rangs = CDWorldCareer.rows(S, ligue);
      const place = rangs.findIndex(r => r.clubId === id) + 1;
      const direction = S.clubDirections.clubs[id];
      direction.objective = place - 4;
      direction.president.traits.patience = 60;
      direction.confidence = 60;
      const graine = Array.from({length: 100}, (_, i) => i)
        .find(i => (seedHash(i+'|sack|'+id+'|5|6') % 10000) < 2500);
      S.clubDirections.seed = graine;
      const staff = S.staffCareer.people.flat();
      const libres = staff.filter(p => p.clubId === null && p.role === 'coach' && p.age < p.retireAge - 1);
      const { lost, form } = rangs[place - 1];
      return { id, objectif: direction.objective, lost, form, graine, titulaire: direction.coach.id,
        libres: libres.map(p => p.id) };
    })())`));
    assert.ok(avant.objectif >= 1, 'quatre places de retard sur un objectif valide');
    assert.equal(avant.lost, 6);
    assert.deepEqual(avant.form, ['D', 'D', 'D', 'D', 'D'], 'la forme publiée contient les cinq derniers résultats');
    assert.ok(Number.isInteger(avant.graine), 'tirage favorable au renvoi avec le barème en vigueur');
    assert.ok(avant.titulaire && avant.libres.length, 'un titulaire et des remplaçants sont disponibles');

    vm.run('nativeClubDirections.weekly()');
    const apres = JSON.parse(vm.run(`JSON.stringify((()=>{
      const id = ${avant.id};
      const titulaire = S.clubDirections.clubs[id].coach.id;
      const staff = S.staffCareer.people.flat();
      return { titulaire, ancienClub: staff.find(p => p.id === ${JSON.stringify(avant.titulaire)}).clubId,
        nouveauClub: staff.find(p => p.id === titulaire).clubId };
    })())`));
    assert.notEqual(apres.titulaire, avant.titulaire, 'la série de défaites déclenche le remplacement');
    assert.ok(avant.libres.includes(apres.titulaire));
    assert.equal(apres.ancienClub, null);
    assert.equal(apres.nouveauClub, avant.id);
  } finally {
    jeu.fermer();
  }
});
