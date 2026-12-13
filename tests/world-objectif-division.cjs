'use strict';

const assert = require('node:assert/strict');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const jeu = ouvrir({ hebdomadaire: true, testVm: true });
try {
  creer(jeu, 14);
  const { vm } = jeu.bridge;
  const cible = () => vm.run('S.nativeBoardCalendar.objectives.find(o => o.type === "rank").target');
  assert.equal(vm.run('CDWorldCareer.leagueId(S)'), 'accession');
  assert.equal(vm.run('S.clubs[S.club].goal'), 'Top 6');
  assert.equal(cible(), 6);

  const exporter = () => jeu.call('export').meta.exportText;
  const sauvegarde = exporter();
  jeu.call('import', { text: sauvegarde });
  assert.ok(exporter() === sauvegarde, 'Reprise inchangée dans la division de départ');

  // Prépare la sortie de l'intersaison sans simuler les matchs précédents.
  // Dix effectifs ont une note supérieure et tous les autres une note inférieure.
  const changerDivision = (origine, destination) => vm.run(`{
    const leagues = S.worldMode.leagues;
    S.worldMode.yearbook.push({ season: S.season, standings: {
      elite: leagues.elite.members.slice(), accession: leagues.accession.members.slice()
    } });
    const avant = leagues[${JSON.stringify(origine)}].members;
    const apres = leagues[${JSON.stringify(destination)}].members;
    avant[avant.indexOf(S.club)] = apres.pop();
    apres.push(S.club);
    apres.forEach((id, i) => {
      const rating = id === S.club ? 70 : i < 10 ? 80 : 60;
      S.clubs[id].players.forEach(p => { p.rating = rating; });
    });
    S.season++;
    S.round = S.worldMode.week = 0;
    nativeSystems.domain('clubStrategy').presidentObjective();
  }`);

  for (const [origine, destination] of [['accession', 'elite'], ['elite', 'accession']]) {
    changerDivision(origine, destination);
    assert.equal(vm.run('CDWorldCareer.leagueId(S)'), destination);
    assert.equal(vm.run('S.clubs[S.club].goal'), 'Top 6', 'Le texte du catalogue reste identique');
    assert.equal(cible(), 11, 'Le changement fixe la cible sur le 11e effectif de la nouvelle division');
    assert.equal(vm.run('nativeSystems.domain("clubStrategy").project().board.rankLabel'), 'Top 11');
  }
  console.log('PASS objectif Monde : Top 6 au départ, Top 11 après montée et descente, reprise intacte.');
} finally {
  jeu.fermer();
}
