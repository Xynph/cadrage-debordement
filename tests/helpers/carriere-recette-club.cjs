'use strict';
// Carrière Monde de la recette du 15/12/2026 (#1888) : La Rochelle (Top 14), cadence journalière et carrière
// internationale comme le vrai jeu, quelques matchs joués (notes de forme, semaine > 1, fenêtres annoncées),
// sauvegardée dans `dossier` pour que le vrai Godot la rouvre (tests/godot-coherence-recette.cjs).
const M = require('./carriere-monde.cjs');
const LA_ROCHELLE = 2;
function preparer(dossier, { matchs = 2 } = {}) {
  const jeu = M.ouvrir({ dataDir: dossier, journal: true, deferredCommits: true, savePolicy: 'mois' });
  try {
    const model = M.jouer(jeu, M.creer(jeu, LA_ROCHELLE), matchs);
    jeu.regler(jeu.call('snapshot'));
    jeu.call('save');
    return { week: model.meta.week, date: model.meta.calendarToday || null, model };
  } finally { jeu.fermer(); }
}
module.exports = { preparer, LA_ROCHELLE };
