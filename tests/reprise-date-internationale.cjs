'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir } = require('./helpers/carriere-monde.cjs');
const { terminerCalendrier } = require('./helpers/calendrier-monde-synthetique.cjs');
const competitions = require('../native/engine/international-competitions.cjs');
const convocations = require('../native/engine/international-callups.cjs');
const { createInternationalCareer } = require('../native/engine/international-career.cjs');
const { createManagerRole } = require('../native/engine/international-manager.cjs');

test('Monde : la reprise suit la date internationale jusque dans la nouvelle saison', () => {
  const jeu = ouvrir({ testVm: true, rapide: true, internationalCareer: false, mandatoryPress: false });
  try {
    jeu.call('new_career', { mode: 'world-champ', club: 30, start: 'premiers-clubs' });
    const { vm } = jeu.bridge;
    terminerCalendrier(vm);
    const projet = () => JSON.parse(vm.run('JSON.stringify(CDReprise.project())'));
    const choisir = p => vm.run(`nativeSystems.execute('reprise_choose',${JSON.stringify(p)})`);
    // Ouvre un calendrier international à la date testée avec ses résultats historiques.
    // Les journées qui nous intéressent sont ensuite avancées par la commande du jeu.
    const calendrier = createInternationalCareer(competitions, convocations);
    const dateInternationale = jour => {
      const national = { career: calendrier.initial(jour, 4242), role: createManagerRole({ date: jour }, []), mail: [] };
      vm.run(`S.national=${JSON.stringify(national)}`);
    };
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
    const ancienneReprise = vm.run('JSON.stringify(S.reprise)');
    const habituelleAcquise = r.club.habitual;
    jeu.call('advance_day', { fromDate: '2027-07-20' });
    assert.equal(projet().club.date, habituelleAcquise, 'le premier jour joué reprend la préparation historique échue');
    assert.equal(vm.run('S.reprise.season'), 2);
    assert.deepEqual(projet().options, []);

    // Une journée réellement avancée fige la date arrivée à échéance.
    vm.run(`S.reprise=${ancienneReprise}`);
    dateInternationale('2027-07-19');
    jeu.call('advance_day', { fromDate: '2027-07-19' });
    assert.equal(vm.run('S.national.career.date'), '2027-07-20');
    assert.equal(vm.run('S.reprise.choice'), 6);
    assert.equal(projet().club.date, '2027-07-19');
    dateInternationale('2027-08-16');
    assert.equal(jeu.call('next_season', { confirmed: true }).meta.season, 2);
    assert.equal(projet().club.date, '2027-07-19');
  } finally { jeu.fermer(); }
});
