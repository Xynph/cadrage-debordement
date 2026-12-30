'use strict';
// Carrière Monde neuve jouée jusqu'à la saison 2 (cadence de la semaine, matchs délégués : ≈ 7 min par saison).
// Écrit les sauvegardes à trois moments (fin de saison 1, lendemain de « Saison suivante », saison 2 lancée) et le
// modèle que le jeu reçoit en les reprenant (cadence journalière).
//   node scripts/carriere-saison2.cjs <dossier> [graine] [club]
const fs = require('node:fs'), path = require('node:path');
const M = require('../tests/helpers/carriere-monde.cjs');
const R = require('../tests/helpers/carriere-reprise.cjs');

function generer(sortie, { graine = 7, club = 102 } = {}) {
  fs.mkdirSync(sortie, { recursive: true });
  const jeu = M.ouvrir({ testVm: true, hebdomadaire: true, rapide: true, seed: graine, reputationParcours: true });
  let model = M.creer(jeu, club);
  const garder = nom => {
    const texte = jeu.call('export').meta.exportText;
    fs.writeFileSync(path.join(sortie, nom + '.json'), texte);
    // Le modèle que le jeu recevra : même sauvegarde reprise en cadence journalière.
    const vrai = M.ouvrir({ testVm: true, simulation: true, seed: graine });
    let vu = vrai.regler(vrai.call('import', { text: texte }));
    // Saison close : le jeu fait encore défiler l'intersaison avant de proposer le récap et « Saison suivante ».
    if (vu.meta.phase === 'ended') {
      for (let j = 0; j < 90 && !vu.meta.canAdvanceSeason && vu.meta.calendarCadence?.canAdvance; j++) {
        vu = vrai.regler(vrai.call('advance_day', { fromDate: vu.meta.calendarToday }));
      }
      fs.writeFileSync(path.join(sortie, nom + '.json'), vrai.call('export').meta.exportText);
    }
    fs.writeFileSync(path.join(sortie, nom + '.modele.json'), JSON.stringify(vu));
    vrai.fermer();
    console.log(nom, vu.meta.calendarToday, 'saison', vu.meta.season, vu.meta.phase);
  };
  model = R.jouerSaison(jeu, model);
  if (jeu.bridge.vm.run('S.phase') !== 'ended') throw new Error('saison 1 non close');
  garder('fin');
  model = R.saisonSuivante(jeu);
  garder('juillet');
  // Saison 2 lancée : jusqu'à trois matchs joués.
  for (let n = 0, j = 0; n < 3 && j < 60; j++) {
    model = jeu.regler(model);
    if (model.next) { model = M.jouerLeMatch(jeu, model); n++; } else model = jeu.regler(jeu.call('finish_round'));
  }
  garder('saison2');
  jeu.fermer();
}

module.exports = { generer };
if (require.main === module) generer(path.resolve(process.argv[2] || 'temp/d29'), { graine: Number(process.argv[3] || 7), club: Number(process.argv[4] || 102) });
