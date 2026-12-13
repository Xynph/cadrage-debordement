'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir } = require('./helpers/carriere-monde.cjs');
const { terminerCalendrier } = require('./helpers/calendrier-monde-synthetique.cjs');

test('Monde : le retour de blessure reste prévu après la bascule, sans second incident', () => {
  const jeu = ouvrir({ testVm: true, rapide: true, mandatoryPress: false, internationalCareer: false });
  const { vm } = jeu.bridge;
  try {
    jeu.call('new_career', { mode: 'world-champ', club: 0, start: 'premiers-clubs' });
    terminerCalendrier(vm);
    const avant = JSON.parse(vm.run(`JSON.stringify((()=>{
      const finale = S.history.find(r => r.phase === 'final' && r.competitionId === 'elite');
      const p = club().players.find(p => p.contractEnd > S.season && p.age < 26);
      p.injury = 7; // Reliquat après deux semaines écoulées sur neuf, choix « Repos » compris.
      p.injuryType = 'ischios';
      p.injuryDate = finale.date;
      p.injuryCause = 'match';
      const court = club().players.find(q => q !== p && q.contractEnd > S.season && q.age < 26);
      court.injury = 3;
      const autre = S.clubs[1], recrue = autre.players.find(q => q.contractEnd === S.season && q.age < 30);
      recrue.injury = 8;
      recrue.injuryType = 'ischios';
      recrue.injuryDate = finale.date;
      const mutations = calEtat(true);
      mutations.preContrats.push({id: 'pre-' + ++mutations.seq, sens: 'arrivee', etat: 'signe', clubId: S.club,
        playerId: recrue.id, nom: recrue.name, pos: recrue.pos, autreId: autre.id, autre: autre.name,
        salaire: recrue.salary, annees: 2, prime: 0, date: '2027-02-01', echeance: '2027-02-01', arrivee: '2027-07-01', saison: S.season});
      nativeSystems.domain('blessuresSaison').releve(S);
      return {id: p.id, court: court.id, recrue: recrue.id, date: p.injuryDate,
        fin: CDWorldCareer.calendarToday(S), ouverture: CDWorldCareer.nextOpening(S)};
    })())`));
    assert.deepEqual([avant.date, avant.fin, avant.ouverture], ['2027-06-26', '2027-07-05', '2027-08-16']);
    vm.run('validateCareer(S)');
    const texte = jeu.call('export').meta.exportText;
    jeu.call('import', { text: texte });
    assert.equal(vm.run(`player(${JSON.stringify(avant.id)}).injury`), 7);

    const model = jeu.call('next_season', { confirmed: true });
    assert.equal(model.meta.season, 2);
    assert.equal(vm.run(`player(${JSON.stringify(avant.id)}).injury`), 1,
      'Le délai de sept semaines à la clôture doit encore courir une semaine à la reprise');
    assert.equal(vm.run(`player(${JSON.stringify(avant.id)}).injuryDate`), avant.date);
    assert.equal(vm.run(`player(${JSON.stringify(avant.court)}).injury`), 0, 'le convalescent rétabli pendant la pause est apte');
    assert.equal(vm.run(`player(${JSON.stringify(avant.recrue)}).injury`), 2, 'le reliquat suit la recrue dans son nouvel effectif');
    assert.equal(vm.run('S.blessuresSaison.nombre'), 0, 'la saison 2 ne recompte pas la blessure');
    vm.run(`player(${JSON.stringify(avant.id)}).injury++; nativeSystems.domain('blessuresSaison').releve(S);`);
    assert.equal(vm.run('S.blessuresSaison.nombre'), 0, 'une prolongation de la même blessure ne crée aucun incident');

    const apres = jeu.call('export').meta.exportText;
    jeu.call('import', { text: apres });
    assert.equal(vm.run(`player(${JSON.stringify(avant.id)}).injury`), 2);
    assert.equal(vm.run('S.blessuresSaison.nombre'), 0);
  } finally { jeu.fermer(); }
});
