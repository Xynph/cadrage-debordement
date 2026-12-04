'use strict';

const assert = require('node:assert/strict');
const Monde = require('./helpers/carriere-monde.cjs');

const jeu = Monde.ouvrir({ hebdomadaire: true, testVm: true });
try {
  const japonais = 81;
  const europeen = 13;
  Monde.creer(jeu, japonais);

  // Les anciennes archives mettent le 2e de D2 japonaise dans finalists
  // pour les barrages, tandis que le perdant de la finale du Challenge est dans europe.
  const saisons = Array.from({ length: 5 }, (_, i) => ({
    season: i + 1,
    standings: { 'jlo-d2': [80, japonais, 82, 83, 84, 85, 86, 87], elite: [12, europeen] },
    champions: { 'jlo-d2': 80, elite: 12 },
    finalists: { 'jlo-d2': japonais },
    europe: { challenge: { phase: 'ended', champion: 12, finalist: europeen } },
  }));
  jeu.bridge.vm.run(`S.season = 6; S.worldMode.yearbook = ${JSON.stringify(saisons)}`);

  const japon = jeu.call('snapshot').club.palmares;
  const europe = jeu.call('club_sheet', { club: europeen }).clubSheet.palmares;
  const lignesCarriere = (palmares, champ, competition, kind) => palmares[champ]
    .filter(ligne => ligne.source === 'carriere' && ligne.competition === competition && (!kind || ligne.kind === kind));
  const annees = [2031, 2030, 2029, 2028, 2027];
  assert.deepEqual({
    rangsJapon: lignesCarriere(japon, 'recent', 'jlo-d2', 'rang').map(ligne => [ligne.year, ligne.rank]),
    finalesJapon: lignesCarriere(japon, 'finals', 'jlo-d2').map(ligne => ligne.year),
    finalesEurope: lignesCarriere(europe, 'finals', 'challenge').map(ligne => [ligne.year, ligne.finish]),
    titresEurope: lignesCarriere(europe, 'recent', 'challenge', 'titre').map(ligne => ligne.year),
  }, {
    rangsJapon: annees.map(annee => [annee, 2]),
    finalesJapon: [],
    finalesEurope: annees.map(annee => [annee, 'final']),
    titresEurope: [],
  });
  console.log('Palmarès Monde S6 : cinq rangs et zéro finale japonaise, cinq finales et zéro titre européen.');
} finally {
  jeu.fermer();
}
