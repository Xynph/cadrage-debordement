'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const Monde = require('./helpers/carriere-monde.cjs');
const histoire = require('../native/engine/club-history.json');

test('Finales connues en carrière Monde : vainqueur et perdant d’une finale documentée', async t => {
  const jeu = Monde.ouvrir({ hebdomadaire: true, testVm: true });
  t.after(() => jeu.fermer());
  const champion = 0, finaliste = 1, premierD2 = 80, deuxiemeD2 = 81;
  const clubs = [champion, finaliste, premierD2, deuxiemeD2];
  const palmares = id => id === champion ? jeu.call('snapshot').club.palmares
    : jeu.call('club_sheet', { club: id }).clubSheet.palmares;
  Monde.creer(jeu, champion);
  const avant = clubs.map(id => palmares(id).totalFinals);
  assert.equal(avant[0], histoire[champion].results.filter(resultat => resultat.finish === 'final').length,
    'les titres historiques agrégés ne fournissent pas les participants des finales');
  const saison = {
    season: 1,
    standings: { elite: [finaliste, champion], 'jlo-d2': [premierD2, deuxiemeD2] },
    champions: { elite: champion, 'jlo-d2': premierD2 },
    finalists: { elite: finaliste, 'jlo-d2': deuxiemeD2 },
    europe: { champions: { phase: 'ended', champion, finalist: finaliste } },
  };
  jeu.bridge.vm.run(`S.season = 2; S.worldMode.yearbook = [${JSON.stringify(saison)}]`);

  const apres = clubs.map(id => palmares(id));
  assert.deepEqual(apres.map((p, i) => p.totalFinals - avant[i]), [2, 2, 0, 0],
    'Top 14 et coupe d’Europe : les deux finalistes ; D2 japonaise : aucune finale');
  assert.deepEqual(apres[0].recent.filter(ligne => ligne.source === 'carriere' && ligne.kind === 'titre')
    .map(ligne => ligne.competition), ['champions', 'elite']);
});
