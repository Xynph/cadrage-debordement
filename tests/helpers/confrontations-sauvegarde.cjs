'use strict';
// Préparation commune aux deux suites confrontations-sauvegarde-monde*.cjs.
const { ouvrir, creer } = require('./carriere-monde.cjs');

function monde(t) {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true });
  t.after(() => jeu.fermer());
  creer(jeu, 0);
  return jeu;
}

function reprendreExport(jeu) {
  const text = jeu.call('export').meta.exportText;
  return jeu.call('import', { text });
}

module.exports = { monde, reprendreExport };
