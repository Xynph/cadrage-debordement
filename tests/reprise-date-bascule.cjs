'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const { terminerCalendrier } = require('./helpers/calendrier-monde-synthetique.cjs');

test('La reprise annonce le premier match et le lundi réellement appliqués en saison 2', () => {
  const jeu = M.ouvrir({ testVm: true, rapide: true, internationalCareer: false });
  try {
    jeu.call('new_career', { mode: 'world-champ', club: 30, start: 'premiers-clubs' });
    const { vm } = jeu.bridge;
    // On place la carrière Monde à la fin de la saison sans jouer les matchs.
    // Le club anglais reste dans sa division et le vrai générateur installe la saison suivante.
    terminerCalendrier(vm);

    const graine = vm.seed();
    const lire = source => JSON.parse(vm.run('JSON.stringify(' + source + ')'));
    assert.ok(vm.run(`(()=>{
      const state=JSON.stringify(S);CDReprise.project();return JSON.stringify(S)===state;
    })()`), 'consulter la préparation laisse la carrière identique');
    const proposition = lire('CDReprise.project()');
    assert.equal(vm.seed(), graine, 'consulter la préparation ne consomme aucun tirage');
    const septSemaines = proposition.options.find(option => Math.floor(option.weeks) === 7);
    assert.ok(septSemaines, 'sept semaines proposées');
    jeu.call('reprise_choose', { date: septSemaines.date });
    const avant = lire('CDReprise.project()');
    assert.equal(avant.club.date, septSemaines.date);
    assert.equal(vm.run('S.reprise.choice'), 7, 'le choix reste exprimé en semaines dans la sauvegarde');

    // Dans la même fin de saison, consulter ensuite le club relégué en Pro D2.
    const relegue = lire(`(()=>{
      const clubAvant=S.club;
      S.club=S.worldMode.movement.relegated[0];
      try{return CDReprise.project();}
      finally{S.club=clubAvant;}
    })()`);
    assert.equal(relegue.club.reference, 7, 'la préparation du club relégué suit la Pro D2');
    const journee = new Date(relegue.club.firstMatch);
    const lundi = Date.parse(relegue.club.firstMatch) - (journee.getUTCDay() + 6) % 7 * 86400000;
    const semaines = [10, 9, 8, 7, 6, 5, 4].filter(n => lundi - n * 7 * 86400000 >= Date.parse(relegue.calendarToday));
    assert.deepEqual(relegue.options.map(option => Math.floor(option.weeks)), semaines);

    // Deux semaines plus tôt, le club relégué dispose encore de toute la fenêtre de Pro D2.
    const toutes = lire(`(()=>{
      const etat = [S.club, S.round, S.worldMode.week];
      S.club = S.worldMode.movement.relegated[0];
      S.round -= 2; S.worldMode.week -= 2;
      try { return CDReprise.project().options.map(o => Math.floor(o.weeks)); }
      finally { [S.club, S.round, S.worldMode.week] = etat; }
    })()`);
    assert.deepEqual(toutes, [10, 9, 8, 7, 6, 5, 4]);


    const saisonSuivante = jeu.call('next_season', { confirmed: true });
    assert.equal(saisonSuivante.meta.season, 2);
    const apres = saisonSuivante.clubLife.reprise;
    assert.equal(apres.club.firstMatch, '2027-09-04', 'date générée pour la Premiership');
    assert.equal(apres.club.date, '2027-07-12', 'sept semaines avant le premier match');
    assert.equal(avant.club.date, apres.club.date, 'la date choisie doit être celle appliquée');
    assert.equal(avant.club.firstMatch, apres.club.firstMatch);
    assert.deepEqual(avant.club.friendlies, apres.club.friendlies);
  } finally {
    jeu.fermer();
  }
});
