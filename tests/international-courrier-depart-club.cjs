'use strict';

const assert = require('node:assert/strict');
const test = require('node:test');
const makeNational = require('../native/engine/international-native.cjs');
const { nationalFacts } = require('../native/engine/worker.cjs');
const { ouvrir } = require('./helpers/carriere-monde.cjs');

test('Monde : en double mandat, le courrier du club annonce le départ et celui de la sélection le rassemblement', () => {
  const jeu = ouvrir({ testVm: true, simulation: true });
  try {
    jeu.call('new_career', { mode: 'world-champ', club: 0, nationalRole: 'dual', nation: 'FRA' });
    const vm = jeu.bridge.vm;
    assert.equal(vm.run('CDWorldCareer.edition(S).mode'), 'world-champ');
    const samedi = '2027-01-30';
    vm.run(`{
      const cible = ${JSON.stringify(samedi)};
      const jours = S.round * 7 + S.worldMode.day + (Date.parse(cible) - Date.parse(CDWorldCareer.calendarToday(S))) / 86400000;
      S.round = Math.floor(jours / 7);
      S.worldMode.day = jours % 7;
      S.national.career.date = cible;
    }`);
    // Même gestionnaire international et données que le worker, sans dérouler le match de club du samedi.
    const national = makeNational(vm.run, vm.ctx, nationalFacts, true);
    national.advance(samedi);
    vm.run('S.worldMode.day++');
    const { meta, international, squad } = jeu.call('snapshot');
    assert.equal(meta.calendarToday, '2027-01-31');
    const club = international.mail.find(mail => mail.kind === 'international_release' && /^France \(/m.test(mail.body));
    const selection = international.mail.find(mail => mail.kind === 'international_callup' && mail.nation === 'FRA');
    assert.ok(club, 'le courrier de convocation doit parvenir au club');
    assert.ok(selection, 'le courrier de rassemblement doit parvenir au sélectionneur');
    assert.match(selection.body, /à partir du 31 janvier 2027/);
    const camp = international.callups.find(row => row.nation === 'FRA' && row.from === meta.calendarToday);
    const joueur = squad.find(p => camp?.playerIds.includes(p.id));
    assert.ok(joueur && club.players.includes(joueur.id), 'le courrier désigne un joueur du club convoqué');
    assert.equal(joueur.playerFacts.onInternationalDuty, false, 'encore disponible à son club le dimanche');

    const lundi = '2027-02-01';
    national.advance(meta.calendarToday);
    vm.run('S.round++; S.worldMode.day = 0');
    const depart = jeu.call('snapshot');
    assert.equal(depart.meta.calendarToday, lundi);
    assert.equal(depart.squad.find(p => p.id === joueur.id).playerFacts.onInternationalDuty, true);
    const from = depart.international.availability.players.find(p => p.id === joueur.id)?.from;
    assert.equal(from, lundi);
    const dateDuDepart = new Intl.DateTimeFormat('fr-FR', { day: 'numeric', month: 'long', year: 'numeric', timeZone: 'UTC' }).format(new Date(from));
    assert.ok(club.body.split('\n').find(line => line.startsWith('France ('))?.includes(`du ${dateDuDepart} au `), club.body);
  } finally {
    jeu.fermer();
  }
});
