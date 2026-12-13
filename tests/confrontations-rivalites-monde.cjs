'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

test('Monde : la petite finale japonaise compte dans le bilan et le dernier résultat de Rivalités, sans changer la tension', t => {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true, simulation: true });
  t.after(() => jeu.fermer());
  const club = 68;
  creer(jeu, club);
  const vm = jeu.bridge.vm;
  const rival = vm.run(`(() => {
    const championnat = S.worldMode.fixtures.filter(f => f.competitionId === 'jlo-d1' && [f.homeId, f.awayId].includes(S.club));
    const aller = championnat.find(f => championnat.some(g => g.homeId === f.awayId && g.awayId === f.homeId && g.date > f.date));
    const retour = championnat.find(f => f.homeId === aller.awayId && f.awayId === aller.homeId && f.date > aller.date);
    const pair = [aller.homeId, aller.awayId];
    for (const f of [aller, retour]) {
      S.round = f.week;
      const clubs = [f.homeId, f.awayId];
      const score = f === aller ? [16,16] : clubs.map(id => id === S.club ? 16 : 23);
      const r = CDWorldCareer.multiplex(S).entry(f, {pair:clubs, score, tries:[1,1]});
      S.history.push(r);
      worldRecordResult(r);
    }
    return pair.find(id => id !== S.club);
  })()`);
  const rivalite = () => jeu.call('snapshot').clubLife.clubWorld.pairs
    .find(p => [p.a, p.b].includes(rival) && [p.a, p.b].includes(club));
  const avant = rivalite();
  assert.equal(avant.games, 2);
  assert.equal(avant.lastWinner, rival);
  vm.run(`(() => {
    S.round++;
    const petiteFinale = {id:'jlo:2027:third-place:0', competitionId:'jlo-d1', phase:'third-place',
      round:0, homeId:S.club, awayId:${rival}, neutral:true, week:S.round, date:'2027-06-13'};
    const r = CDWorldCareer.multiplex(S).entry(petiteFinale, {
      pair:[S.club,${rival}], score:[24,24], tries:[3,3], winner:S.club
    });
    S.history.push(r);
    worldRecordResult(r);
    S.history.reverse();
  })()`);
  const fiche = jeu.call('club_sheet', { club: rival }).clubSheet.headToHead;
  const apres = rivalite();
  const bilan = p => [p.games, p.a === club ? p.winsA : p.winsB, p.draws, p.a === club ? p.winsB : p.winsA];
  assert.equal(apres.tension, avant.tension);
  assert.deepEqual([fiche.played, fiche.won, fiche.drawn, fiche.lost], [3, 1, 1, 1]);
  assert.deepEqual(bilan(apres), [fiche.played, fiche.won, fiche.drawn, fiche.lost]);
  assert.equal(fiche.last[0].outcome, 'V');
  assert.equal(apres.lastWinner, club, 'la petite finale est la dernière rencontre du duel');

  vm.run(`(() => {
    S.season++;
    nativeSystems.domain('clubSheet').archiverConfrontations(S);
    S.history = [];
  })()`);
  const archive = rivalite();
  assert.deepEqual(bilan(archive), bilan(apres));
  assert.equal(archive.lastWinner, club);
  assert.equal(archive.lastSeason, avant.lastSeason);
});
