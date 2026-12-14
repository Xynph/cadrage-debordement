'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir } = require('./helpers/carriere-monde.cjs');
const { terminerCalendrier } = require('./helpers/calendrier-monde-synthetique.cjs');
const competitions = require('../native/engine/international-competitions.cjs');
const convocations = require('../native/engine/international-callups.cjs');
const { createInternationalCareer } = require('../native/engine/international-career.cjs');
const { createManagerRole } = require('../native/engine/international-manager.cjs');

// Carrière Monde (club 30) en fin de saison 1, avec ses outils (date des sélections posée à la main).
function intersaison() {
  const jeu = ouvrir({ testVm: true, rapide: true, internationalCareer: false, mandatoryPress: false });
  jeu.call('new_career', { mode: 'world-champ', club: 30, start: 'premiers-clubs' });
  const { vm } = jeu.bridge;
  terminerCalendrier(vm);
  const projet = () => JSON.parse(vm.run('JSON.stringify(CDReprise.project())'));
  const choisir = p => vm.run(`nativeSystems.execute('reprise_choose',${JSON.stringify(p)})`);
  // Ouvre un calendrier international à la date testée avec ses résultats historiques.
  const calendrier = createInternationalCareer(competitions, convocations);
  const dateInternationale = jour => {
    const national = { career: calendrier.initial(jour, 4242), role: createManagerRole({ date: jour }, []), mail: [] };
    vm.run(`S.national=${JSON.stringify(national)}`);
  };
  return { jeu, vm, projet, choisir, dateInternationale };
}

test('Monde : la reprise suit la date internationale ; une date de reprise échue reprend la préparation historique au clic', () => {
  const { jeu, vm, projet, choisir, dateInternationale } = intersaison();
  try {
    // L'horloge du club reste au 5 juillet pendant toute l'intersaison internationale.
    dateInternationale('2027-07-14');
    let r = projet();
    assert.equal(r.calendarToday, '2027-07-14');
    assert.equal(r.club.date, '2027-07-19');
    assert.deepEqual(r.options.map(o => o.date), ['2027-07-19']);
    assert.equal(r.editable, true);
    assert.equal(r.advice.date, '2027-07-19');
    assert.throws(() => choisir({ date: '2027-07-12' }), /non proposée/);

    // Ancienne sauvegarde tardive, sans aucune date choisie pour la saison suivante.
    dateInternationale('2027-07-20');
    r = projet();
    assert.equal(r.club.date, null);
    assert.deepEqual(r.options, []);
    assert.equal(r.editable, false);
    assert.throws(() => choisir({ habitual: true }), /non proposée/);
    assert.throws(() => choisir({ date: '2027-07-19' }), /non proposée/);
    assert.equal(vm.run('S.reprise.season'), 1);
    const habituelleAcquise = r.club.habitual;
    // 14/12/2026 : la date de reprise échue ouvre « Nouvelle saison » (l'avance d'un jour d'intersaison n'est plus offerte,
    // nouvelle-saison-parallele.cjs) ; le clic reprend la préparation historique échue, sans faire reculer la date.
    jeu.call('next_season', { confirmed: true });
    assert.equal(vm.run('S.preseason.today'), '2027-07-20', 'l’été du club commence le jour du clic, sans recul');
    assert.equal(projet().club.date, habituelleAcquise, 'le clic reprend la préparation historique échue');
    assert.equal(vm.run('S.reprise.season'), 2);
    assert.deepEqual(projet().options, []);
  } finally { jeu.fermer(); }
});

// 14/12/2026 : « Nouvelle saison » s'ouvre le jour de la reprise (19/07, club 30) ; le clic fige la date arrivée à échéance.
test('Monde : le clic au jour de la reprise fige la date arrivée à échéance, sans recul', () => {
  const { jeu, vm, projet, dateInternationale } = intersaison();
  try {
    dateInternationale('2027-07-19');
    assert.equal(vm.run('CDReprise.jourOuverture(S)'), '2027-07-19');
    jeu.call('next_season', { confirmed: true });
    assert.equal(vm.run('S.national.career.date'), '2027-07-19');
    assert.equal(vm.run('S.preseason.today'), '2027-07-19');
    assert.equal(vm.run('S.reprise.choice'), 6);
    assert.equal(projet().club.date, '2027-07-19');
  } finally { jeu.fermer(); }
});

// Sélection restée jusqu'à l'ouverture (ancienne sauvegarde) : saison 2, reprise du club inchangée.
test('Monde : le clic à l’ouverture du calendrier (ancienne sauvegarde) ouvre la saison 2 sans recul', () => {
  const { jeu, vm, projet, dateInternationale } = intersaison();
  try {
    // Date de reprise (19/07) figée en quittant son jour, comme le faisait la journée d'intersaison avant le 14/12/2026.
    dateInternationale('2027-07-19');
    vm.run('CDReprise.retainNextDefault(S,true)');
    assert.equal(vm.run('S.reprise.choice'), 6);
    dateInternationale('2027-08-16');
    assert.equal(jeu.call('next_season', { confirmed: true }).meta.season, 2);
    assert.equal(projet().club.date, '2027-07-19');
  } finally { jeu.fermer(); }
});
