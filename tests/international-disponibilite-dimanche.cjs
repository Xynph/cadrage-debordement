'use strict';
const assert = require('node:assert/strict');
const test = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

test('Monde : le rassemblement du dimanche précède la mise à disposition du club le lundi', () => {
  const jeu = ouvrir({ testVm: true });
  try {
    creer(jeu, 0);
    const vm = jeu.bridge.vm;
    assert.equal(vm.run('CDWorldCareer.edition(S).mode'), 'world-champ');
    const joueur = vm.run('S.lineup[1]');
    const dimanche = '2027-01-31', lundi = '2027-02-01';
    const jour = date => {
      vm.run(`{
        const cible = ${JSON.stringify(date)};
        const jours = S.round * 7 + S.worldMode.day + (Date.parse(cible) - Date.parse(CDWorldCareer.calendarToday(S))) / 86400000;
        S.round = Math.floor(jours / 7);
        S.worldMode.day = jours % 7;
        S.national.career = {...S.national.career, date: cible};
      }`);
    };
    jour(dimanche);
    // Convocation déjà enregistrée, avec les dates de la vraie fenêtre des Bleus.
    const fenetre = jeu.call('snapshot').international.availability.nationWindows.FRA;
    assert.equal(fenetre.from, dimanche);
    const camp = { nation: 'FRA', competitionId: fenetre.competitionId, from: fenetre.from, through: fenetre.through, playerIds: [joueur] };
    vm.run(`S.national.career = {...S.national.career, callups:${JSON.stringify([camp])}};`);

    const verifier = (date, absent) => {
      const model = jeu.call('snapshot');
      assert.equal(model.meta.calendarToday, date);
      assert.equal(!!vm.run(`CDWorldCareer.clubReleaseOn(S, ${JSON.stringify(joueur)}, ${JSON.stringify(date)})`), absent, 'admissibilité côté feuille de club');
      assert.equal(model.international.callups.find(row => row.nation === 'FRA' && row.playerIds.includes(joueur))?.from, dimanche, 'le rassemblement de la sélection commence dimanche');
      assert.deepEqual({
        disponibilites: model.international.availability.players.some(player => player.id === joueur),
        effectif: model.squad.find(player => player.id === joueur)?.playerFacts.onInternationalDuty,
      }, { disponibilites: absent, effectif: absent }, date);
      if (absent) {
        assert.equal(model.international.availability.players.find(player => player.id === joueur).from, lundi);
      }
    };
    verifier(dimanche, false);
    jour(lundi);
    verifier(lundi, true);
  } finally {
    jeu.fermer();
  }
});
