'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const worldCareer = require('../native/engine/world-career.cjs');

test('La reprise annonce le premier match et le lundi réellement appliqués en saison 2', () => {
  const jeu = M.ouvrir({ testVm: true, rapide: true, internationalCareer: false });
  try {
    jeu.call('new_career', { mode: 'world-champ', club: 30, start: 'premiers-clubs' });
    const { vm } = jeu.bridge;
    // On place la carrière Monde à la fin de la saison sans jouer les matchs.
    // Le club anglais reste dans sa division et le vrai générateur installe la saison suivante.
    vm.run(`CDPreseason.open(S);CDReprise.sync(S);
      S.worldMode.week=CDWorldCareer.sizing(S).maxRound;S.round=S.worldMode.week;S.phase='ended';
      const calendrier=(${worldCareer.toString()})(CDWorldCareer.edition(S),s=>CDWorldCareer.active(s),
        CDWorldInitialContracts,CDWorldLnrCalendar,CDWorldSeniorCalibration,CDWorldPlayerCorrections);`);

    const graine = vm.seed();
    const lire = source => JSON.parse(vm.run('JSON.stringify(' + source + ')'));
    assert.ok(vm.run(`(()=>{
      const state=JSON.stringify(S);CDReprise.project();return JSON.stringify(S)===state;
    })()`), 'consulter la préparation laisse la carrière identique');
    const proposition = lire('CDReprise.project()');
    assert.equal(vm.seed(), graine, 'consulter la préparation ne consomme aucun tirage');
    const septSemaines = proposition.options.find(option => Math.floor(option.weeks) === 7);
    assert.ok(septSemaines, 'sept semaines proposées');
    vm.run(`nativeSystems.execute('reprise_choose',${JSON.stringify({ date: septSemaines.date })})`);
    const avant = lire('CDReprise.project()');
    assert.equal(avant.club.date, septSemaines.date);
    assert.equal(vm.run('S.reprise.choice'), 7, 'le choix reste exprimé en semaines dans la sauvegarde');

    // Dans la même fin de saison, consulter ensuite le club relégué en Pro D2.
    const relegue = lire(`(()=>{
      const {elite,accession}=S.worldMode.leagues;
      const clubAvant=S.club,mouvementAvant=S.worldMode.movement;
      S.club=elite.members.at(-1);
      S.worldMode.movement={elite:elite.members.slice(0,-1).concat(accession.members[0]),
        accession:accession.members.slice(1).concat(S.club)};
      try{return CDReprise.project();}
      finally{S.club=clubAvant;S.worldMode.movement=mouvementAvant;}
    })()`);
    assert.equal(relegue.club.reference, 7, 'la préparation du club relégué suit la Pro D2');
    assert.deepEqual(relegue.options.map(option => Math.floor(option.weeks)), [10, 9, 8, 7, 6, 5, 4]);

    vm.run('S.season++;calendrier.newSeason(S);S.history=[];CDReprise.handover(S);');
    const apres = lire('CDReprise.project()');
    assert.equal(apres.club.firstMatch, '2027-09-04', 'date générée pour la Premiership');
    assert.equal(apres.club.date, '2027-07-12', 'sept semaines avant le premier match');
    assert.equal(avant.club.date, apres.club.date, 'la date choisie doit être celle appliquée');
    assert.equal(avant.club.firstMatch, apres.club.firstMatch);
    assert.deepEqual(avant.club.friendlies, apres.club.friendlies);
  } finally {
    jeu.fermer();
  }
});
