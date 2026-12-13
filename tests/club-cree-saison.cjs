'use strict';
// Club créé : une saison entière réellement jouée (mêmes commandes que le jeu), puis recherche de l'ancien nom, sigle,
// stade et ville du club remplacé dans la présentation complète : courrier, presse, calendrier, classement,
// récapitulatif, fiche club et histoire ; à mi-saison, à la fin et après « Saison suivante ».
const assert = require('node:assert/strict');
const { ouvrir, jouerLeMatch } = require('./helpers/carriere-monde.cjs');
const { jouerSaison, saisonSuivante } = require('./helpers/carriere-reprise.cjs');
const { fiche, fuites } = require('./helpers/club-cree.cjs');

const CLUB = 0;
// Simulation : même carrière au bit près que le jeu, sans la présentation, relue à part (export puis import).
const jeu = ouvrir({ testVm: true, hebdomadaire: true, rapide: true });
const ecran = ouvrir({ testVm: true, hebdomadaire: true });
try {
  const origine = ecran.call('snapshot').meta.champCatalogue[CLUB];
  jeu.call('new_career', { mode: 'world-champ', club: CLUB, clubCree: fiche(CLUB) });
  const trouvees = [];
  const regarder = quand => {
    let model = ecran.call('import', { text: jeu.call('export').meta.exportText });
    assert.equal(model.meta.clubCree.nom, fiche(CLUB).nom, quand);
    assert.equal(model.meta.catalogue[CLUB].name, fiche(CLUB).nom, quand);
    trouvees.push(...fuites(model, origine).map(f => quand + ' — ' + f));
    for (const club of [CLUB, 9]) trouvees.push(...fuites(ecran.call('club_sheet', { club }).clubSheet, origine).map(f => quand + ' — fiche ' + club + ' — ' + f));
    return model;
  };
  let model = regarder('début');
  for (let i = 0; i < 6; i++) {
    model = jeu.regler(jeu.call('snapshot'));
    if (model.next) jouerLeMatch(jeu, model); else jeu.call('finish_round');
  }
  regarder('après six semaines');
  jouerSaison(jeu, jeu.call('snapshot'));
  model = regarder('fin de saison');
  assert.ok(model.seasonRecap, 'récapitulatif de fin de saison présent');
  saisonSuivante(jeu);
  model = regarder('saison suivante');
  assert.equal(model.meta.season, 2);
  assert.deepEqual(trouvees.slice(0, 20), [], 'ancienne identité encore rendue (' + trouvees.length + ')');
  console.log('club-cree-saison : ok');
} finally {
  jeu.fermer();
  ecran.fermer();
}
