'use strict';
const assert = require('node:assert/strict');
const M = require('./helpers/carriere-monde.cjs');
const { signerExport } = require('./helpers/signature-export.cjs');

const jeu = M.ouvrir({ testVm: true, mandatoryPress: false });
try {
  const vm = jeu.bridge.vm;
  const lire = source => JSON.parse(vm.run('JSON.stringify(' + source + ')'));
  let model = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'veille' }));
  const veille = model.meta.calendarToday;
  const match = lire('CDWorldCareer.userFixture(S)');
  const jour = 86400000;
  assert.equal(Date.parse(match.date) - Date.parse(veille), jour, 'veille du match');

  // Deux anciens joueurs sont déjà revenus guéris dans la carrière reprise.
  // Le premier suivi est resté ouvert, le second a été clos à tort aux retrouvailles.
  const [ancien, dejaClos] = lire('S.clubs[S.club].players.filter(p => p.injury === 0).slice(0, 2).map(p => p.id)');
  const debut = new Date(Date.parse(match.date) - 104 * 7 * jour).toISOString().slice(0, 10);
  const finConnue = new Date(Date.parse(debut) + 14 * jour).toISOString().slice(0, 10);
  const dossier = { d: debut, t: 'mollet', s: 2, c: 'entrainement', f: null };
  vm.run('Object.assign(S.testsPhysiques.historique,' + JSON.stringify({
    [ancien]: [dossier],
    [dejaClos]: [{ ...dossier, f: veille }],
  }) + ')');

  model = jeu.call('advance_day', { fromDate: veille });
  assert.equal(model.meta.calendarToday, match.date, 'le manager arrive au jour du match');
  jeu.call('save');
  const texte = jeu.call('export').meta.exportText;
  const verifier = modele => {
    const { historique, tests } = modele.clubLife.testsPhysiques;
    for (const id of [ancien, dejaClos]) {
      assert.deepEqual(historique[id], [{
        date: debut, fin: finConnue, type: 'mollet', semaines: 2, cause: 'entrainement', enCours: false,
      }]);
      assert.ok(!tests?.joueurs.some(j => j.id === id), 'ancien retour sans test de reprise');
    }
  };
  verifier(jeu.call('import', { text: texte }));

  // L'ancien « Jour suivant » pouvait aussi sauvegarder le test erroné avant le coup d'envoi.
  const formatAncien = lire('({format:SAVE_FORMAT, exportVersion:1, exportedAt:new Date().toISOString(), state:S})');
  const suivi = formatAncien.state.testsPhysiques;
  suivi.historique[ancien][0] = { ...dossier, f: match.date, x: String(match.id) };
  suivi.tests.joueurs.push({
    id: ancien, ok: true, conseil: 55, tolerance: 61, t: 'mollet', s: 104, retour: match.date,
  });
  const invalide = { ...suivi, tests: { ...suivi.tests, joueurs: [{ ...suivi.tests.joueurs.at(-1), s: 103 }] } };
  assert.throws(() => vm.run('nativeSystems.domain("testsPhysiques").validate({testsPhysiques:' +
    JSON.stringify(invalide) + '})'), /joueur testé invalide/);
  const aImporter = signerExport(formatAncien, vm);
  verifier(jeu.call('import', { text: aImporter }));
  assert.ok(jeu.call('begin_match').live, 'le coup d’envoi est autorisé');
  console.log('Monde : avance, sauvegarde, export/import, reprise du dossier à 104 semaines et coup d’envoi OK.');
} finally {
  jeu.fermer();
}
