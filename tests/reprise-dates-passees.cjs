'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir } = require('./helpers/carriere-monde.cjs');

test('Monde : aucune nouvelle reprise antérieure au jour de carrière', () => {
  const jeu = ouvrir({ testVm: true, rapide: true, internationalCareer: false });
  try {
    jeu.call('new_career', { mode: 'world-champ', club: 30, start: 'premiers-clubs' });
    const { vm } = jeu.bridge;
    vm.run("CDPreseason.open(S);CDReprise.handover(S);S.round=S.worldMode.week=CDWorldCareer.sizing(S).maxRound;S.phase='ended'");
    const projet = () => JSON.parse(vm.run('JSON.stringify(CDReprise.project())'));
    const choisir = payload => vm.run(`nativeSystems.execute('reprise_choose',${JSON.stringify(payload)})`);
    const avant = projet();
    assert.equal(avant.calendarToday, '2027-07-05');
    assert.equal(avant.club.date, '2027-07-05', 'le premier lundi encore possible remplace la date habituelle de juin');
    assert.ok(avant.options.every(o => o.date >= avant.calendarToday));
    assert.throws(() => choisir({ date: '2027-06-28' }), /non proposée/);
    choisir({ habitual: true });
    assert.equal(projet().club.date, '2027-07-05');
    choisir({ date: '2027-07-12' });
    assert.equal(projet().club.date, '2027-07-12');
    // Une ancienne sauvegarde contient 10 semaines, donc une reprise antérieure au 5 juillet.
    vm.run('S.reprise.choice=10');
    assert.equal(projet().club.date, '2027-06-21', 'la décision enregistrée garde ses effets');
  } finally { jeu.fermer(); }
});
